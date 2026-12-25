// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
//! PLUG's own nftables table, "inet plug". Nobody else's table is ever touched.
use crate::run::run;
use serde_json::Value;
use std::time::Duration;

const LIMIT: Duration = Duration::from_secs(20);
const LAN4: &str = "10.0.0.0/8, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16, 224.0.0.0/4, 255.255.255.255";
const LAN6: &str = "fc00::/7, fe80::/10, ff00::/8";
pub const CLEAR: &str = "add table inet plug\ndelete table inet plug\n";

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Mode {
    Online,
    Lan,
    Paused,
}

impl Mode {
    pub fn name(self) -> &'static str {
        match self { Mode::Online => "online", Mode::Lan => "lan", Mode::Paused => "paused" }
    }
    pub fn from(s: &str) -> Option<Mode> {
        [Mode::Online, Mode::Lan, Mode::Paused].into_iter().find(|m| m.name() == s)
    }
}

pub fn load(rules: &str) -> Result<(), String> {
    let (ok, _, err) = run(&["nft", "-f", "-"], rules, LIMIT);
    if ok { Ok(()) } else { Err(err) }
}

/// nft -j list …; None when it is not there
pub fn list(what: &[&str]) -> Option<Vec<Value>> {
    let (ok, out, _) = run(&[&["nft", "-j", "list"], what].concat(), "", LIMIT);
    let mut v: Value = if ok { serde_json::from_str(&out).ok()? } else { return None };
    match v["nftables"].take() { Value::Array(a) => Some(a), _ => None }
}

pub fn base() -> String {
    format!(r#"{CLEAR}table inet plug {{
  set lan4 {{ type ipv4_addr; flags interval; elements = {{ {LAN4} }}; }}
  set lan6 {{ type ipv6_addr; flags interval; elements = {{ {LAN6} }}; }}
  counter all_up {{ }}
  counter all_down {{ }}
  chain count_up {{ oifname "lo" return; ip daddr @lan4 return; ip6 daddr @lan6 return; counter name all_up; }}
  chain count_down {{ iifname "lo" return; ip saddr @lan4 return; ip6 saddr @lan6 return; counter name all_down; }}
  chain units_out {{ }}
  chain units_in {{ }}
  chain out {{ type filter hook output priority -10; policy accept; jump units_out; jump count_up; }}
  chain in {{ type filter hook input priority -10; policy accept; jump count_down; jump units_in; }}
}}
"#)
}

/// counters, sets and chains of one app (k: its number)
pub fn app_objects(k: u32) -> String {
    let mut t = String::new();
    for n in ["up", "down", "lanup", "landown", "new", "cut"] {
        t += &format!("add counter inet plug {n}_{k}\n");
    }
    for n in ["u", "d", "n", "b"] {
        for v in ["4", "6"] {
            t += &format!("add set inet plug {n}{v}_{k} {{ type ipv{v}_addr . inet_service; size 4096; flags dynamic,timeout; timeout 1h; }}\n");
        }
    }
    t + &format!("add chain inet plug out_{k}\nadd chain inet plug in_{k}\n")
}

/// asks: paused because it waits for its first answer (names may be looked up)
pub fn app_rules(k: u32, mode: Mode, asks: bool) -> String {
    let (mut o, mut i): (Vec<String>, Vec<String>) = (vec![], vec![]);
    if mode == Mode::Paused && !asks {
        o.push("oifname \"lo\" meta l4proto { tcp, udp } th dport 53 reject".into());
    }
    o.push("oifname \"lo\" return".into());
    i.push("iifname \"lo\" return".into());
    if mode != Mode::Paused {
        for (ip, v) in [("ip", 4), ("ip6", 6)] {
            o.push(format!("{ip} daddr @lan{v} counter name lanup_{k} return"));
            i.push(format!("{ip} saddr @lan{v} counter name landown_{k} return"));
        }
    }
    let place = |new: &str, set: &str, dir: char| [("ip", 4), ("ip6", 6)].map(|(ip, v)| {
        format!("meta l4proto {{ tcp, udp }} {new}update @{set}{v}_{k} {{ {ip} {dir}addr . th {dir}port counter }}")
    });
    if mode == Mode::Online {
        o.push(format!("ct state new counter name new_{k}"));
        o.extend(place("ct state new ", "n", 'd'));
        o.push(format!("counter name up_{k}"));
        o.extend(place("", "u", 'd'));
        i.push(format!("counter name down_{k}"));
        i.extend(place("", "d", 's'));
    } else {
        o.push(format!("ct state new counter name cut_{k}"));
        o.extend(place("ct state new ", "b", 'd'));
        o.push("meta l4proto tcp reject with tcp reset".into());
        o.push("reject with icmpx type admin-prohibited".into());
        i.push("drop".into());
    }
    let mut t = format!("flush chain inet plug out_{k}\nflush chain inet plug in_{k}\n");
    for r in o {
        t += &format!("add rule inet plug out_{k} {r}\n");
    }
    for r in i {
        t += &format!("add rule inet plug in_{k} {r}\n");
    }
    t
}
