//! What the user decided: /var/lib/app-plug/state.json. Same file as the first (Python) engine wrote.
use crate::units::installed;
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;
use std::fs::{self, File};
use std::io::{self, Write};
use std::path::PathBuf;

#[derive(Clone, Default, PartialEq, Debug)]
pub struct App {
    pub mode: Option<String>, // online | lan | paused; none: never decided
    pub back: Option<String>, // what plugging back in gives back
    pub allowed: bool,
    pub service: bool, // a background service, not started by the desktop: does not have to ask
    pub seen: Option<i64>,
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
                let mut known = running();
                for (i, other) in installed() {
                    known.extend([i, other]);
                }
                for i in known.into_iter().filter(|i| !i.is_empty()) {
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
                        service: a["service"] == true, seen: a["seen"].as_i64() });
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
            if let Some(t) = a.seen {
                o.insert("seen".into(), json!(t));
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

    pub fn app(&mut self, id: &str) -> &mut App {
        self.apps.entry(id.to_string()).or_default()
    }
}
