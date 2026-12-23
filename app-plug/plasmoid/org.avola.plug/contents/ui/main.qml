// PLUG – "Pause Lovely Uplinks Globally" – the widget (Markus 2026-12-23).
// Three levels: the dock strip (in a vertical side panel: guitar, pause, one icon per category) or the guitar
// alone (in the top bar) → the pop-up (one category or all of them, plug / unplug per app) → the PLUG window
// (history, places, rules). Everything it shows comes from `app-plug status --json`; everything it
// changes is a command (`app-plug …`), which asks for the admin password through polkit every time.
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
    readonly property var cats: st && st.categories ? st.categories : []
    readonly property var waiting: st && st.waiting ? st.waiting : []
    readonly property bool paused: !!(st && st.paused)

    function refresh() {
        exec.run("app-plug status --json", (code, out, err) => {
            try { root.st = JSON.parse(out); if (code === 0 && root.msg.indexOf("⚠") !== 0) root.msg = ""; }
            catch (e) { root.msg = "⚠ " + ((err || "").trim().split("\n").pop() || i18n("PLUG's service does not answer")); }
        });
    }
    // Every change: a command, then the status again. The command asks for the password (polkit).
    function act(cmd) {
        exec.run(cmd, (code, out, err) => {
            root.msg = code === 0 ? "" : "⚠ " + ((err || out || "").trim().split("\n").pop());
            root.refresh();
        });
    }
    Timer { interval: root.expanded ? 1000 : 5000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: root.refresh() }

    function setApp(id, on)   { act("app-plug app " + id + (on ? " plug" : " unplug")); }
    function setAll(pause)    { act("app-plug all " + (pause ? "pause" : "resume")); }
    function answer(id, how)  { act("app-plug answer " + id + " " + how); }      // allow | once | block
    function setDevice(id, on){ act("app-plug device " + id + (on ? " on" : " off")); }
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
    toolTipSubText: paused ? i18n("Everything is paused – nothing leaves the computer")
                           : i18n("Network per app – ↑ %1 now", bytes(st && st.rate ? st.rate.up : NaN, true))

    preferredRepresentation: compactRepresentation
    compactRepresentation: Compact { app: root }
    fullRepresentation: Panel { app: root }
}
