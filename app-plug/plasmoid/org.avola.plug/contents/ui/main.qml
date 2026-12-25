// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// PLUG – "Pause Lovely Uplinks Globally" – the widget (Markus 2026-12-23).
// Three levels: the dock strip (in a vertical side panel: guitar, pause, one icon per category) or the guitar
// alone (in the top bar) → the pop-up (one category or all of them, plug / unplug per app) → the PLUG window
// (history, places, rules). Everything it shows comes from `app-plug status --json`; everything it
// changes is a command (`app-plug …`). Markus 2026-12-24: cutting is one click; letting back in is two clicks (red
// for 4 s, the second one does it – as Avola's power buttons); only an app that was never online before needs the
// admin password (polkit asks). Off by default: until PLUG is switched on, nothing is counted and nothing blocked.
// Devices (Markus 2026-12-23): Bluetooth and the microphone are KDE's own switches, only flipped here.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    // The pin (Pin.qml): KDE's own keep-open switch, kept in the config
    property bool pinned: Plasmoid.configuration.pin
    onPinnedChanged: if (Plasmoid.configuration.pin !== pinned) Plasmoid.configuration.pin = pinned
    hideOnWindowDeactivate: !pinned
    // Roundness (Avola settings → Desktop → Roundness, written here by avola-dock buttons)
    readonly property real round: Math.max(0, Math.min(1, (Plasmoid.configuration.buttonRadius ?? 100) / 100))
    readonly property real pillOpacity: Math.max(0, Math.min(1, (Plasmoid.configuration.buttonOpacity ?? 12) / 100))
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Exec { id: execSource }
    readonly property var exec: execSource

    // --- state, read from the service ------------------------------------------------------------
    property var st: null              // { paused, rate {up, down}, spark [], waiting [], categories [] }
    property string msg: ""            // one line at the bottom of the pop-up ("⚠ …")
    property string focusCat: ""       // the category opened from the dock; "" = all of them
    readonly property var cats: (st && st.categories ? st.categories : []).map(c => Object.assign({}, c, { name: catName(c.id) }))
    readonly property bool off: !!(st && st.off)
    function catName(id) {
        return ({ ai: i18n("AI"), web: i18n("Web browsers"), office: i18n("Office"), mail: i18n("Mail and chat"), system: i18n("System"),
                  games: i18n("Games"), other: i18n("Other apps"), devices: i18n("Devices") })[id] || id;
    }
    readonly property var waiting: st && st.waiting ? st.waiting : []
    readonly property bool paused: !!(st && st.paused)

    function refresh() {
        // closed: without the devices, asking Bluetooth and the sound system every time costs more than the rest
        const light = !expanded && st;
        exec.run("app-plug status --json" + (light ? " --light" : ""), (code, out, err) => {
            try {
                const n = JSON.parse(out);
                if (light && root.st) for (const c of n.categories) if (c.devices) c.items = (root.st.categories.find(o => o.devices) || c).items;
                root.st = n; if (code === 0 && root.msg.indexOf("⚠") !== 0) root.msg = ""; }
            catch (e) { root.msg = "⚠ " + ((err || "").trim().split("\n").pop() || i18n("PLUG's service does not answer")); }
        });
    }
    // the command answers in English; these three can reach the user
    function said(t) {
        t = String(t).trim().split("\n").pop();
        return ({ "Not allowed – nothing was changed.": i18n("Not allowed – nothing was changed."),
                  "PLUG was not switched on.": i18n("PLUG was not switched on."),
                  "PLUG was not switched off.": i18n("PLUG was not switched off.") })[t] || t;
    }
    // Every change: a command, then the status again.
    function act(cmd) {
        exec.run(cmd, (code, out, err) => {
            root.msg = code === 0 ? "" : "⚠ " + said(err || out || "");
            root.refresh();
        });
    }
    // Open: everything, every 2 s. Closed: every 10 s only the engine's stamp (one tiny bus call); the whole status
    // when the stamp says that something changed, and once a minute anyway.
    Timer { interval: root.expanded ? 2000 : 10000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: root.expanded || !root.st ? root.refresh() : root.peek() }
    property string stamp: ""
    property int quiet: 0
    function peek() {
        exec.run("busctl --system --timeout=5 call io.github.markuspeter.Plug1 /io/github/markuspeter/Plug1 io.github.markuspeter.Plug1 Stamp 2>/dev/null", (code, out) => {
            const now = code === 0 ? out.trim() : "off";
            if (now === stamp && ++quiet < 6) return;
            stamp = now; quiet = 0; refresh();
        });
    }

    // Less strict needs two clicks: the first turns the button red, the second (within 4 s) does it.
    property string armed: ""
    Timer { id: disarm; interval: 4000; onTriggered: root.armed = "" }
    function twice(key, cmd) {
        if (armed !== key) { armed = key; disarm.restart(); return; }
        armed = ""; act(cmd);
    }
    function q(id) { return "'" + String(id).replace(/'/g, "") + "'"; }
    function setApp(id, on) {
        const cmd = "app-plug app " + q(id) + (on ? " plug" : " unplug");
        if (on) twice("app:" + id, cmd); else act(cmd);
    }
    function setCategory(id, on) {
        const cmd = "app-plug category " + q(id) + (on ? " plug" : " unplug");
        if (on) twice("cat:" + id, cmd); else act(cmd);
    }
    function setAll(unplug)   { if (unplug) act("app-plug all unplug"); else twice("all", "app-plug all plug"); }
    function answer(id, how)  { act("app-plug answer " + q(id) + " " + how); }      // allow | once | block
    function switchOn()       { act("app-plug on"); }
    function setDevice(id, on){ act("app-plug device " + q(id) + (on ? " on" : " off")); }
    function openWindow(page) { exec.run("app-plug window" + (page ? " --page " + page : "") + " >/dev/null 2>&1 &", null); }
    function openCategory(id) {
        if (expanded && focusCat === id) { expanded = false; return; }
        focusCat = id; expanded = true;
    }

    // --- folded category headings (Sub.qml) ------------------------------------------------------
    readonly property var folded: (Plasmoid.configuration.foldedSections || "").split(",").filter(x => x)
    function isFolded(k) { return folded.indexOf(k) >= 0; }
    function toggleFold(k) {
        const f = folded.slice(); const i = f.indexOf(k);
        if (i >= 0) f.splice(i, 1); else f.push(k);
        Plasmoid.configuration.foldedSections = f.join(",");
    }

    // --- text helpers -----------------------------------------------------------------------------
    function bytes(v, perSecond) {
        if (v === undefined || v === null || isNaN(v)) return "–";
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0;
        while (v >= 1000 && i < u.length - 1) { v /= 1000; i++; }
        return ((v >= 100 || i === 0) ? Math.round(v) : v.toFixed(1)) + " " + u[i] + (perSecond ? "/s" : "");
    }
    function onlineCount(c) { return (c.apps || []).filter(a => a.on && !paused).length; }

    toolTipMainText: "PLUG"
    toolTipSubText: off ? i18n("Switched off – every app is online")
                           : paused ? i18n("Every app is unplugged")
                           : i18n("%1 of %2 apps plugged in", cats.reduce((n, c) => n + onlineCount(c), 0), cats.reduce((n, c) => n + (c.apps || []).length, 0))

    preferredRepresentation: compactRepresentation
    compactRepresentation: Compact { app: root }
    fullRepresentation: Panel { app: root }
}
