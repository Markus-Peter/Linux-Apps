// A small heading inside a part of the menu: UPPER CASE, dimmed, with a line to the right.
// With `fold` set (Markus 2026-12-20: "small buttons to collapse the part below"), a small arrow at
// the end folds the section below away; a click anywhere on the heading does the same. Which
// sections are folded is kept (the widget's config, foldedSections).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

RowLayout {
    id: sub
    property string text
    property string fold: ""               // the section's key – empty: a plain heading
    property var panel: null
    // an on/off switch in the heading itself, usable while the part is folded (Side panels)
    property bool hasSwitch: false
    property bool checked: false
    signal toggled(bool on)
    readonly property bool folded: fold !== "" && !!panel && panel.isFolded(fold)
    Layout.fillWidth: true
    Layout.topMargin: Kirigami.Units.smallSpacing
    spacing: Kirigami.Units.smallSpacing
    PlasmaComponents.Label {
        text: sub.text.toUpperCase()
        font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.92
        font.letterSpacing: 0.6
        opacity: hover.hovered && sub.fold ? 0.9 : 0.6
    }
    Rectangle {
        Layout.fillWidth: true
        height: 1
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)
    }
    PlasmaComponents.Switch {
        visible: sub.hasSwitch
        checked: sub.checked
        onToggled: sub.toggled(checked)
        z: 1
    }
    PlasmaComponents.Label {             // the fold arrow: ▾ open, ◂ folded
        visible: sub.fold !== ""
        text: sub.folded ? "◂" : "▾"
        font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.35
        opacity: hover.hovered ? 0.95 : 0.55
        Layout.rightMargin: 2
    }
    HoverHandler { id: hover; enabled: sub.fold !== ""; cursorShape: Qt.PointingHandCursor }
    TapHandler {
        enabled: sub.fold !== "" && !!sub.panel
        onTapped: sub.panel.toggleFold(sub.fold)
    }
    PlasmaComponents.ToolTip { text: sub.folded ? i18n("Show this part") : i18n("Fold this part away"); visible: hover.hovered && sub.fold !== "" }
}
