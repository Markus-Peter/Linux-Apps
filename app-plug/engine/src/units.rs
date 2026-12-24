//! systemd unit name → app id, and the apps installed on this computer.
use nix::unistd::{Uid, User};
use std::collections::BTreeMap;
use std::fs::{self, OpenOptions};
use std::io::Read;
use std::os::unix::fs::OpenOptionsExt;
use std::path::Path;

/// systemd writes other bytes than letters, digits, ":_." as \x2d
fn unescape(s: &str) -> String {
    let b = s.as_bytes();
    let (mut out, mut i) = (Vec::with_capacity(b.len()), 0);
    while i < b.len() {
        if b[i] == b'\\' && b.get(i + 1) == Some(&b'x') {
            if let Some(v) = s.get(i + 2..i + 4).and_then(|h| u8::from_str_radix(h, 16).ok()) {
                out.push(v);
                i += 4;
                continue;
            }
        }
        out.push(b[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// (id, is_app) of a unit in app.slice. is_app: started by the desktop, so a new one has to ask first.
pub fn app_of(unit: &str) -> Option<(String, bool)> {
    let (mut base, kind) = unit.rsplit_once('.')?;
    match kind {
        "service" => base = base.split('@').next().unwrap_or(base),
        "scope" => {}
        _ => return None,
    }
    let Some(mut id) = base.strip_prefix("app-") else {
        return Some((unescape(base), false));
    };
    if kind == "scope" {
        // app[-launcher]-<id>-<random>.scope
        if let Some((head, tail)) = id.rsplit_once('-') {
            if !tail.is_empty() && tail.bytes().all(|c| c.is_ascii_hexdigit()) {
                id = head;
            }
        }
    }
    // a raw "-" splits off the launcher; ids have \x2d
    if let Some((_, rest)) = id.split_once('-') {
        id = rest;
    }
    Some((unescape(id), true))
}

pub fn valid_id(i: &str) -> bool {
    !i.is_empty() && i.chars().count() < 200 && i.chars().all(|c| c.is_alphanumeric() || "_.+@:- ".contains(c))
}

/// Every app installed right now, {menu entry: the other name it may run under}. Some apps move into a unit of their
/// own name after the start (Claude Desktop: avola-claude-desktop → com.anthropic.Claude); the menu entry knows
/// that name (StartupWMClass).
pub fn installed() -> BTreeMap<String, String> {
    let mut dirs: Vec<String> = ["/usr/share/applications", "/usr/local/share/applications", "/etc/xdg/autostart",
        "/var/lib/flatpak/exports/share/applications"].map(String::from).to_vec();
    for e in fs::read_dir("/run/user").into_iter().flatten().flatten() {
        let uid = e.file_name().to_str().and_then(|n| n.parse().ok());
        if let Some(u) = uid.and_then(|u| User::from_uid(Uid::from_raw(u)).ok().flatten()) {
            let home = u.dir.to_string_lossy().into_owned();
            for d in [".local/share/applications", ".config/autostart", ".local/share/flatpak/exports/share/applications"] {
                dirs.push(format!("{home}/{d}"));
            }
        }
    }
    let mut out = BTreeMap::new();
    for d in dirs {
        walk(Path::new(&d), "", 0, &mut out);
    }
    out
}

fn walk(dir: &Path, prefix: &str, depth: u8, out: &mut BTreeMap<String, String>) {
    for e in fs::read_dir(dir).into_iter().flatten().flatten() {
        let name = e.file_name();
        let Some(name) = name.to_str() else { continue };
        if e.file_type().is_ok_and(|t| t.is_dir()) {
            if depth < 8 {
                walk(&e.path(), &format!("{prefix}{name}-"), depth + 1, out);
            }
        } else if let Some(id) = name.strip_suffix(".desktop") {
            let v = out.entry(format!("{prefix}{id}")).or_default();
            if v.is_empty() {
                *v = window_class(&e.path());
            }
        }
    }
}

/// Menu entries in a home folder belong to the user, so read them with care: plain files only, never wait, 200 kB at most.
fn window_class(p: &Path) -> String {
    let read = || -> std::io::Result<String> {
        let f = OpenOptions::new().read(true).custom_flags(nix::libc::O_NONBLOCK).open(p)?;
        let mut b = Vec::new();
        if f.metadata()?.is_file() {
            f.take(200_000).read_to_end(&mut b)?;
        }
        Ok(String::from_utf8_lossy(&b).into_owned())
    };
    let text = read().unwrap_or_default();
    let c = text.lines().find_map(|l| l.strip_prefix("StartupWMClass=")).unwrap_or("").trim();
    if valid_id(c) { c.to_string() } else { String::new() }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn unit_names() {
        for (unit, id, app) in [
            ("app-org.mozilla.firefox@1a2b.service", "org.mozilla.firefox", true),
            ("app-flatpak-org.kde.kcalc-4711.scope", "org.kde.kcalc", true),
            ("app-com.anthropic.Claude-31.scope", "com.anthropic.Claude", true),
            (r"app-avola\x2dclaude\x2ddesktop@1.service", "avola-claude-desktop", true),
            (r"app-gnome-my\x2dapp-12.scope", "my-app", true),
            (r"app-\xc3\xbcn\xc3\xaf-6.scope", "ünï", true),
            (r"xdg\x2dportal.service", "xdg-portal", false),
            (r"app-odd\x@1.service", r"odd\x", true),
        ] {
            assert_eq!(app_of(unit), Some((id.to_string(), app)), "{unit}");
        }
        assert_eq!(app_of("a.slice"), None);
        assert_eq!(app_of("nothing"), None);
        assert!(valid_id("org.kde.a-b") && !valid_id("a\"b") && !valid_id("a;b") && !valid_id("") && !valid_id("a\nb"));
    }
}
