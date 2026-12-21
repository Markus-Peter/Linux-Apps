// SLIDE's mark (Markus 2026-12-22, option 2): three discs sliding along, with an arrow – in a ring
// like Pulse's. Drawn here in the desktop's highlight colour, so it follows the theme.
import QtQuick
import QtQuick.Shapes

Item {
    id: logo
    property color colour: sp.highlight
    SystemPalette { id: sp; colorGroup: SystemPalette.Active }
    implicitWidth: 40
    implicitHeight: 40
    Shape {
        width: 54; height: 54
        anchors.centerIn: parent
        scale: Math.min(logo.width, logo.height) / 54
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: logo.colour; strokeWidth: 1.8
            fillColor: Qt.rgba(logo.colour.r, logo.colour.g, logo.colour.b, 0.14)
            PathAngleArc { centerX: 27; centerY: 27; radiusX: 24; radiusY: 24; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: logo.colour; strokeWidth: 2.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 22; centerY: 21; radiusX: 9; radiusY: 3.6; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: Qt.rgba(logo.colour.r, logo.colour.g, logo.colour.b, 0.6); strokeWidth: 2.6; fillColor: "transparent"
            PathAngleArc { centerX: 27; centerY: 27; radiusX: 9; radiusY: 3.6; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: Qt.rgba(logo.colour.r, logo.colour.g, logo.colour.b, 0.35); strokeWidth: 2.6; fillColor: "transparent"
            PathAngleArc { centerX: 32; centerY: 33; radiusX: 9; radiusY: 3.6; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: logo.colour; strokeWidth: 2.6; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M13 41H37M33 38L37 41L33 44" }
        }
    }
}
