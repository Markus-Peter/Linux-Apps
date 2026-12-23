// Runs shell commands for the widget: exec.run("avola-caffeine status",
// (code, out, err) => …). ~/.local/bin comes first in PATH, so commands
// installed with dev-install.sh (testing without an image build) win.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

P5Support.DataSource {
    id: src
    engine: "executable"
    connectedSources: []

    property var pending: ({})
    property int counter: 0

    onNewData: (sourceName, data) => {
        const cb = src.pending[sourceName];
        delete src.pending[sourceName];
        src.disconnectSource(sourceName);
        if (cb) {
            cb(data["exit code"], String(data["stdout"] || ""), String(data["stderr"] || ""));
        }
    }

    function run(cmd, cb) {
        // The trailing shell comment makes every call a separate source, so the
        // same command can run twice and both callbacks fire.
        src.counter += 1;
        const full = 'PATH="$HOME/.local/bin:$PATH" ' + cmd + " #" + src.counter;
        src.pending[full] = cb || null;
        src.connectSource(full);
    }
}
