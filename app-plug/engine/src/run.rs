// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
//! Starting nft and resolvectl.
use std::io::{Read, Write};
use std::process::{Command, Stdio};
use std::sync::mpsc;
use std::time::Duration;

/// (worked, output, errors). A program that hangs is stopped after `limit`.
pub fn run(argv: &[&str], input: &str, limit: Duration) -> (bool, String, String) {
    let child = Command::new(argv[0]).args(&argv[1..]).env("LC_ALL", "C")
        .stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn();
    let mut child = match child {
        Ok(c) => c,
        Err(e) => return (false, String::new(), format!("{}: {e}", argv[0])),
    };
    let (tx, rx) = mpsc::channel();
    let (mut to, mut out, mut err) = (child.stdin.take(), child.stdout.take(), child.stderr.take());
    let (input, tx2) = (input.to_string(), tx.clone());
    std::thread::spawn(move || {
        if let Some(t) = to.as_mut() {
            let _ = t.write_all(input.as_bytes());
        }
    });
    let read = |p: &mut dyn Read| {
        let mut b = Vec::new();
        let _ = p.read_to_end(&mut b);
        String::from_utf8_lossy(&b).into_owned()
    };
    std::thread::spawn(move || { let _ = tx.send((0, out.as_mut().map(|p| read(p)).unwrap_or_default())); });
    std::thread::spawn(move || { let _ = tx2.send((1, err.as_mut().map(|p| read(p)).unwrap_or_default())); });
    let mut text = [String::new(), String::new()];
    let end = std::time::Instant::now() + limit;
    for _ in 0..2 {
        match rx.recv_timeout(end.saturating_duration_since(std::time::Instant::now())) {
            Ok((i, t)) => text[i] = t,
            Err(_) => {
                let _ = child.kill();
                let _ = child.wait();
                return (false, String::new(), format!("{}: no answer", argv[0]));
            }
        }
    }
    let ok = child.wait().is_ok_and(|s| s.success());
    let [out, err] = text;
    (ok, out, err)
}
