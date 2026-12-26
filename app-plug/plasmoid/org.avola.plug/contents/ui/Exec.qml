// Runs shell commands for the widget: exec.run("avola-caffeine status",
// (code, out, err) => …). ~/.local/bin comes first in PATH, so commands
// installed with dev-install.sh (testing without an image build) win.
//
// Names (2026-12-26, measured on Markus's TUXEDO): Plasma keeps every source name for good, and each new one makes all
// later commands slower – numbered on and on, the desktop froze for seconds after some hours. So a command's number is
// used again, but only after its source has been gone for a second (at once did not work). Six identical copies:
// tests/exec-test.sh
import QtQuick
import org.kde.plasma.plasma5support as P5Support

P5Support.DataSource {
    id: src
    engine: "executable"
    connectedSources: []

    property var pending: ({})      // source name -> { cb, cmd, nr }
    property var slots: ({})        // command -> { free: [numbers], used: how many so far }
    property var resting: []        // [free again at, command, number], oldest first

    onNewData: (sourceName, data) => {
        const p = src.pending[sourceName];
        delete src.pending[sourceName];
        src.disconnectSource(sourceName);
        if (!p) return;
        src.resting.push([Date.now() + 1000, p.cmd, p.nr]);
        if (p.cb) {
            p.cb(data["exit code"], String(data["stdout"] || ""), String(data["stderr"] || ""));
        }
    }

    function run(cmd, cb) {
        while (src.resting.length && src.resting[0][0] <= Date.now()) {
            const r = src.resting.shift();
            src.slots[r[1]].free.push(r[2]);
        }
        // The trailing shell comment makes calls at the same time separate sources, so the
        // same command can run twice and both callbacks fire.
        const s = src.slots[cmd] || (src.slots[cmd] = { free: [], used: 0 });
        const nr = s.free.length ? s.free.shift() : ++s.used;
        const full = 'PATH="$HOME/.local/bin:$PATH" ' + cmd + " #" + nr;
        src.pending[full] = { cb: cb || null, cmd: cmd, nr: nr };
        src.connectSource(full);
    }
}
