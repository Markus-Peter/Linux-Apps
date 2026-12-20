// The progress bar of an update or switch (Markus 2026-12-20: "should move in a neighbouring
// colour, easier to see"). Filled part in the desktop's accent; what moves – the stripes while
// there are no numbers yet, a soft band running over the filled part once there are – in a
// neighbouring colour of the accent (hue 30° away, a bit lighter), so it stands out from the fill.
// Colours only from the desktop palette.
import QtQuick
import QtQuick.Controls

ProgressBar {
    id: pb
    SystemPalette { id: sp }
    readonly property color accent: sp.highlight
    // the neighbour: same saturation, hue −30° (orange → red-orange, blue → violet-blue), lighter
    readonly property color neighbour: Qt.hsla((accent.hslHue + 1 - 30 / 360) % 1,
                                               Math.max(0.55, accent.hslSaturation),
                                               Math.min(0.78, accent.hslLightness + 0.16), 1)
    readonly property real r: height / 2
    implicitHeight: Math.round(10 * (ApplicationWindow.window ? ApplicationWindow.window.s : 1))

    background: Rectangle {
        radius: pb.r
        color: Qt.rgba(sp.windowText.r, sp.windowText.g, sp.windowText.b, 0.10)
    }
    contentItem: Item {
        implicitHeight: pb.implicitHeight
        clip: true
        // the filled part (all of it while waiting for numbers)
        Rectangle {
            id: fill
            width: pb.indeterminate ? parent.width : Math.max(pb.r * 2, parent.width * pb.position)
            height: parent.height
            radius: pb.r
            color: pb.accent
            clip: true
            // waiting for numbers: neighbour-coloured stripes running to the right
            Row {
                visible: pb.indeterminate
                x: -stripe * 2 + shift
                height: parent.height
                spacing: 0
                readonly property real stripe: Math.max(10, parent.height * 1.6)
                property real shift: 0
                NumberAnimation on shift { from: 0; to: 2 * Math.max(10, pb.height * 1.6); duration: 700; loops: Animation.Infinite; running: pb.visible && pb.indeterminate }
                Repeater {
                    model: Math.ceil(pb.width / Math.max(10, pb.height * 1.6) / 2) + 3
                    Item {
                        width: 2 * Math.max(10, pb.height * 1.6)
                        height: pb.height
                        Rectangle {
                            width: parent.width / 2
                            height: pb.height * 2.4
                            anchors.centerIn: parent
                            rotation: 35
                            antialiasing: true
                            color: pb.neighbour
                        }
                    }
                }
            }
            // with numbers: a soft neighbour-coloured band runs over the filled part
            Rectangle {
                visible: !pb.indeterminate
                width: Math.max(pb.height * 4, fill.width * 0.25)
                height: parent.height
                property real pos: 0
                x: -width + pos * (fill.width + width)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(pb.neighbour.r, pb.neighbour.g, pb.neighbour.b, 0) }
                    GradientStop { position: 0.5; color: pb.neighbour }
                    GradientStop { position: 1.0; color: Qt.rgba(pb.neighbour.r, pb.neighbour.g, pb.neighbour.b, 0) }
                }
                NumberAnimation on pos { from: 0; to: 1; duration: 1600; loops: Animation.Infinite; running: pb.visible && !pb.indeterminate }
            }
        }
    }
}
