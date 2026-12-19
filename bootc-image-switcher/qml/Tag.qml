// A small rounded label on an image card. strong = filled with the desktop's highlight colour.
import QtQuick
import QtQuick.Controls

Label {
    id: tag
    property bool strong: false
    SystemPalette { id: sp }
    readonly property real s: ApplicationWindow.window ? ApplicationWindow.window.s : 1
    leftPadding: Math.round(9 * s); rightPadding: leftPadding
    topPadding: Math.round(3 * s); bottomPadding: topPadding
    font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.9 * s)
    font.weight: Font.Medium
    color: strong ? sp.highlightedText : sp.text
    background: Rectangle {
        // pill ends; with the desktop's look the menu's roundness, like its buttons
        radius: height / 2 * (ApplicationWindow.window && ApplicationWindow.window.look
                              ? ApplicationWindow.window.round : 1)
        color: tag.strong ? sp.highlight : "transparent"
        border.width: tag.strong ? 0 : 1
        border.color: Qt.rgba(sp.text.r, sp.text.g, sp.text.b, 0.35)
    }
}
