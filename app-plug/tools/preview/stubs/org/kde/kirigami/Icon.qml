// Stand-in for Kirigami.Icon in previews: a tile with the first letter of the icon name
// (the real app icons appear in the VM).
import QtQuick
import PreviewEnv
Rectangle {
    property string source: ""

    implicitWidth: 22; implicitHeight: 22
    radius: width * 0.22
    color: Qt.rgba(Env.textColor.r, Env.textColor.g, Env.textColor.b, 0.16)
    Text { anchors.centerIn: parent; text: (parent.source.split(/[.\/-]/).pop() || "?")[0].toUpperCase()
           color: Env.textColor; font.pixelSize: parent.height * 0.5; font.bold: true }
}
