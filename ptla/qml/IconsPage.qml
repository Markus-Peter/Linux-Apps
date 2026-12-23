// App icons in the theme's colours (Markus 2026-12-20): Original | Theme colours; All apps |
// Choose…; every icon starts Shaded, a drop-down under each icon picks its style. Only the user's
// own copy is tinted (the C++ IconTinter writes a small icon theme and switches KDE's icon setting).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: ip
    property var win
    property var st: ({ mode: "original", scope: "all", apps: {} })
    property var list: []
    property string filter: ""
    property string msg: ""
    property bool busy: false
    readonly property var styleNames: [["shaded", qsTr("Shaded")], ["flat", qsTr("Flat")], ["inverted", qsTr("Inverted")],
                                       ["two-accents", qsTr("Two accents")], ["hue-shift", qsTr("Hue shift")], ["soft-mono", qsTr("Soft mono")]]
    spacing: win.gap
    SystemPalette { id: sp }

    function load() {
        if (typeof tinter === "undefined") return;
        st = tinter.state();
        if (!st.apps) st.apps = {};
        list = tinter.apps();
    }
    function choice(id) { return (st.apps || {})[id] || {}; }
    function setChoice(id, key, value) {
        const s = Object.assign({}, st);
        s.apps = Object.assign({}, s.apps || {});
        s.apps[id] = Object.assign({}, s.apps[id] || {});
        s.apps[id][key] = value;
        st = s;
    }
    function setKey(key, value) { const s = Object.assign({}, st); s[key] = value; st = s; }

    Label { text: qsTr("App icons"); font.pixelSize: Math.round(24 * win.s); font.weight: Font.DemiBold }
    Label {
        Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.8
        text: qsTr("Give your app icons the theme's colours. Only your own copy on this computer is tinted – the apps and their logos stay as they are, and \"Original\" brings KDE's icons back. The tint follows when you change the theme.")
    }
    RowLayout {
        spacing: win.gap
        Label { text: qsTr("Icons"); Layout.preferredWidth: Math.round(110 * win.s) }
        Btn { text: qsTr("Original"); accent: ip.st.mode !== "theme"; onClicked: ip.setKey("mode", "original") }
        Btn { text: qsTr("Theme colours"); accent: ip.st.mode === "theme"; onClicked: ip.setKey("mode", "theme") }
    }
    // tray icons that apps name (not send as a picture) – coloured ones only (Markus 2026-12-21)
    RowLayout {
        spacing: win.gap
        enabled: ip.st.mode === "theme"
        opacity: enabled ? 1 : 0.5
        Label { text: qsTr("Tray icons"); Layout.preferredWidth: Math.round(110 * win.s) }
        Btn { text: qsTr("Tinted too"); accent: ip.st.tray !== false; onClicked: ip.setKey("tray", true) }
        Btn { text: qsTr("Leave them"); accent: ip.st.tray === false; onClicked: ip.setKey("tray", false) }
        Label {
            Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.7
            text: qsTr("Coloured tray icons the apps ask for by name. Icons an app sends as a finished picture (Electron apps) stay as they are.")
        }
    }
    RowLayout {
        spacing: win.gap
        enabled: ip.st.mode === "theme"
        opacity: enabled ? 1 : 0.5
        Label { text: qsTr("Which apps"); Layout.preferredWidth: Math.round(110 * win.s) }
        Btn { text: qsTr("All apps"); accent: ip.st.scope !== "chosen"; onClicked: ip.setKey("scope", "all") }
        Btn { text: qsTr("Choose …"); accent: ip.st.scope === "chosen"; onClicked: ip.setKey("scope", "chosen") }
        Item { Layout.fillWidth: true }
        TextField {
            Layout.preferredWidth: Math.round(220 * win.s)
            placeholderText: qsTr("Find an app")
            onTextChanged: ip.filter = text.toLowerCase()
        }
    }
    ScrollView {
        id: sv
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        ScrollBar.vertical.policy: ScrollBar.vertical.size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        enabled: ip.st.mode === "theme"
        opacity: enabled ? 1 : 0.5
        GridLayout {
            width: sv.availableWidth
            columns: Math.max(1, Math.floor(sv.availableWidth / Math.round(190 * win.s)))
            columnSpacing: win.gap; rowSpacing: win.gap
            Repeater {
                model: ip.list.filter(a => !ip.filter || a.name.toLowerCase().indexOf(ip.filter) >= 0)
                Rectangle {
                    id: cell
                    required property var modelData
                    readonly property var c: ip.choice(modelData.id)
                    readonly property bool on: c.on === undefined ? true : c.on
                    readonly property string style: c.style || "shaded"
                    Layout.fillWidth: true
                    implicitHeight: cc.implicitHeight + Math.round(16 * win.s)
                    radius: win.cardRadius
                    color: win.tint(sp.text, 0.04)
                    border.width: 1
                    border.color: win.tint(sp.text, 0.10)
                    opacity: ip.st.scope === "chosen" && !on ? 0.55 : 1
                    ColumnLayout {
                        id: cc
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: Math.round(8 * win.s)
                        spacing: Math.round(4 * win.s)
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: Math.round(10 * win.s)
                            Image {
                                source: typeof tinter !== "undefined" ? tinter.original(cell.modelData.icon) : ""
                                Layout.preferredWidth: Math.round(40 * win.s); Layout.preferredHeight: Layout.preferredWidth
                                sourceSize: Qt.size(96, 96); smooth: true
                            }
                            Label { text: "→"; opacity: 0.5 }
                            Image {
                                // only drawn when the card is on screen (asynchronous file read)
                                asynchronous: true
                                source: typeof tinter !== "undefined" ? tinter.preview(cell.modelData.icon, cell.style) : ""
                                Layout.preferredWidth: Math.round(48 * win.s); Layout.preferredHeight: Layout.preferredWidth
                                sourceSize: Qt.size(96, 96); smooth: true
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            CheckBox {
                                visible: ip.st.scope === "chosen"
                                checked: cell.on
                                onClicked: ip.setChoice(cell.modelData.id, "on", checked)
                            }
                            Label { Layout.fillWidth: true; text: cell.modelData.name; elide: Text.ElideRight; font.weight: Font.Medium }
                        }
                        ComboBox {
                            Layout.fillWidth: true
                            model: ip.styleNames.map(s => s[1])
                            currentIndex: Math.max(0, ip.styleNames.findIndex(s => s[0] === cell.style))
                            onActivated: (i) => ip.setChoice(cell.modelData.id, "style", ip.styleNames[i][0])
                        }
                        Label { text: cell.modelData.group; opacity: 0.5; font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.8 * win.s) }
                    }
                }
            }
        }
    }
    RowLayout {
        Btn {
            accent: true
            enabled: !ip.busy
            text: ip.busy ? qsTr("Working …") : qsTr("Apply")
            onClicked: {
                ip.busy = true;
                // let the button repaint before the (short) drawing work
                Qt.callLater(() => { ip.msg = tinter.apply(ip.st); ip.busy = false; ip.load(); });
            }
        }
        Label { text: ip.msg; opacity: 0.8; Layout.fillWidth: true; wrapMode: Text.WordWrap }
    }
}
