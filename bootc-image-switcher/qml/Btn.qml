// A button of the window. Size follows the window (Main.qml: s). When the build points to the
// desktop's look ([look] in the config, e.g. Avola's menu Roundness), the background is swapped for
// a pill like the Avola menu's buttons: soft tint, lit in the accent colour when chosen, corners
// from the roundness. Without [look] the desktop style's own button stays (KDE's on Plasma).
// Colours only from the desktop palette.
import QtQuick
import QtQuick.Controls

Button {
    id: b
    property bool accent: false        // the chosen / main one: lit like the Avola menu's chosen button
    readonly property var win: ApplicationWindow.window
    readonly property real s: win ? win.s : 1
    readonly property bool own: !!(win && win.look)
    readonly property real round: own ? win.round : 0
    readonly property bool lit: accent || checked || down

    icon.width: Math.round(16 * s)
    icon.height: Math.round(16 * s)

    SystemPalette { id: sp; colorGroup: b.enabled ? SystemPalette.Active : SystemPalette.Disabled }
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    property Item pill: Rectangle {
        implicitHeight: Math.round(26 * b.s)
        implicitWidth: implicitHeight
        radius: Math.min(width, height) / 2 * b.round
        color: b.lit ? b.tint(sp.highlight, b.down ? 0.5 : 0.32)
             : b.flat && !b.hovered ? "transparent"
             : b.tint(sp.text, b.hovered ? 0.12 : 0.06)
        border.width: b.flat && !b.lit && !b.hovered ? 0 : 1
        border.color: b.lit ? sp.highlight : b.tint(sp.text, b.visualFocus ? 0.5 : 0.14)
        opacity: b.enabled ? 1 : 0.5
    }
    // Binding, not a plain value: without a look the style's background comes back.
    Binding { target: b; property: "background"; value: b.pill; when: b.own
              restoreMode: Binding.RestoreBindingOrValue }
    Binding { target: b; property: "horizontalPadding"; value: Math.round(10 * b.s); when: b.own
              restoreMode: Binding.RestoreBindingOrValue }
    Binding { target: b; property: "verticalPadding"; value: Math.round(4 * b.s); when: b.own
              restoreMode: Binding.RestoreBindingOrValue }
}
