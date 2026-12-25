// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
//! address → the names it was looked up under, from systemd-resolved's cache. Big delivery networks put many websites on
//! one address; then resolved cannot tell which app asked for which name, and all candidates are kept ("a / b").
use crate::run::run;
use std::collections::{BTreeSet, HashMap, HashSet};
use std::time::{Duration, Instant};

const MOST: usize = 20_000;

#[derive(Default)]
pub struct Names {
    ip: HashMap<String, (String, u64)>,
    alias: HashMap<String, (BTreeSet<String>, u64)>, // kept: aliases leave the cache before their addresses do
    tried: HashMap<(String, String), Instant>,       // (app, address) → when we last looked
    round: u64,
}

impl Names {
    pub fn get(&self, ip: &str) -> &str {
        self.ip.get(ip).map_or("", |x| &x.0)
    }

    /// The pairs worth a look: an app reaches an address for the first time in an hour; one without a name again after a minute.
    pub fn missing(&mut self, pairs: impl Iterator<Item = (String, String)>) -> HashSet<(String, String)> {
        let now = Instant::now();
        let new: HashSet<_> = pairs.filter(|p| {
            let wait = if self.ip.contains_key(&p.1) { 3600 } else { 60 };
            self.tried.get(p).map_or(true, |t| now.duration_since(*t).as_secs() >= wait)
        }).collect();
        self.tried.retain(|_, t| now.duration_since(*t).as_secs() < 3600);
        self.tried.extend(new.iter().map(|p| (p.clone(), now)));
        new
    }

    pub fn refresh(&mut self) {
        let (ok, out, _) = run(&["resolvectl", "show-cache", "--no-pager"], "", Duration::from_secs(5));
        if ok {
            self.read(&out);
        }
    }

    pub fn read(&mut self, text: &str) {
        self.round += 1;
        let (mut addr, mut alias): (Vec<(&str, &str)>, HashMap<&str, BTreeSet<String>>) = (vec![], HashMap::new());
        for line in text.lines() {
            let w: Vec<&str> = line.split_whitespace().collect();
            let [name, "IN", kind, value] = w[..] else { continue };
            let name = name.trim_end_matches('.');
            match kind {
                "CNAME" => { alias.entry(value.trim_end_matches('.')).or_default().insert(name.to_string()); }
                "A" | "AAAA" => addr.push((name, value)),
                _ => {}
            }
        }
        for (to, names) in alias {
            self.alias.insert(to.to_string(), (names, self.round));
        }
        let mut found: HashMap<&str, BTreeSet<String>> = HashMap::new();
        for (name, ip) in addr {
            found.entry(ip).or_default().extend(self.asked(name));
        }
        for (ip, names) in found {
            self.ip.insert(ip.to_string(), (join(names.iter().map(String::as_str)), self.round));
        }
        // far too many: forget what was not in the cache lately
        if self.ip.len() > MOST {
            self.ip.retain(|_, x| x.1 + 200 > self.round);
        }
        if self.alias.len() > MOST {
            self.alias.retain(|_, x| x.1 + 200 > self.round);
        }
    }

    /// back along the aliases to the names somebody really asked for
    fn asked(&self, name: &str) -> BTreeSet<String> {
        let (mut out, mut todo, mut seen) = (BTreeSet::new(), vec![name], HashSet::new());
        while let Some(n) = todo.pop() {
            if !seen.insert(n) {
                continue;
            }
            match self.alias.get(n) {
                Some((up, _)) => todo.extend(up.iter().map(String::as_str)),
                None => { out.insert(n.to_string()); }
            }
        }
        if out.is_empty() { BTreeSet::from([name.to_string()]) } else { out }
    }
}

/// "a / b / c / …": the shortest three
pub fn join<'a>(names: impl Iterator<Item = &'a str>) -> String {
    let all: HashSet<&str> = names.filter(|n| !n.is_empty()).collect();
    let mut v: Vec<&str> = all.iter().copied().filter(|n| *n != "…").collect();
    v.sort_by_key(|n| (n.len(), *n));
    if v.len() > 3 || all.contains("…") {
        v.truncate(3);
        v.push("…");
    }
    v.join(" / ")
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn aliases() {
        let mut n = Names::default();
        n.read("www.mozilla.org IN CNAME m.fastly.net\nm.fastly.net IN A 1.2.3.4\ndl.flathub.org IN CNAME d.fastly.net\n\
                aus5.mozilla.org IN CNAME d.fastly.net\nd.fastly.net IN A 5.5.5.5\nloop.a IN CNAME loop.b\nloop.b IN CNAME loop.a\n\
                loop.a IN A 6.6.6.6\nsome other line\n");
        n.read("m.fastly.net IN AAAA 2001:db8::5\n");
        assert_eq!(n.get("1.2.3.4"), "www.mozilla.org");
        assert_eq!(n.get("2001:db8::5"), "www.mozilla.org"); // the alias itself is no longer in the cache
        assert_eq!(n.get("5.5.5.5"), "dl.flathub.org / aus5.mozilla.org");
        assert_eq!(n.get("6.6.6.6"), "loop.a");
        assert_eq!(n.get("7.7.7.7"), "");
        let p = |a: &str| std::iter::once((a.to_string(), "5.5.5.5".to_string()));
        assert_eq!((n.missing(p("a")).len(), n.missing(p("a")).len(), n.missing(p("b")).len()), (1, 0, 1));
        assert_eq!(join("dd / a / bbb / cc".split(" / ")), "a / cc / dd / …");
    }
}
