// One system image on this machine, with its buttons. Every button calls act(what, helperArgs).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: card
    property var d
    property bool pinning: false
    property bool busy: false
    signal act(string what, var args)

    SystemPalette { id: sp }
    // sizes from the window (Main.qml: s, iconPx); the font itself comes down from the window
    readonly property real s: ApplicationWindow.window ? ApplicationWindow.window.s : 1
    readonly property int iconPx: Math.round(16 * s)
    padding: Math.round(12 * s)
    readonly property bool kept: d.keepUntil > 0
    readonly property string keptText: kept
        ? qsTr("Kept until %1.").arg(new Date(d.keepUntil * 1000).toLocaleDateString(Qt.locale(), Locale.ShortFormat))
        : ""

    readonly property var look: ApplicationWindow.window ? ApplicationWindow.window.look : null
    background: Rectangle {
        radius: ApplicationWindow.window ? ApplicationWindow.window.cardRadius : 8
        // with the desktop's look: the Avola menu's soft tiles; else the style's base colour
        color: card.look ? Qt.rgba(sp.text.r, sp.text.g, sp.text.b, 0.06) : sp.base
        border.width: card.d.booted ? 2 : 1
        border.color: card.d.booted ? sp.highlight
                    : card.look ? Qt.rgba(sp.text.r, sp.text.g, sp.text.b, 0.10) : sp.mid
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(8 * card.s)

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Label {
                    text: card.d.version || card.d.checksum.slice(0, 12)
                    font.pixelSize: card.font.pixelSize * 1.3
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    opacity: 0.7
                    text: [card.d.name, card.d.tag,
                           card.d.role === "running" ? qsTr("running")
                           : card.d.role === "next" ? qsTr("starts next")
                           : card.d.role === "fallback" ? qsTr("fallback") : qsTr("backup"),
                           card.d.timestamp ? new Date(card.d.timestamp * 1000).toLocaleDateString(Qt.locale(), Locale.ShortFormat) : ""]
                          .filter(x => x).join(" · ")
                }
            }
            Flow {
                spacing: Math.round(6 * card.s)
                Layout.alignment: Qt.AlignTop
                Tag { visible: card.d.booted; strong: true; text: qsTr("Running") }
                Tag { visible: card.d.staged; strong: true; text: qsTr("Next start") }
                Tag { visible: card.d.locked; text: qsTr("Locked") }
                Tag { visible: card.d.pinned && !card.d.locked; text: qsTr("Kept") }
                Tag { text: card.d.signed ? qsTr("Signed") : qsTr("Not signed") }
            }
        }

        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: text !== ""
            opacity: 0.85
            text: card.d.locked
                  ? qsTr("Locked: updates are paused and this image stays the one that starts.")
                  : card.kept ? card.keptText
                  : card.d.role === "fallback" ? qsTr("The image before this one – start it if the running one has problems.")
                  : card.d.role === "next" ? qsTr("Downloaded and waiting – it starts with the next boot.")
                  : ""
        }

        Flow {
            Layout.fillWidth: true
            spacing: Math.round(8 * card.s)
            // running
            Btn {
                visible: card.d.booted && card.pinning
                enabled: !card.busy
                text: card.d.locked ? qsTr("Unlock") : qsTr("Lock")
                icon.name: card.d.locked ? "object-unlocked" : "object-locked"
                onClicked: card.d.locked ? card.act(qsTr("Unlock"), ["unlock"])
                                         : card.act(qsTr("Lock"), ["lock", card.d.checksum])
            }
            // fallback / backup
            Btn {
                visible: !card.d.booted && !card.d.staged && card.d.index !== 0
                enabled: !card.busy
                text: qsTr("Boot next")
                icon.name: "system-reboot"
                onClicked: card.act(qsTr("Boot next"), ["default", card.d.checksum])
            }
            Btn {
                visible: card.pinning && !card.d.staged && !card.d.locked
                enabled: !card.busy
                text: card.kept || card.d.pinned ? qsTr("Stop keeping") : qsTr("Keep 1 week")
                icon.name: card.kept || card.d.pinned ? "window-unpin" : "window-pin"
                onClicked: card.kept || card.d.pinned
                    ? card.act(qsTr("Stop keeping"), ["unpin", card.d.checksum])
                    : card.act(qsTr("Keep 1 week"), ["keep", card.d.checksum])
            }
            Btn {
                visible: !card.d.booted && !card.d.locked
                enabled: !card.busy
                text: card.d.staged ? qsTr("Don't install") : qsTr("Remove")
                icon.name: "edit-delete"
                onClicked: confirm.open()
            }
        }
    }

    Dialog {
        id: confirm
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        width: Math.round(380 * card.s)          // fixed: a growing font made its own width loop
        title: qsTr("Remove %1?").arg(card.d.version)
        standardButtons: Dialog.Cancel | Dialog.Ok
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: qsTr("The image is deleted from this machine. You can't start it afterwards.")
        }
        onAccepted: card.act(qsTr("Remove"), ["remove", card.d.checksum])
    }
}
