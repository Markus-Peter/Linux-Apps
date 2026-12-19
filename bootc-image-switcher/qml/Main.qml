// Bootc Image Switcher – main window. Colours only from the desktop palette (SystemPalette).
// Reading: `backend` (no password). Every change: `pkexec helper <verb>` (password every time).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 560
    height: 760
    minimumWidth: 420
    minimumHeight: 480
    visible: true
    title: qsTr("System images")

    SystemPalette { id: sp; colorGroup: SystemPalette.Active }

    // --- data ---------------------------------------------------------------------------
    property var st: null              // backend status
    property var tags: null            // backend tags for the chosen system
    property string busy: ""           // what is running now ("" = nothing)
    property string log: ""
    property string msg: ""
    property string pickImage: ""
    property string pickChannel: ""
    property int pickVersion: 0        // 0 = latest on the channel, else versions[i-1]
    readonly property var running: st ? st.deployments.find(d => d.booted) : null
    readonly property var next: st ? st.deployments.find(d => d.staged) : null
    readonly property var upd: st && st.update ? st.update : null

    property var jobs: ({})            // id -> callback(code, text)

    function call(argv, done) {
        const id = runner.run(argv)
        jobs[id] = done
    }
    Connections {
        target: runner
        function onOutput(id, text) { if (jobs[id] && jobs[id].live) win.log += text }
        function onFinished(id, code, text) {
            const f = jobs[id]; delete jobs[id]
            if (f) f(code, text)
        }
    }

    function parse(text) { try { return JSON.parse(text) } catch (e) { return { error: text } } }

    function refresh() {
        call([runner.libexec + "/backend", "status"], function (code, text) {
            const s = parse(text)
            if (s.error) { msg = qsTr("Could not read the system images: ") + s.error; return }
            st = s
            if (!pickImage) {
                const own = running && s.images.some(i => i.id === running.image)
                pickImage = own ? running.image : (s.images.length ? s.images[0].id : "")
                pickChannel = running && running.tag && s.channels.indexOf(running.tag) >= 0
                              ? running.tag : (s.channels.length ? s.channels[s.channels.length - 1] : "")
                loadTags()
            }
        })
    }
    function loadTags() {
        tags = null
        if (!pickImage) return
        call([runner.libexec + "/backend", "tags", pickImage], function (code, text) {
            const t = parse(text)
            tags = t.error ? { error: t.error, channels: [], versions: [] } : t
            pickVersion = 0
        })
    }
    function check() {
        busy = qsTr("Checking for updates …")
        call([runner.libexec + "/backend", "check", "0"], function (code, text) {
            busy = ""
            const r = parse(text)
            msg = r.error ? qsTr("Check failed: ") + r.error
                : r.ready ? (r.remoteVersion ? qsTr("%1 is available.").arg(r.remoteVersion)
                                             : qsTr("A newer image is available."))
                : qsTr("You are up to date.")
            refresh()
        })
    }
    // Look by itself when the window opens and every 30 minutes while it is open (Markus
    // 2026-12-19: a finished build didn't show up – the last check was hours old). Quiet: the
    // banner shows a newer image; nothing is said when there is none.
    function quietCheck(maxAge) {
        if (busy) return
        call([runner.libexec + "/backend", "check", String(maxAge)], function (code, text) { refresh() })
    }
    Timer { interval: 30 * 60 * 1000; running: true; repeat: true; onTriggered: win.quietCheck(0) }
    // A change: shows the exact command, asks for the password (pkexec), shows the output.
    function change(what, args, after) {
        if (busy) return
        busy = what
        const argv = ["pkexec", runner.libexec + "/helper"].concat(args)
        log += "\n$ " + argv.slice(1).join(" ") + "\n"
        const done = function (code, text) {
            busy = ""
            msg = code === 0 ? what + " – " + qsTr("done.")
                : code === 126 || code === 127 ? qsTr("Cancelled – no password given.")
                : what + " – " + qsTr("failed. See the output below.")
            if (code !== 0) showLog = true
            refresh()
            if (code === 0 && after) after()
        }
        done.live = true
        call(argv, done)
    }
    property bool showLog: false

    Component.onCompleted: { refresh(); quietCheck(300) }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: if (!win.busy) win.refresh() }

    // --- view ---------------------------------------------------------------------------
    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth

        ColumnLayout {
            width: scroll.availableWidth
            spacing: 12

            Item { Layout.preferredHeight: 4 }

            // Header
            ColumnLayout {
                Layout.leftMargin: 16; Layout.rightMargin: 16
                spacing: 2
                Label {
                    text: qsTr("System images")
                    font.pixelSize: Qt.application.font.pixelSize * 1.5
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: !win.st ? qsTr("Reading …")
                        : win.running ? qsTr("Running %1").arg(win.running.version || "?")
                                        + (win.running.tag ? " · " + win.running.tag : "")
                                        + (win.running.locked ? " · " + qsTr("locked") : "")
                        : qsTr("No running image found")
                }
                Label {
                    text: qsTr("Every change asks for your password.")
                    opacity: 0.65
                    font.pixelSize: Qt.application.font.pixelSize * 0.9
                }
            }

            // Banner: a newer image is waiting / available
            Frame {
                Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16
                visible: !!win.st && (!!win.next || (!!win.upd && win.upd.ready))
                background: Rectangle {
                    radius: 8
                    color: Qt.rgba(sp.highlight.r, sp.highlight.g, sp.highlight.b, 0.15)
                    border.color: sp.highlight
                }
                ColumnLayout {
                    anchors.fill: parent
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        font.weight: Font.DemiBold
                        text: win.next ? qsTr("%1 is installed and starts next time.").arg(win.next.version)
                            : win.running && win.running.locked
                              ? qsTr("A newer image is ready. This one is locked – unlock and try the new one?")
                              : (win.upd && win.upd.remoteVersion ? qsTr("%1 is ready to download.").arg(win.upd.remoteVersion)
                                 : qsTr("A newer image is ready."))
                    }
                    RowLayout {
                        Button {
                            visible: !win.next
                            enabled: !win.busy
                            text: win.running && win.running.locked ? qsTr("Unlock and install for next start")
                                                                     : qsTr("Install for next start")
                            icon.name: "system-software-update"
                            onClicked: win.running && win.running.locked
                                ? win.change(qsTr("Unlock"), ["unlock"],
                                             () => win.change(qsTr("Update"), ["upgrade"]))
                                : win.change(qsTr("Update"), ["upgrade"])
                        }
                        Button {
                            visible: !!win.next
                            enabled: !win.busy
                            text: qsTr("Don't install it")
                            icon.name: "edit-delete"
                            onClicked: win.change(qsTr("Drop the waiting image"), ["remove", win.next.checksum])
                        }
                    }
                }
            }

            // Image cards
            Repeater {
                model: win.st ? win.st.deployments : []
                delegate: ImageCard {
                    Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16
                    d: modelData
                    pinning: win.st.pinning
                    busy: win.busy !== ""
                    onAct: (what, args) => win.change(what, args)
                }
            }

            // Check / update
            RowLayout {
                Layout.leftMargin: 16; Layout.rightMargin: 16
                Button {
                    text: qsTr("Check for updates")
                    icon.name: "view-refresh"
                    enabled: !win.busy
                    onClicked: win.check()
                }
                Button {
                    text: qsTr("Update now")
                    icon.name: "system-software-update"
                    enabled: !win.busy && !(win.running && win.running.locked)
                    onClicked: win.change(qsTr("Update"), ["upgrade"])
                }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    opacity: 0.65
                    text: win.upd && win.upd.checked
                          ? qsTr("checked %1").arg(new Date(win.upd.checked * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat))
                          : ""
                }
            }

            // Switch image
            Frame {
                Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16
                background: Rectangle { radius: 8; color: sp.base; border.color: sp.mid }
                GridLayout {
                    anchors.fill: parent
                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 8

                    Label {
                        Layout.columnSpan: 2
                        text: qsTr("Switch image")
                        font.weight: Font.DemiBold
                    }
                    Label {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        text: win.st ? qsTr("Your images on %1").arg(win.st.registry || "?") : ""
                    }

                    Label { text: qsTr("System") }
                    ComboBox {
                        id: sysBox
                        Layout.fillWidth: true
                        model: win.st ? win.st.images : []
                        textRole: "name"
                        valueRole: "id"
                        currentIndex: win.st ? win.st.images.findIndex(i => i.id === win.pickImage) : -1
                        onActivated: { win.pickImage = currentValue; win.loadTags() }
                    }

                    Label { text: qsTr("Channel") }
                    RowLayout {
                        spacing: 4
                        Repeater {
                            model: win.st ? win.st.channels : []
                            delegate: Button {
                                text: modelData
                                flat: modelData !== win.pickChannel
                                highlighted: modelData === win.pickChannel
                                enabled: !win.tags || win.tags.error || win.tags.channels.indexOf(modelData) >= 0
                                onClicked: { win.pickChannel = modelData; win.pickVersion = 0 }
                            }
                        }
                    }

                    Label { text: qsTr("Version") }
                    ComboBox {
                        Layout.fillWidth: true
                        model: [qsTr("latest on %1").arg(win.pickChannel || "…")]
                               .concat(win.tags ? win.tags.versions : [])
                        currentIndex: win.pickVersion
                        onActivated: win.pickVersion = currentIndex
                    }

                    Label {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        visible: !!win.tags && !!win.tags.error
                        text: win.tags && win.tags.error ? qsTr("Could not read the versions: ") + win.tags.error : ""
                    }
                    Item { Layout.preferredWidth: 1 }
                    Button {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("Switch at next start")
                        icon.name: "go-next"
                        enabled: !win.busy && !!win.pickImage && !!win.pickChannel
                                 && !(win.running && win.running.locked)
                        onClicked: win.change(qsTr("Switch"), ["switch", win.pickImage,
                            win.pickVersion === 0 ? win.pickChannel : win.tags.versions[win.pickVersion - 1]])
                    }
                    Label {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        font.pixelSize: Qt.application.font.pixelSize * 0.9
                        text: qsTr("Only images with the same base are listed. The signature is checked before switching.")
                    }
                }
            }

            // Status line + command output
            RowLayout {
                Layout.leftMargin: 16; Layout.rightMargin: 16
                BusyIndicator { running: win.busy !== ""; visible: running; Layout.preferredHeight: 24; Layout.preferredWidth: 24 }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: win.busy || win.msg
                }
                Button {
                    flat: true
                    text: win.showLog ? qsTr("Hide output") : qsTr("Show output")
                    visible: win.log !== ""
                    onClicked: win.showLog = !win.showLog
                }
            }
            TextArea {
                Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16
                Layout.preferredHeight: 180
                visible: win.showLog
                readOnly: true
                wrapMode: Text.WrapAnywhere
                font.family: "monospace"
                text: win.log.trim()
                onTextChanged: cursorPosition = length
            }
            Item { Layout.preferredHeight: 8 }
        }
    }
}
