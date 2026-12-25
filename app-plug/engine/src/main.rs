// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
//! PLUG's engine, runs as root (app-plug.service, off by default).
//!
//! What it does: KDE (and GNOME, uwsm …) starts every app in its own systemd unit, named after the app
//! (app-org.mozilla.firefox@….service, app-flatpak-org.kde.kcalc-….scope). plugd watches those units and gives each
//! one a rule in its OWN nftables table, "inet plug": online, local network only, or cut. It counts bytes per app and per
//! place there too. firewalld's and everybody else's tables are never touched.
//!
//! When it stops, the table goes away and every app is online again (fail open, on purpose).
//! Talks on the system bus: io.github.markuspeter.Plug1. Who may do what (polkit, Markus 2026-12-24):
//!   cut     stricter (unplug)                                 no password
//!   plug    let an app back in that was allowed before        no password (the interface asks twice)
//!   allow   an app that was never allowed before              admin password, every time
//!   status  read what goes where                              only the active session
#![deny(unsafe_code)] // one line in main() needs it, see there
mod engine;
mod names;
mod nft;
mod run;
mod state;
mod units;

use dbus::arg::{RefArg, Variant};
use dbus::blocking::LocalConnection;
use dbus::blocking::stdintf::org_freedesktop_dbus::RequestNameReply;
use dbus::channel::{BusType, Channel, Sender};
use dbus::message::{Message, MessageType};
use engine::{Change, Engine, Need, Res};
use nix::poll::{poll, PollFd, PollFlags, PollTimeout};
use nix::sys::signal::{SigSet, Signal};
use nix::sys::signalfd::{SfdFlags, SignalFd};
use std::collections::HashMap;
use std::os::fd::{AsFd, BorrowedFd};
use std::time::{Duration, Instant};

const NAME: &str = "io.github.markuspeter.Plug1";
const PATH: &str = "/io/github/markuspeter/Plug1";
const XML: &str = r#"<!DOCTYPE node PUBLIC "-//freedesktop//DTD D-BUS Object Introspection 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd">
<node><interface name="io.github.markuspeter.Plug1">
<method name="Status"><arg type="s" name="range" direction="in"/><arg type="s" name="app" direction="in"/><arg type="s" direction="out"/></method>
<method name="Stamp"><arg type="s" direction="out"/></method>
<method name="SetMode"><arg type="as" name="apps" direction="in"/><arg type="s" name="mode" direction="in"/></method>
<method name="SetAll"><arg type="b" name="pause" direction="in"/></method>
<method name="Answer"><arg type="s" name="app" direction="in"/><arg type="s" name="how" direction="in"/></method>
</interface></node>"#;

/// a call that waits for polkit (the password dialog can be open for minutes)
struct Waiting {
    call: Message,
    ask: Ask,
    need: Need,
    since: Instant,
}

enum Ask {
    Status(String, String),
    Change(Change),
}

struct Service {
    engine: Engine,
    conn: LocalConnection,
    waiting: HashMap<u32, Waiting>, // serial of our question to polkit → the call
}

/// the caller's words, checked; None: nonsense
fn read(m: &Message) -> Option<Ask> {
    let id = |i: &String| units::valid_id(i);
    match m.member()?.to_string().as_str() {
        "Status" => {
            let (range, app) = m.read2::<String, String>().ok()?;
            (["today", "7d", "30d"].contains(&range.as_str()) && (app.is_empty() || id(&app))).then_some(Ask::Status(range, app))
        }
        "SetMode" => {
            let (apps, mode) = m.read2::<Vec<String>, String>().ok()?;
            let ok = ["online", "lan", "paused", "plug"].contains(&mode.as_str()) && (1..=500).contains(&apps.len()) && apps.iter().all(id);
            ok.then_some(Ask::Change(Change::SetMode(apps, mode)))
        }
        "SetAll" => Some(Ask::Change(Change::SetAll(m.read1::<bool>().ok()?))),
        "Answer" => {
            let (app, how) = m.read2::<String, String>().ok()?;
            (id(&app) && ["allow", "once", "block"].contains(&how.as_str())).then_some(Ask::Change(Change::Answer(app, how)))
        }
        _ => None,
    }
}

impl Service {
    fn send(&self, m: Message) {
        let _ = self.conn.send(m); // fails only when the memory is full or the bus is gone; the loop notices the latter
    }

    fn refuse(&self, call: &Message, what: &str, text: &str) {
        let name = dbus::strings::ErrorName::from(format!("{NAME}.{what}"));
        let text = std::ffi::CString::new(text.replace('\0', " ")).unwrap_or_default();
        self.send(call.error(&name, &text));
    }

    /// one message; false: we lost our name, stop
    fn message(&mut self, m: Message) -> bool {
        match m.msg_type() {
            MessageType::MethodReturn | MessageType::Error => {
                if let Some(w) = m.get_reply_serial().and_then(|s| self.waiting.remove(&s)) {
                    self.decided(w, &m);
                }
            }
            MessageType::Signal => {
                let bus = m.sender().is_some_and(|s| &*s == "org.freedesktop.DBus");
                return !(bus && m.member().is_some_and(|x| &*x == "NameLost") && m.read1::<&str>().is_ok_and(|n| n == NAME));
            }
            MessageType::MethodCall => self.call(m),
        }
        true
    }

    fn call(&mut self, m: Message) {
        let is = |x: Option<String>, y: &str| x.map_or(true, |x| x == y);
        let (path, iface) = (m.path().map(|p| p.to_string()), m.interface().map(|i| i.to_string()));
        let member = m.member().map(|x| x.to_string()).unwrap_or_default();
        match (iface.as_deref(), member.as_str()) {
            (Some("org.freedesktop.DBus.Peer"), "Ping") => return self.send(m.method_return()),
            (Some("org.freedesktop.DBus.Introspectable"), "Introspect") if is(path.clone(), PATH) => return self.send(m.method_return().append1(XML)),
            _ => {}
        }
        if !is(path, PATH) || !is(iface, NAME) || !["Status", "Stamp", "SetMode", "SetAll", "Answer"].contains(&member.as_str()) {
            let name = dbus::strings::ErrorName::from("org.freedesktop.DBus.Error.UnknownMethod");
            return self.send(m.error(&name, c"PLUG does not know this"));
        }
        if member == "Stamp" {
            return match self.engine.stamp() {
                Ok(s) => self.send(m.method_return().append1(s)),
                Err(e) => self.refuse(&m, "Failed", &e.to_string()),
            };
        }
        let (Some(ask), Some(sender)) = (read(&m), m.sender().map(|s| s.to_string())) else {
            return self.refuse(&m, "BadRequest", "unknown app or mode");
        };
        if self.waiting.len() > 200 {
            return self.refuse(&m, "Failed", "too many questions at once");
        }
        let need = self.need(&ask);
        // polkit decides; "allow" makes the desktop ask for the admin password
        let action = format!("{NAME}.").replace("Plug1.", "Plug.") + match need {
            Need::Status => "status", Need::Cut => "cut", Need::Plug => "plug", Need::Allow => "allow",
        };
        let subject = ("system-bus-name", HashMap::from([("name", Variant(Box::new(sender) as Box<dyn RefArg>))]));
        let question = Message::new_method_call("org.freedesktop.PolicyKit1", "/org/freedesktop/PolicyKit1/Authority",
                "org.freedesktop.PolicyKit1.Authority", "CheckAuthorization").expect("fixed names")
            .append3(subject, action, HashMap::<String, String>::new()).append2((need != Need::Status) as u32, "");
        match self.conn.send(question) {
            Ok(serial) => { self.waiting.insert(serial, Waiting { call: m, ask, need, since: Instant::now() }); }
            Err(()) => self.refuse(&m, "NotAllowed", "polkit does not answer"),
        }
    }

    fn need(&self, ask: &Ask) -> Need {
        match ask { Ask::Status(..) => Need::Status, Ask::Change(c) => self.engine.need(c) }
    }

    fn decided(&mut self, w: Waiting, reply: &Message) {
        // (is authorised, is a challenge, details)
        let yes = reply.msg_type() == MessageType::MethodReturn
            && reply.read1::<(bool, bool, HashMap<String, String>)>().is_ok_and(|r| r.0);
        // things may have changed while the dialog was open
        if !yes || self.need(&w.ask) > w.need {
            return self.refuse(&w.call, "NotAllowed", "not allowed");
        }
        let done = match w.ask {
            Ask::Status(range, app) => self.engine.status(&range, &app).map(|s| w.call.method_return().append1(s)),
            Ask::Change(c) => self.engine.change(c).map(|()| w.call.method_return()),
        };
        match done {
            Ok(m) => self.send(m),
            Err(e) => {
                eprintln!("{e}"); // an error answers the caller, the engine goes on
                self.refuse(&w.call, "Failed", &e.to_string());
            }
        }
    }
}

/// tells systemd that we are ready, or still alive
fn notify(text: &str) {
    use std::os::linux::net::SocketAddrExt;
    use std::os::unix::net::{SocketAddr, UnixDatagram};
    let Ok(p) = std::env::var("NOTIFY_SOCKET") else { return };
    let addr = match p.strip_prefix('@') { Some(a) => SocketAddr::from_abstract_name(a), None => SocketAddr::from_pathname(&p) };
    if let (Ok(a), Ok(s)) = (addr, UnixDatagram::unbound()) {
        let _ = s.send_to_addr(text.as_bytes(), &a);
    }
}

fn main() {
    if std::env::args().any(|a| a == "--stop") {
        let _ = nft::load(nft::CLEAR); // ExecStopPost: also after a crash
        return;
    }
    if let Err(e) = serve() {
        eprintln!("{e}");
        std::process::exit(1);
    }
}

fn serve() -> Res<()> {
    let mut stop = SigSet::empty();
    stop.add(Signal::SIGTERM);
    stop.add(Signal::SIGINT);
    stop.thread_block()?; // before any thread starts; programs we start get a clean mask from std
    let signals = SignalFd::with_flags(&stop, SfdFlags::SFD_CLOEXEC | SfdFlags::SFD_NONBLOCK)?;

    // our name on the bus first: a second plugd must not touch the rules of the one that runs
    let mut ch = Channel::get_private(BusType::System)?;
    ch.set_watch_enabled(true);
    let conn = LocalConnection::from(ch);
    if conn.request_name(NAME, false, false, true)? != RequestNameReply::PrimaryOwner {
        return Err("PLUG runs already".into());
    }
    let end = Engine::new().and_then(|engine| work(Service { engine, conn, waiting: HashMap::new() }, &signals));
    let clear = nft::load(nft::CLEAR); // every way out leads here: no engine, no rules
    end?;
    Ok(clear?)
}

/// until systemd stops us (Ok) or something is broken
fn work(mut s: Service, signals: &SignalFd) -> Res<()> {
    s.engine.tidy()?;
    notify("READY=1");
    eprintln!("PLUG engine runs, {} units", s.engine.count());

    let beat = Duration::from_secs(2);
    let hour = Duration::from_secs(3600);
    let (mut next, mut tidy) = (Instant::now() + beat, Instant::now() + hour);
    let mut look = Instant::now() + Duration::from_secs(600);
    loop {
        let left = next.saturating_duration_since(Instant::now()).as_millis().min(2000) as u16;
        let (bus, units, quit) = {
            let raw = s.conn.channel().watch().fd;
            // SAFETY: the connection owns this descriptor and lives longer than this block
            #[allow(unsafe_code)]
            let bus = unsafe { BorrowedFd::borrow_raw(raw) };
            let mut p = [PollFd::new(bus, PollFlags::POLLIN), PollFd::new(s.engine.ino.as_fd(), PollFlags::POLLIN), PollFd::new(signals.as_fd(), PollFlags::POLLIN)];
            match poll(&mut p, PollTimeout::from(left)) {
                Ok(_) | Err(nix::errno::Errno::EINTR) => {}
                Err(e) => return Err(e.into()),
            }
            let has = |i: usize| p[i].any().unwrap_or(false);
            (has(0), has(1), has(2))
        };
        if quit {
            break;
        }
        if units {
            s.engine.changed();
        }
        if bus && s.conn.channel().read_write(Some(Duration::ZERO)).is_err() {
            return Err("the system bus is gone".into());
        }
        // also without news from poll: libdbus may have read messages while it was sending
        while let Some(m) = s.conn.channel().pop_message() {
            if !s.message(m) {
                return Err("somebody took PLUG's name on the bus".into());
            }
        }
        s.conn.channel().flush();
        if Instant::now() >= next {
            next = Instant::now() + beat;
            notify("WATCHDOG=1");
            s.engine.scan(false); // a safety net, inotify does the work
            if s.engine.last.elapsed() > Duration::from_secs(8) {
                // nobody looks: every 10 s; Status counts by itself
                if let Err(e) = s.engine.tick() {
                    eprintln!("counting: {e}");
                }
            }
            if Instant::now() >= look {
                look = Instant::now() + hour;
                s.engine.look_for_uninstalled();
            }
            if Instant::now() >= tidy {
                tidy = Instant::now() + hour;
                if let Err(e) = s.engine.tidy() {
                    eprintln!("tidying: {e}");
                }
            }
            // polkit never answered (ten minutes, longer than its own dialog waits)
            let old: Vec<u32> = s.waiting.iter().filter(|(_, w)| w.since.elapsed() > Duration::from_secs(600)).map(|(k, _)| *k).collect();
            for w in old.iter().filter_map(|k| s.waiting.remove(k)).collect::<Vec<_>>() {
                s.refuse(&w.call, "NotAllowed", "no answer");
            }
        }
    }
    s.engine.tick()
}
