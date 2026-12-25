// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
//! What the user decided: /var/lib/app-plug/state.json. Same file as the first (Python) engine wrote.
use crate::units::{installed, Owner};
use serde_json::{json, Map, Value};
use std::collections::{BTreeMap, BTreeSet, HashSet};
use std::fs::{self, File};
use std::io::{self, Write};
use std::path::PathBuf;

const DAY: i64 = 86400;

#[derive(Clone, Default, PartialEq, Debug)]
pub struct App {
    pub mode: Option<String>, // online | lan | paused; none: never decided
    pub back: Option<String>, // what plugging back in gives back
    pub allowed: bool,
    pub service: bool, // a background service, not started by the desktop: does not have to ask
    pub seen: Option<i64>,
    pub entry: Option<Owner>, // it has, or had, a menu entry: there, and with whom
    pub gone: Option<i64>,    // since when the menu entry is missing (uninstalled)
}

pub struct State {
    file: PathBuf,
    pub apps: BTreeMap<String, App>,
    pub paused: bool,
}

impl State {
    /// `running`: apps that are open at the very first switch-on; they and everything installed count as known.
    pub fn open(dir: &str, running: impl Fn() -> Vec<String>) -> io::Result<State> {
        let mut s = State { file: PathBuf::from(dir).join("state.json"), apps: BTreeMap::new(), paused: false };
        let text = match fs::read_to_string(&s.file) {
            Err(e) if e.kind() == io::ErrorKind::NotFound => {
                for i in running().into_iter().chain(installed().0.into_keys()) {
                    s.apps.insert(i, App { mode: Some("online".into()), allowed: true, ..App::default() });
                }
                s.save()?;
                return Ok(s);
            }
            // damaged text (not UTF-8) goes the same way as damaged JSON; anything else (disk, rights) is a real error
            Err(e) if e.kind() == io::ErrorKind::InvalidData => String::new(),
            Err(e) => return Err(e),
            Ok(t) => t,
        };
        match serde_json::from_str::<Value>(&text) {
            Ok(v) if v["apps"].is_object() => {
                s.paused = v["paused"] == true;
                for (i, a) in v["apps"].as_object().into_iter().flatten() {
                    let text = |k: &str| a[k].as_str().map(String::from);
                    s.apps.insert(i.clone(), App { mode: text("mode"), back: text("back"), allowed: a["allowed"] == true,
                        service: a["service"] == true, seen: a["seen"].as_i64(),
                        entry: a["entry"].as_u64().and_then(|u| u.try_into().ok()), gone: a["gone"].as_i64() });
                }
            }
            _ => {
                fs::rename(&s.file, s.file.with_extension("json.damaged"))?;
                eprintln!("state.json was damaged, starting again; apps have to ask first");
                s.save()?;
            }
        }
        Ok(s)
    }

    pub fn json(&self) -> Value {
        let mut apps = Map::new();
        for (i, a) in &self.apps {
            let mut o = Map::new();
            for (k, v) in [("mode", &a.mode), ("back", &a.back)] {
                if let Some(v) = v {
                    o.insert(k.into(), json!(v));
                }
            }
            for (k, v) in [("allowed", a.allowed), ("service", a.service)] {
                if v {
                    o.insert(k.into(), json!(true));
                }
            }
            for (k, v) in [("seen", a.seen), ("entry", a.entry.map(i64::from)), ("gone", a.gone)] {
                if let Some(v) = v {
                    o.insert(k.into(), json!(v));
                }
            }
            apps.insert(i.clone(), Value::Object(o));
        }
        json!({"apps": apps, "paused": self.paused, "names": 1})
    }

    /// written next to it and renamed, so a power cut never leaves half a file
    pub fn save(&self) -> io::Result<()> {
        let tmp = self.file.with_extension("json.new");
        let mut f = File::create(&tmp)?;
        f.write_all(format!("{:#}\n", self.json()).as_bytes())?;
        f.sync_all()?;
        fs::rename(&tmp, &self.file)
    }

    /// Uninstalled apps (Markus 2026-12-24): they lose their permission and every other choice, so after a new install they
    /// have to ask again. Only when the menu entry is missing for a day AND was missing at the check before (`before`),
    /// so an update, a home folder that is not there yet or a jumping clock never costs a permission. An app without a
    /// menu entry of its own was never "installed" and stays. Returns what is missing now, and whether anything changed.
    pub fn uninstalled(&mut self, now: i64, found: &BTreeMap<String, Owner>, users: &BTreeSet<Owner>, running: &HashSet<&str>,
                       before: &HashSet<String>) -> (HashSet<String>, bool) {
        let (mut missing, mut changed) = (HashSet::new(), false);
        self.apps.retain(|id, a| {
            let was = (a.entry, a.gone);
            if let Some(owner) = found.get(id) {
                (a.entry, a.gone) = (Some(*owner), None);
            } else if running.contains(id.as_str()) {
                a.gone = None;
            } else if a.entry.is_some_and(|o| o == 0 || users.contains(&o)) {
                missing.insert(id.clone());
                let since = a.gone.unwrap_or(now).min(now);
                a.gone = Some(since);
                if now - since >= DAY && before.contains(id) {
                    eprintln!("{id} was uninstalled, its permission is forgotten");
                    changed = true;
                    return false;
                }
            }
            changed |= was != (a.entry, a.gone);
            true
        });
        (missing, changed)
    }

    pub fn app(&mut self, id: &str) -> &mut App {
        self.apps.entry(id.to_string()).or_default()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn uninstalling() {
        let mut s = State { file: PathBuf::new(), apps: BTreeMap::new(), paused: false };
        for i in ["sys", "home", "script", "open"] {
            *s.app(i) = App { mode: Some("online".into()), allowed: true, ..App::default() };
        }
        let all = BTreeMap::from([("sys".to_string(), 0), ("home".to_string(), 1000), ("open".to_string(), 0)]);
        let (none, me, nobody) = (BTreeMap::new(), BTreeSet::from([1000]), BTreeSet::new());
        let (idle, open) = (HashSet::new(), HashSet::from(["open"]));
        assert_eq!(s.uninstalled(0, &all, &me, &idle, &HashSet::new()), (HashSet::new(), true));
        assert!(!s.uninstalled(5, &all, &me, &idle, &HashSet::new()).1); // nothing new: nothing to write
        // nobody logged in: his own apps can not be seen, that says nothing
        let (m, _) = s.uninstalled(10, &none, &nobody, &open, &HashSet::new());
        assert_eq!(m, HashSet::from(["sys".to_string()]));
        // back within the day (an update): as before
        s.uninstalled(DAY + 20, &all, &me, &open, &m);
        assert!(s.apps.len() == 4 && s.apps.values().all(|a| a.allowed && a.gone.is_none()));
        // really gone: only after a day, and only when two checks in a row say so
        let (m, _) = s.uninstalled(DAY * 2, &none, &me, &open, &HashSet::new());
        assert_eq!(s.uninstalled(DAY * 3 - 1, &none, &me, &open, &m).0.len(), 2);
        s.uninstalled(DAY * 9, &none, &me, &open, &HashSet::new());
        assert_eq!(s.apps.len(), 4);
        s.uninstalled(DAY * 9, &none, &me, &open, &m);
        assert_eq!(s.apps.keys().collect::<Vec<_>>(), ["open", "script"]); // open: still running; script: never had an entry
    }
}
