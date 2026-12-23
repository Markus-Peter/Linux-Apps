// Stand-in: answers commands from the preview's fake data (Env.run), asynchronously like the real one.
import QtQuick
import PreviewEnv
QtObject {
    property string engine
    property var connectedSources: []
    signal newData(string sourceName, var data)
    function connectSource(name) { Qt.callLater(() => newData(name, { "exit code": 0, "stdout": Env.run(name), "stderr": "" })) }
    function disconnectSource(name) {}
}
