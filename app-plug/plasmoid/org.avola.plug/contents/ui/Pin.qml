// The pin (Markus 2026-12-22): keeps this applet's panel open until it is clicked again, or the
// applet itself – KDE's own switch for it (PlasmoidItem.hideOnWindowDeactivate, the same as the pin
// in KDE's system tray and clipboard). Off: an outline in the text colour; on: lit in the theme's
// partner colour (avola-partner json → the theme's own partner, else the opposite one).
//   Pin { app: root }   – root has `pinned` (the widget's config entry "pin") and `exec`
// Copies of this file live in org.avola.center, org.avola.settings, org.avola.meters (Avola-OS-KDE-Shell)
// and org.avola.plug (Linux-Apps, app-plug/) – keep all four the same: sh tests/pin-copies-test.sh <Linux-Apps>.
import QtQuick
import QtQuick.Shapes
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

PlasmaComponents.ToolButton {
    id: pin
    property var app
    readonly property bool on: !!app && !!app.pinned
    property color partner: {
        const a = Kirigami.Theme.highlightColor;
        return Qt.hsla(((a.hslHue < 0 ? 0.55 : a.hslHue) + 0.5) % 1, 0.75, 0.6, 1);
    }
    function refresh() {
        if (!app || !app.exec) return;
        app.exec.run("avola-partner json", (code, out) => {
            try {
                const ps = JSON.parse(out).partners || [];
                const p = ps.find(x => x.key === "theme") || ps.find(x => x.key === "opposite");
                if (p) pin.partner = p.colour;
            } catch (e) {}
        });
    }
    Component.onCompleted: refresh()
    Connections {
        target: Kirigami.Theme
        function onHighlightColorChanged() { Qt.callLater(pin.refresh); }
    }

    implicitWidth: Kirigami.Units.iconSizes.small * 1.9
    implicitHeight: implicitWidth
    padding: 0
    onClicked: app.pinned = !app.pinned
    PlasmaComponents.ToolTip.text: on ? i18n("Stays open – click to let it close again") : i18n("Keep open")
    PlasmaComponents.ToolTip.visible: hovered
    background: Rectangle {
        radius: width / 2
        color: pin.on ? Qt.rgba(pin.partner.r, pin.partner.g, pin.partner.b, 0.22)
                      : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, pin.hovered ? 0.1 : 0)
        border.width: 1
        border.color: pin.on ? pin.partner
                             : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.3)
    }
    contentItem: Item {
        Shape {
            anchors.centerIn: parent
            width: 24; height: 24
            scale: pin.width * 0.58 / 24
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: pin.on ? pin.partner : Kirigami.Theme.textColor
                strokeWidth: 2
                fillColor: pin.on ? pin.partner : "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M9 3h6l-1 6 4 4H6l4-4Z" }
            }
            ShapePath {
                strokeColor: pin.on ? pin.partner : Kirigami.Theme.textColor
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M12 13v8" }
            }
        }
    }
}
