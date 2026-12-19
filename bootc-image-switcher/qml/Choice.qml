// A drop-down of the window: like Btn – the desktop style's own, or with [look] a pill field in the
// Avola menu's style (soft tint, corners from the roundness, its own arrow).
import QtQuick
import QtQuick.Controls

ComboBox {
    id: c
    readonly property var win: ApplicationWindow.window
    readonly property real s: win ? win.s : 1
    readonly property bool own: !!(win && win.look)
    readonly property real round: own ? win.round : 0

    SystemPalette { id: sp; colorGroup: c.enabled ? SystemPalette.Active : SystemPalette.Disabled }
    function tint(col, a) { return Qt.rgba(col.r, col.g, col.b, a) }

    property Item field: Rectangle {
        implicitHeight: Math.round(32 * c.s)
        implicitWidth: Math.round(160 * c.s)
        radius: height / 2 * c.round
        color: c.tint(sp.text, c.hovered || c.down ? 0.12 : 0.06)
        border.width: 1
        border.color: c.down || c.visualFocus ? sp.highlight : c.tint(sp.text, 0.14)
        opacity: c.enabled ? 1 : 0.5
    }
    property Item arrow: Canvas {
        x: c.width - width - c.rightPadding / 2 + Math.round(2 * c.s)
        y: (c.height - height) / 2
        width: Math.round(10 * c.s); height: Math.round(6 * c.s)
        onPaint: {
            const g = getContext("2d"); g.reset()
            g.strokeStyle = sp.text; g.lineWidth = Math.max(1.5, 1.5 * c.s)
            g.beginPath(); g.moveTo(1, 1); g.lineTo(width / 2, height - 1); g.lineTo(width - 1, 1); g.stroke()
        }
        Connections { target: sp; function onTextChanged() { c.arrow.requestPaint() } }
    }
    Binding { target: c; property: "background"; value: c.field; when: c.own
              restoreMode: Binding.RestoreBindingOrValue }
    Binding { target: c; property: "indicator"; value: c.arrow; when: c.own
              restoreMode: Binding.RestoreBindingOrValue }
    Binding { target: c; property: "leftPadding"; value: Math.round(10 * c.s + 6 * c.s * c.round); when: c.own
              restoreMode: Binding.RestoreBindingOrValue }
    Binding { target: c; property: "rightPadding"; value: Math.round(34 * c.s); when: c.own
              restoreMode: Binding.RestoreBindingOrValue }
}
