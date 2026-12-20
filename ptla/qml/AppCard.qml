// One app on a group page: icon, name, badge, one line, where it comes from, and the tick.
// Greyed when it can't be ticked here – with the reason (needs Avola dx → "Open Image Switcher";
// not in this PTLA version yet). The hover card says what it does, plus, minus and how it is installed.
// Colours only from the desktop palette.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: card
    property var app: ({})
    property bool picked: false
    property bool pulledIn: false          // ticked because a picked app needs it (Homebrew)
    signal toggled()
    signal openSwitcher()

    readonly property var win: ApplicationWindow.window
    readonly property real s: win ? win.s : 1
    readonly property bool greyed: !app.installed && !app.can
    SystemPalette { id: sp }
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    implicitHeight: col.implicitHeight + Math.round(20 * s)
    radius: win ? win.cardRadius : 8
    color: picked ? tint(sp.highlight, 0.14) : tint(sp.text, hov.hovered ? 0.07 : 0.04)
    border.width: 1
    border.color: picked ? sp.highlight : app.highly ? tint(sp.highlight, 0.55) : tint(sp.text, 0.12)

    HoverHandler { id: hov }
    TapHandler {
        enabled: !card.greyed && !card.app.installed
        onTapped: card.toggled()
    }
    ToolTip {
        visible: hov.hovered && !!card.app.hover && !!card.app.hover.what
        delay: 600
        timeout: 20000
        width: Math.round(340 * card.s)
        contentItem: Column {
            spacing: Math.round(4 * card.s)
            Label { width: parent.width; wrapMode: Text.WordWrap; text: card.app.hover.what || ""; font.weight: Font.DemiBold }
            Label { width: parent.width; wrapMode: Text.WordWrap; text: "+ " + (card.app.hover.pro || ""); visible: !!card.app.hover.pro }
            Label { width: parent.width; wrapMode: Text.WordWrap; text: "– " + (card.app.hover.con || ""); visible: !!card.app.hover.con }
            Label { width: parent.width; wrapMode: Text.WordWrap; text: card.app.hover.how || ""; opacity: 0.75
                    font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.92 * card.s) }
        }
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.round(10 * card.s)
        spacing: Math.round(4 * card.s)
        opacity: card.greyed ? 0.5 : 1

        RowLayout {
            spacing: Math.round(10 * card.s)
            Item {
                Layout.preferredWidth: Math.round(40 * card.s)
                Layout.preferredHeight: Layout.preferredWidth
                Image {
                    anchors.fill: parent
                    visible: !!card.app.icon
                    source: card.app.icon ? "file://" + card.app.icon : ""
                    sourceSize.width: 128
                    sourceSize.height: 128
                    smooth: true
                    fillMode: Image.PreserveAspectFit
                }
                // no icon yet (it comes with the app): the first letter on a soft tile
                Rectangle {
                    anchors.fill: parent
                    visible: !card.app.icon
                    radius: width * 0.22
                    color: card.tint(sp.highlight, 0.22)
                    Label {
                        anchors.centerIn: parent
                        text: (card.app.name || "?").charAt(0)
                        font.pixelSize: parent.height * 0.5
                        font.weight: Font.DemiBold
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    text: card.app.name || ""
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Tag {
                    visible: !!card.app.badge
                    text: card.app.badge || ""
                    strong: !!card.app.highly
                    font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.8 * card.s)
                }
            }
            CheckBox {
                visible: !card.app.installed
                enabled: !card.greyed
                checked: card.picked
                onClicked: card.toggled()
            }
            Label {
                visible: !!card.app.installed
                text: card.app.partOfImage ? qsTr("Part of Avola ✓") : qsTr("Installed ✓")
                color: sp.highlight
                font.weight: Font.Medium
            }
        }
        Label {
            Layout.fillWidth: true
            text: card.app.summary || ""
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        Label {
            Layout.fillWidth: true
            text: card.app.source || ""
            opacity: 0.6
            font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.85 * card.s)
            elide: Text.ElideRight
        }
        Label {
            Layout.fillWidth: true
            visible: (card.app.requiresNames || []).length > 0 && !card.app.installed
            text: qsTr("Needs %1 · added with it").arg((card.app.requiresNames || []).join(", "))
                  + (card.pulledIn ? "" : "")
            color: sp.highlight
            font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.85 * card.s)
            wrapMode: Text.WordWrap
        }
    }
    // why it can't be ticked – full strength, below the greyed content
    ColumnLayout {
        visible: card.greyed
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Math.round(10 * card.s)
        spacing: Math.round(4 * card.s)
        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.85 * card.s)
            text: card.app.whyKind === "needs"
                  ? qsTr("Needs Avola dx – switch first. %1").arg(card.app.why || "")
                  : card.app.whyKind === "soon" ? (card.app.why || "")
                  : qsTr("Comes with the next PTLA-portal version – %1.").arg(card.app.why || "")
            background: Rectangle { color: sp.window; opacity: 0.85; radius: 4 }
        }
        Btn {
            visible: card.app.whyKind === "needs" && !!card.win && card.win.st && card.win.st.switcher
            text: qsTr("Open Image Switcher")
            onClicked: card.openSwitcher()
        }
    }
    // greyed cards need room for the reason
    states: State {
        when: card.greyed
        PropertyChanges { card.implicitHeight: col.implicitHeight + Math.round((card.app.whyKind === "needs" ? 110 : 70) * card.s) }
    }
}
