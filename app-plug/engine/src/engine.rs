// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
//! Watching the apps' units, keeping the rules, counting.
use crate::names::{join, Names};
use crate::nft::{self, Mode};
use crate::state::State;
use crate::units::{app_of, installed, valid_id};
use nix::sys::inotify::{AddWatchFlags, InitFlags, Inotify, WatchDescriptor};
use rusqlite::{params, Connection, OptionalExtension};
use serde_json::{json, Map, Value};
use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet, VecDeque};
use std::error::Error;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use std::{env, fs};

pub type Res<T> = Result<T, Box<dyn Error>>;
const CGROOT: &str = "/sys/fs/cgroup";
const KEEP_DAYS: i64 = 30;
/// system services that are apps in the user's eyes; more in the config: [engine] services = [...]
const SERVICES: [&str; 1] = ["ollama.service"];
const DAY: i64 = 86400;

#[derive(Clone, PartialEq, Eq, Debug)]
struct Unit {
    level: u8,
    app: String,
    is_app: bool, // started by the desktop
}

/// what a caller wants changed; already checked
pub enum Change {
    SetMode(Vec<String>, String), // online | lan | paused | plug
    SetAll(bool),
    Answer(String, String), // allow | once | block
}

/// which permission it needs (polkit), from harmless to strict
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum Need {
    Status,
    Cut,
    Plug,
    Allow,
}

pub struct Engine {
    state: State,
    db: Connection,
    names: Names,
    units: BTreeMap<String, Unit>, // cgroup path → unit
    have: BTreeSet<String>,        // apps with objects in the table
    key: HashMap<String, u32>,     // app → its number in the table
    once: BTreeSet<String>,        // allowed until they close
    prev: HashMap<String, u64>,    // last counter values
    prev_place: HashMap<(String, String, u16), u64>,
    rate: HashMap<String, (f64, f64)>, // app → (up/s, down/s); "" = everything
    spark: VecDeque<u64>,
    missing: HashSet<String>, // apps without their menu entry at the last check
    pub last: Instant,
    born: u128,
    services: Vec<String>,
    pub ino: Inotify,
    watched: HashMap<PathBuf, WatchDescriptor>,
}

fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs() as i64)
}

fn dirs(p: &Path, ok: impl Fn(&str) -> bool) -> Vec<PathBuf> {
    fs::read_dir(p).into_iter().flatten().flatten()
        .filter(|e| e.file_name().to_str().is_some_and(&ok) && e.file_type().is_ok_and(|t| t.is_dir())).map(|e| e.path()).collect()
}

/// …/user.slice/user-*.slice and the user@*.service in them
fn sessions() -> (Vec<PathBuf>, Vec<PathBuf>) {
    let users = dirs(&Path::new(CGROOT).join("user.slice"), |n| n.starts_with("user-") && n.ends_with(".slice"));
    let managers = users.iter().flat_map(|u| dirs(u, |n| n.starts_with("user@") && n.ends_with(".service"))).collect();
    (users, managers)
}

fn config() -> Vec<String> {
    let mut out: Vec<String> = SERVICES.map(String::from).to_vec();
    for p in ["/usr/share/app-plug/config.toml", "/etc/app-plug/config.toml"] {
        let Ok(text) = fs::read_to_string(p) else { continue };
        match basic_toml::from_str::<Value>(&text) {
            Ok(v) => out.extend(v["engine"]["services"].as_array().into_iter().flatten().filter_map(Value::as_str)
                .filter(|s| s.ends_with(".service") && s.len() > 8 && s.chars().all(|c| c.is_ascii_alphanumeric() || "_@.-".contains(c)))
                .map(String::from)),
            Err(e) => eprintln!("{p}: {e}"),
        }
    }
    out
}

impl Engine {
    pub fn new() -> Res<Engine> {
        let dir = env::var("STATE_DIRECTORY").ok().and_then(|d| d.split(':').next().map(String::from)).filter(|d| !d.is_empty())
            .unwrap_or("/var/lib/app-plug".into());
        fs::create_dir_all(&dir)?;
        fs::set_permissions(&dir, fs::Permissions::from_mode(0o700))?;
        let state = State::open(&dir, || {
            sessions().1.iter().flat_map(|m| dirs(&m.join("app.slice"), |n| n.starts_with("app-")))
                .filter_map(|p| app_of(p.file_name()?.to_str()?)).filter(|(a, is_app)| *is_app && valid_id(a)).map(|x| x.0).collect()
        })?;
        let db = Connection::open(format!("{dir}/traffic.db"))?;
        db.busy_timeout(Duration::from_secs(5))?;
        db.execute_batch(
            "create table if not exists traffic(hour int, app text, up int, down int, lanup int, landown int, conns int,
                                                blocked int, primary key(hour, app)) without rowid;
             create table if not exists places(day int, app text, ip text, port int, blocked int, host text, up int, down int,
                                               conns int, first int, last int, primary key(day, app, ip, port, blocked)) without rowid;")?;
        nft::load(&nft::base()).map_err(|e| format!("nftables refused PLUG's table: {e}"))?;
        let mut e = Engine {
            state, db, names: Names::default(), units: BTreeMap::new(), have: BTreeSet::new(), key: HashMap::new(), once: BTreeSet::new(),
            prev: HashMap::new(), prev_place: HashMap::new(), rate: HashMap::new(), spark: VecDeque::from(vec![0; 60]), missing: HashSet::new(), last: Instant::now(),
            born: SystemTime::now().duration_since(UNIX_EPOCH)?.as_nanos(), services: config(),
            ino: Inotify::init(InitFlags::IN_NONBLOCK | InitFlags::IN_CLOEXEC)?, watched: HashMap::new(),
        };
        e.scan(false);
        e.look_for_uninstalled();
        Ok(e)
    }

    pub fn count(&self) -> usize {
        self.units.len()
    }

    /// what an app may do right now; and whether it is only held because it waits for its first answer
    fn mode(&self, app: &str, is_app: bool) -> (Mode, bool) {
        if self.state.paused {
            return (Mode::Paused, false);
        }
        if let Some(a) = self.state.apps.get(app) {
            if let Some(m) = a.mode.as_deref().and_then(Mode::from) {
                if a.allowed || m == Mode::Paused {
                    return (m, false);
                }
            }
        }
        if !is_app || self.once.contains(app) { (Mode::Online, false) } else { (Mode::Paused, true) }
    }

    // ---- units come and go ----------------------------------------------------------------------------------------
    fn watch(&mut self, p: &Path) {
        if !self.watched.contains_key(p) {
            let what = AddWatchFlags::IN_CREATE | AddWatchFlags::IN_DELETE | AddWatchFlags::IN_ONLYDIR;
            if let Ok(w) = self.ino.add_watch(p, what) {
                self.watched.insert(p.to_path_buf(), w);
            }
        }
    }

    /// inotify has something: empty it, forget folders that are gone, look again
    pub fn changed(&mut self) {
        while let Ok(ev) = self.ino.read_events() {
            for e in ev {
                if e.mask.contains(AddWatchFlags::IN_IGNORED) {
                    self.watched.retain(|_, w| *w != e.wd);
                }
            }
        }
        self.scan(false);
    }

    fn find_units(&mut self) -> BTreeMap<String, Unit> {
        let mut out = BTreeMap::new();
        for m in sessions().1 {
            let slice = m.join("app.slice");
            self.watch(&slice);
            for p in dirs(&slice, |_| true) {
                let (Some(path), Some(name)) = (p.strip_prefix(CGROOT).ok().and_then(Path::to_str), p.file_name().and_then(|n| n.to_str())) else { continue };
                // a name that could break out of the quotes gets no rule: its packets are held
                if path.contains('"') || path.chars().any(char::is_control) {
                    continue;
                }
                if let Some((app, is_app)) = app_of(name).filter(|x| !x.0.is_empty()) {
                    let app = if valid_id(&app) { app } else { "unknown".into() };
                    out.insert(path.to_string(), Unit { level: 5, app, is_app });
                }
            }
        }
        for s in &self.services {
            if Path::new(CGROOT).join("system.slice").join(s).is_dir() {
                out.insert(format!("system.slice/{s}"), Unit { level: 2, app: s.trim_end_matches(".service").into(), is_app: false });
            }
        }
        out
    }

    pub fn scan(&mut self, mut force: bool) {
        let (users, managers) = sessions();
        self.watch(&Path::new(CGROOT).join("user.slice"));
        for p in users.iter().chain(&managers) {
            self.watch(p);
        }
        for _ in 0..6 {
            let units = self.find_units();
            if (units == self.units && !force) || self.apply(units) {
                return;
            }
            force = true; // a unit vanished in between: look again
        }
        eprintln!("could not load the rules");
    }

    fn number(&mut self, app: &str) -> u32 {
        let next = self.key.len() as u32;
        *self.key.entry(app.to_string()).or_insert(next)
    }

    fn apply(&mut self, units: BTreeMap<String, Unit>) -> bool {
        let mut running: BTreeMap<String, bool> = BTreeMap::new(); // app → started by the desktop
        for u in units.values() {
            *running.entry(u.app.clone()).or_default() |= u.is_app;
        }
        self.once.retain(|a| running.contains_key(a));
        let all: BTreeSet<String> = running.keys().chain(&self.have).cloned().collect();
        let mut t = String::new();
        for app in &all {
            let k = self.number(app);
            if !self.have.contains(app) {
                t += &nft::app_objects(k);
            }
            let (mode, _) = self.mode(app, running.get(app).copied().unwrap_or(false));
            t += &nft::app_rules(k, mode);
        }
        t += "flush chain inet plug units_out\nflush chain inet plug units_in\n";
        for (path, u) in &units {
            let k = self.number(&u.app);
            for d in ["out", "in"] {
                t += &format!("add rule inet plug units_{d} socket cgroupv2 level {} \"{path}\" goto {d}_{k}\n", u.level);
            }
        }
        // a unit that appeared a moment ago and has no rule yet: hold its packets (they are sent again)
        let slices: BTreeSet<&str> = units.iter().filter(|(_, u)| u.level == 5).filter_map(|(p, _)| p.rsplit_once('/')).map(|x| x.0).collect();
        for s in slices {
            t += &format!("add rule inet plug units_out oifname != \"lo\" socket cgroupv2 level 4 \"{s}\" drop\n");
        }
        if let Err(e) = nft::load(&t) {
            if !e.contains("No such file") {
                eprintln!("nft: {}", e.trim().chars().take(600).collect::<String>());
            }
            return false;
        }
        self.units = units;
        self.have = all;
        let (time, mut new) = (now(), vec![]);
        for (app, is_app) in running {
            let a = self.state.app(&app);
            if a.seen.is_none() {
                a.seen = Some(time);
                a.service |= !is_app;
                new.push(app);
            }
        }
        if !new.is_empty() {
            let found = installed().0; // note the menu entry right away, so that uninstalling is noticed later
            for app in new {
                self.state.app(&app).entry = found.get(&app).copied();
            }
            if let Err(e) = self.state.save() {
                eprintln!("state.json: {e}");
            }
        }
        true
    }

    /// at the start, ten minutes later, then every hour
    pub fn look_for_uninstalled(&mut self) {
        let (found, users) = installed();
        let running: HashSet<&str> = self.units.values().map(|u| u.app.as_str()).collect();
        let (missing, changed) = self.state.uninstalled(now(), &found, &users, &running, &self.missing);
        self.missing = missing;
        if changed {
            if let Err(e) = self.state.save() {
                eprintln!("state.json: {e}");
            }
        }
    }

    // ---- counting -------------------------------------------------------------------------------------------------
    pub fn tick(&mut self) -> Res<()> {
        // small; the places follow for busy apps only
        let Some(data) = nft::list(&["counters", "table", "inet", "plug"]) else {
            eprintln!("PLUG's table is gone, loading it again"); // somebody flushed the whole ruleset
            self.last = Instant::now();
            nft::load(&nft::base())?;
            self.have.clear();
            self.units.clear();
            self.prev.clear();
            self.prev_place.clear();
            self.scan(true);
            return Ok(());
        };
        let dt = self.last.elapsed().as_secs_f64().max(0.2);
        self.last = Instant::now();
        let apps: HashMap<u32, &String> = self.have.iter().filter_map(|a| Some((*self.key.get(a)?, a))).collect();
        let diff = |old: Option<&u64>, val: u64| val.checked_sub(*old.unwrap_or(&0)).unwrap_or(val);
        const KINDS: [&str; 6] = ["up", "down", "lanup", "landown", "new", "cut"];
        let (mut cnt, mut total, mut busy, mut seen): (HashMap<String, [u64; 6]>, [u64; 2], Vec<String>, HashMap<String, u64>) =
            (HashMap::new(), [0; 2], vec![], HashMap::new());
        for c in data.iter().map(|o| &o["counter"]) {
            let Some(name) = c["name"].as_str() else { continue };
            let Some((kind, k)) = name.rsplit_once('_') else { continue };
            let packets = kind == "new" || kind == "cut";
            let val = c[if packets { "packets" } else { "bytes" }].as_u64().unwrap_or(0);
            let d = diff(self.prev.get(name), val);
            seen.insert(name.to_string(), val);
            if kind == "all" {
                total[(k == "down") as usize] = d;
                continue;
            }
            let (Some(i), Some(app)) = (KINDS.iter().position(|x| *x == kind), k.parse().ok().and_then(|k: u32| apps.get(&k))) else { continue };
            cnt.entry(app.to_string()).or_default()[i] += d;
            if let (true, Some(s)) = (d > 0, ["u", "d", "", "", "n", "b"].get(i).filter(|s| !s.is_empty())) {
                busy.extend([format!("{s}4_{k}"), format!("{s}6_{k}")]);
            }
        }
        self.prev = seen;
        let sets: Vec<Value> = if busy.len() > 40 {
            nft::list(&["table", "inet", "plug"]).unwrap_or_default() // many at once: the whole table is cheaper
        } else {
            busy.iter().filter_map(|b| nft::list(&["set", "inet", "plug", b])).flatten().collect()
        };
        let mut places: BTreeMap<(String, String, u16, bool), [u64; 3]> = BTreeMap::new();
        for s in sets.iter().map(|o| &o["set"]) {
            let Some(name) = s["name"].as_str() else { continue };
            let Some((kind, app)) = name.rsplit_once('_').and_then(|(n, k)| Some((n.chars().next()?, *apps.get(&k.parse().ok()?)?))) else { continue };
            let mut fresh = vec![];
            for e in s["elem"].as_array().into_iter().flatten() {
                let e = if e["elem"].is_object() { &e["elem"] } else { e };
                let (Some(ip), Some(port)) = (e["val"]["concat"][0].as_str(), e["val"]["concat"][1].as_u64()) else { continue };
                let Some(val) = e["counter"][if kind == 'n' || kind == 'b' { "packets" } else { "bytes" }].as_u64() else { continue };
                let id = (name.to_string(), ip.to_string(), port as u16);
                let d = diff(self.prev_place.get(&id), val);
                fresh.push((id, val));
                if d > 0 {
                    let p = places.entry((app.clone(), ip.into(), port as u16, kind == 'b')).or_default();
                    p[match kind { 'u' => 0, 'd' => 1, _ => 2 }] += d;
                }
            }
            self.prev_place.retain(|k, _| k.0 != name);
            self.prev_place.extend(fresh);
        }
        self.rate = cnt.iter().map(|(a, v)| (a.clone(), (v[0] as f64 / dt, v[1] as f64 / dt))).collect();
        self.rate.insert(String::new(), (total[0] as f64 / dt, total[1] as f64 / dt));
        self.spark.pop_front();
        self.spark.push_back((total[0] as f64 / dt).round() as u64);
        // everything that is not an app (updates, DNS …)
        let rest = [0, 1].map(|i| total[i].saturating_sub(cnt.values().map(|v| v[i]).sum()));
        if rest != [0, 0] {
            cnt.insert("_system".into(), [rest[0], rest[1], 0, 0, 0, 0]);
        }
        self.store(cnt, places)
    }

    fn store(&mut self, cnt: HashMap<String, [u64; 6]>, places: BTreeMap<(String, String, u16, bool), [u64; 3]>) -> Res<()> {
        let t = now();
        let (hour, day) = (t - t % 3600, self.midnight(t)?);
        let new = self.names.missing(places.keys().map(|p| (p.0.clone(), p.1.clone())));
        if !new.is_empty() {
            self.names.refresh();
        }
        let c = self.db.transaction()?;
        for (a, v) in cnt.iter().filter(|x| x.1.iter().any(|n| *n > 0)) {
            let v = v.map(|n| n as i64);
            c.prepare_cached("insert into traffic values(?,?,?,?,?,?,?,?) on conflict do update set up=up+excluded.up, down=down+excluded.down,
                lanup=lanup+excluded.lanup, landown=landown+excluded.landown, conns=conns+excluded.conns, blocked=blocked+excluded.blocked")?
                .execute(params![hour, a, v[0], v[1], v[2], v[3], v[4], v[5]])?;
        }
        for ((a, ip, port, b), v) in &places {
            let host = self.names.get(ip);
            if !host.is_empty() && new.contains(&(a.clone(), ip.clone())) {
                // looked up again: a name from earlier may be wrong, so both stay
                let old: Option<String> = c.prepare_cached("select host from places where day=? and app=? and ip=? and port=? and blocked=?")?
                    .query_row(params![day, a, ip, port, b], |r| r.get(0)).optional()?;
                if let Some(old) = old.filter(|o| !o.is_empty() && o != host) {
                    c.execute("update places set host=? where day=? and app=? and ip=? and port=? and blocked=?",
                        params![join(old.split(" / ").chain(host.split(" / "))), day, a, ip, port, b])?;
                }
            }
            c.prepare_cached("insert into places values(?,?,?,?,?,?,?,?,?,?,?) on conflict do update set up=up+excluded.up, down=down+excluded.down,
                conns=conns+excluded.conns, last=excluded.last, host=case when host='' then excluded.host else host end")?
                .execute(params![day, a, ip, port, b, host, v[0] as i64, v[1] as i64, v[2] as i64, t, t])?;
        }
        Ok(c.commit()?)
    }

    pub fn tidy(&self) -> Res<()> {
        let old = self.midnight(now())? - KEEP_DAYS * DAY;
        self.db.execute("delete from traffic where hour < ?", [old])?;
        self.db.execute("delete from places where day < ?", [old])?;
        Ok(())
    }

    /// the start of the day, in this computer's time zone (SQLite knows it)
    fn midnight(&self, t: i64) -> Res<i64> {
        Ok(self.db.prepare_cached("select cast(strftime('%s', ?, 'unixepoch', 'localtime', 'start of day', 'utc') as int)")?.query_row([t], |r| r.get(0))?)
    }

    // ---- answers --------------------------------------------------------------------------------------------------
    pub fn status(&mut self, range: &str, app: &str) -> Res<String> {
        if self.last.elapsed() > Duration::from_millis(1500) {
            self.tick()?; // fresh numbers for whoever looks
        }
        let today = self.midnight(now())?;
        // noon of the day n days ago, then its midnight: right across a change to summer time too
        let back = |n: i64| self.midnight(today + DAY / 2 - n * DAY);
        let start = back(match range { "7d" => 6, "30d" => 29, _ => 0 })?;
        let mut run: BTreeMap<&str, bool> = BTreeMap::new();
        for u in self.units.values() {
            *run.entry(&u.app).or_default() |= u.is_app;
        }
        let mut sums: BTreeMap<String, [i64; 6]> = BTreeMap::new();
        let mut q = self.db.prepare_cached("select app, sum(up), sum(down), sum(lanup), sum(landown), sum(conns), sum(blocked) from traffic where hour >= ? group by app")?;
        for r in q.query_map([start], |r| Ok((r.get(0)?, [r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?, r.get(5)?, r.get(6)?])))? {
            let (a, v) = r?;
            sums.insert(a, v);
        }
        let ids: BTreeSet<&str> = run.keys().copied().chain(sums.keys().map(String::as_str))
            .chain(self.state.apps.iter().filter(|(_, a)| a.seen.is_some() || a.mode.as_deref() != Some("online")).map(|(i, _)| i.as_str()))
            .filter(|i| run.contains_key(i) || self.state.apps.get(*i).is_some_and(|a| a.gone.is_none())).collect(); // uninstalled: only in the totals
        let (mut apps, mut waiting) = (Map::new(), vec![]);
        for a in &ids {
            let st = self.state.apps.get(*a).cloned().unwrap_or_default();
            let running = run.get(a).copied();
            let (mode, asks) = self.mode(a, running.unwrap_or(!st.service));
            let own = match st.mode.as_deref() {
                m if st.allowed => m.unwrap_or("online"),
                Some("paused") => "paused",
                _ if asks => "new",
                _ => "online",
            };
            let u = sums.get(*a).copied().unwrap_or_default();
            let r = self.rate.get(*a).copied().unwrap_or_default();
            apps.insert(a.to_string(), json!({"mode": own, "now": mode.name(), "running": running.is_some(), "app": running.unwrap_or(false),
                "once": self.once.contains(*a), "allowed": st.allowed || st.service, "up": u[0], "down": u[1], "lanup": u[2], "landown": u[3],
                "conns": u[4], "blocked": u[5], "rate": [r.0.round() as i64, r.1.round() as i64], "seen": st.seen.unwrap_or(0)}));
            if asks && running.is_some() {
                let place = self.db.prepare_cached("select ip, port, host from places where app=? and blocked=1 order by last desc limit 1")?
                    .query_row([a], |r| Ok((r.get::<_, String>(0)?, r.get::<_, i64>(1)?, r.get::<_, String>(2)?))).optional()?;
                if let Some((ip, port, host)) = place {
                    let host = if host.is_empty() { ip.clone() } else { host };
                    waiting.push(json!({"id": a, "ip": ip, "port": port, "host": host}));
                }
            }
        }
        let mut hours: BTreeMap<String, [i64; 24]> = BTreeMap::new();
        let mut q = self.db.prepare_cached("select cast(strftime('%H', hour, 'unixepoch', 'localtime') as int), app, sum(up) from traffic where hour >= ? group by 1, 2")?;
        for r in q.query_map([start], |r| Ok((r.get::<_, usize>(0)?, r.get(1)?, r.get::<_, i64>(2)?)))? {
            let (h, a, up) = r?;
            hours.entry(a).or_default()[h % 24] += up;
        }
        let feed: Vec<Value> = self.db.prepare_cached(
            "select app, max(host), min(ip), port, min(first), blocked from places where day=? group by app, case when host='' then ip else host end, blocked
             order by min(first) desc limit 12")?.query_map([today], |r| {
                let (host, ip): (String, String) = (r.get(1)?, r.get(2)?);
                Ok(json!({"app": r.get::<_, String>(0)?, "host": if host.is_empty() { ip } else { host }, "port": r.get::<_, i64>(3)?,
                    "first": r.get::<_, i64>(4)?, "blocked": r.get::<_, bool>(5)?}))
            })?.collect::<Result<_, _>>()?;
        // who was blocked, and where it wanted to go
        let tried: Vec<Value> = self.db.prepare_cached(
            "select app, case when host='' then ip else host end as h, min(ip), count(distinct ip), port, sum(conns), max(last) from places
             where day >= ? and blocked=1 group by app, h, port order by max(last) desc limit 300")?.query_map([start], |r| {
                Ok(json!({"app": r.get::<_, String>(0)?, "host": r.get::<_, String>(1)?, "ip": r.get::<_, String>(2)?, "ips": r.get::<_, i64>(3)?,
                    "port": r.get::<_, i64>(4)?, "conns": r.get::<_, i64>(5)?, "last": r.get::<_, i64>(6)?}))
            })?.collect::<Result<_, _>>()?;
        let quiet: Vec<&String> = self.state.apps.iter().filter(|(i, a)| a.allowed && a.gone.is_none() && !ids.contains(i.as_str())).map(|x| x.0).collect();
        let all = self.rate.get("").copied().unwrap_or_default();
        let sum = |i: usize| sums.values().map(|v| v[i]).sum::<i64>();
        let mut out = json!({"engine": "plug", "paused": self.state.paused, "rate": {"up": all.0.round() as i64, "down": all.1.round() as i64},
            "spark": self.spark, "apps": apps, "waiting": waiting, "quiet": quiet, "hours": hours, "feed": feed, "tried": tried,
            "totals": {"up": sum(0), "down": sum(1), "blocked": sum(5)}});
        if !app.is_empty() {
            let mut days: Vec<(i64, i64)> = vec![];
            for n in (0..7).rev() {
                days.push((back(n)?, 0));
            }
            let mut q = self.db.prepare_cached("select hour, up from traffic where app=? and hour >= ?")?;
            for r in q.query_map(params![app, days[0].0], |r| Ok((r.get::<_, i64>(0)?, r.get::<_, i64>(1)?)))? {
                let (h, up) = r?;
                if let Some(d) = days.iter_mut().rev().find(|d| d.0 <= h) {
                    d.1 += up;
                }
            }
            let mut places: Vec<Value> = vec![];
            for b in [0, 1] {
                let mut q = self.db.prepare_cached(
                    "select case when host='' then ip else host end as h, min(ip), count(distinct ip), port, sum(up), sum(down), sum(conns), max(last), blocked
                     from places where app=? and day >= ? and blocked=? group by h, port order by sum(up) desc, sum(conns) desc limit 40")?;
                for r in q.query_map(params![app, start, b], |r| Ok(json!({"host": r.get::<_, String>(0)?, "ip": r.get::<_, String>(1)?,
                    "ips": r.get::<_, i64>(2)?, "port": r.get::<_, i64>(3)?, "up": r.get::<_, i64>(4)?, "down": r.get::<_, i64>(5)?,
                    "conns": r.get::<_, i64>(6)?, "last": r.get::<_, i64>(7)?, "blocked": r.get::<_, i64>(8)?})))? {
                    places.push(r?);
                }
            }
            let units: Vec<&str> = self.units.iter().filter(|(_, u)| u.app == app).filter_map(|(p, _)| p.rsplit('/').next()).collect();
            out["detail"] = json!({"days": days, "units": units, "places": places});
        }
        Ok(out.to_string())
    }

    /// changes whenever the closed widget would look different (a cut, a new app, a question); says nothing else
    pub fn stamp(&self) -> Res<String> {
        let mut h = DefaultHasher::new();
        (self.born, self.state.json().to_string(), &self.once).hash(&mut h);
        let mut run: BTreeMap<&str, bool> = BTreeMap::new();
        for u in self.units.values() {
            *run.entry(&u.app).or_default() |= u.is_app;
        }
        for (a, _) in run.iter().filter(|(a, i)| self.mode(a, **i).1) {
            if self.db.prepare_cached("select 1 from places where app=? and blocked=1 limit 1")?.exists([a])? {
                a.hash(&mut h);
            }
        }
        Ok(format!("{:016x}", h.finish()))
    }

    pub fn need(&self, c: &Change) -> Need {
        match c {
            Change::SetAll(true) => Need::Cut,
            Change::SetAll(false) => Need::Plug,
            Change::Answer(_, how) if how == "block" => Need::Cut,
            Change::Answer(..) => Need::Allow,
            Change::SetMode(_, m) if m == "paused" => Need::Cut,
            Change::SetMode(apps, _) => {
                let services: HashSet<&str> = self.units.values().filter(|u| !u.is_app).map(|u| u.app.as_str()).collect();
                let known = |a: &String| services.contains(a.as_str()) || self.state.apps.get(a).is_some_and(|x| x.allowed);
                if apps.iter().all(known) { Need::Plug } else { Need::Allow }
            }
        }
    }

    pub fn change(&mut self, c: Change) -> Res<()> {
        match c {
            Change::SetAll(paused) => self.state.paused = paused,
            Change::Answer(app, how) => match how.as_str() {
                "once" => { self.once.insert(app); }
                "block" => self.state.app(&app).mode = Some("paused".into()),
                _ => {
                    let a = self.state.app(&app);
                    (a.mode, a.allowed) = (Some("online".into()), true);
                }
            },
            Change::SetMode(apps, mode) => for app in apps {
                if mode == "paused" {
                    self.once.remove(&app);
                }
                let a = self.state.app(&app);
                if mode == "paused" {
                    if a.allowed || a.mode.is_some() {
                        a.back = match a.mode.take().as_deref() {
                            Some("paused") => a.back.take().or(Some("online".into())),
                            m => Some(m.unwrap_or("online").into()),
                        };
                    }
                    a.mode = Some(mode.clone());
                } else {
                    a.mode = Some(if mode == "plug" { a.back.take().unwrap_or("online".into()) } else { mode.clone() });
                    a.allowed = true;
                }
            },
        }
        let saved = self.state.save();
        self.scan(true); // the rules first: a full disk must not keep an app online that was just cut
        Ok(saved?)
    }
}
