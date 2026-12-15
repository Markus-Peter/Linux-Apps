// A small rounded label on an image card. strong = filled with the desktop's highlight colour.
import QtQuick
import QtQuick.Controls

Label {
    id: tag
    property bool strong: false
    SystemPalette { id: sp }
    leftPadding: 8; rightPadding: 8; topPadding: 2; bottomPadding: 2
    font.pixelSize: Qt.application.font.pixelSize * 0.85
    font.weight: Font.Medium
    color: strong ? sp.highlightedText : sp.text
    background: Rectangle {
        radius: height / 2
        color: tag.strong ? sp.highlight : "transparent"
        border.width: tag.strong ? 0 : 1
        border.color: Qt.rgba(sp.text.r, sp.text.g, sp.text.b, 0.35)
    }
}
