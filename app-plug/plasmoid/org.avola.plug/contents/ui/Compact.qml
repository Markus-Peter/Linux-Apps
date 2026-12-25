// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// In a panel. Vertical side panel: the dock strip – the guitar (opens everything), the pause button, a thin
// line, then one icon per category (opens that category). Top bar: only the guitar, with a gold dot when an
// app waits for an answer.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Item {
    id: c
    property var app
    readonly property real gu: Kirigami.Units.gridUnit
    readonly property color ink: Kirigami.Theme.textColor
    readonly property color acc: Kirigami.Theme.highlightColor
    // the side of a tile: the panel's thickness, at most 3.4 grid units
    readonly property real tile: app.vertical ? Math.min(width * 0.82, gu * 3.4) : height * 0.86

    Layout.minimumWidth: app.vertical ? gu * 2 : tile + Kirigami.Units.smallSpacing * 2
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: app.vertical ? strip.implicitHeight + Kirigami.Units.largeSpacing * 2 : gu
    Layout.preferredHeight: Layout.minimumHeight
    Layout.fillHeight: !app.vertical

    function tint(col, a) { return Qt.rgba(col.r, col.g, col.b, a); }

    // --- top bar: the guitar alone ----------------------------------------------------------------
    Item {
        visible: !c.app.vertical
        anchors.fill: parent
        Rectangle {
            anchors.centerIn: parent
            width: c.tile; height: c.tile
            radius: width / 2 * c.app.round
            color: c.acc
            opacity: barHover.hovered || c.app.expanded ? Math.min(1, c.app.pillOpacity + 0.23) : c.app.pillOpacity
        }
        PlugMark {
            anchors.centerIn: parent
            width: c.tile; height: width
            small: true
            mode: c.app.paused ? "unplugged" : "plugged"
            accent: c.app.paused || c.app.off ? c.tint(c.ink, 0.6) : c.acc
            ink: c.ink; ground: Kirigami.Theme.backgroundColor
        }
        Rectangle {                                  // an app waits for an answer
            visible: c.app.waiting.length > 0
            width: c.tile * 0.26; height: width; radius: width / 2
            x: parent.width / 2 + c.tile * 0.2; y: parent.height / 2 - c.tile * 0.46
            color: c.acc
        }
        HoverHandler { id: barHover }
        TapHandler { onTapped: { c.app.focusCat = ""; c.app.expanded = !c.app.expanded; } }
    }

    // --- side panel: the dock strip ---------------------------------------------------------------
    ColumnLayout {
        id: strip
        visible: c.app.vertical
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing * 1.5

        // the guitar: everything
        Tile {
            lit: c.app.expanded && c.app.focusCat === ""
            mark: c.app.paused || c.app.off ? c.tint(c.ink, 0.6) : c.acc
            onClicked: c.app.openCategory("")
            label: i18n("PLUG – every category")
            PlugMark {
                anchors.fill: parent
                ring: false                          // the tile is the ring
                mode: c.app.paused ? "unplugged" : "plugged"
                accent: c.app.paused || c.app.off ? c.tint(c.ink, 0.6) : c.acc
                ink: c.ink; ground: Kirigami.Theme.backgroundColor
            }
        }
        // unplug everything (lit while unplugged: a click plugs everything back in)
        Tile {
            visible: !c.app.off
            lit: c.app.paused
            armed: c.app.armed === "all"
            border: true
            onClicked: c.app.setAll(!c.app.paused)
            label: c.app.armed === "all" ? i18n("Click again to plug everything back in") : c.app.paused ? i18n("Plug everything back in") : i18n("Unplug everything")
            Shape {
                anchors.centerIn: parent
                width: 24; height: 24
                scale: c.tile * 0.42 / 24
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: c.app.paused ? c.ink : c.acc
                    strokeColor: "transparent"
                    PathSvg { path: c.app.paused ? "M7 4.5L19.5 12L7 19.5Z"
                                                 : "M6 4.5h4v15h-4ZM14 4.5h4v15h-4Z" }
                }
            }
        }
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: c.tile * 0.7
            Layout.preferredHeight: 1
            color: c.tint(c.ink, 0.18)
        }
        Repeater {
            model: c.app.cats
            ColumnLayout {
                required property var modelData
                readonly property var cat: modelData
                readonly property int on: c.app.onlineCount(cat)
                readonly property int total: cat.apps ? cat.apps.length : (cat.items ? cat.items.length : 0)
                readonly property int asks: c.app.waiting.filter(w => w.category === cat.id).length
                spacing: 3
                Tile {
                    lit: c.app.expanded && c.app.focusCat === cat.id
                    onClicked: c.app.openCategory(cat.id)
                    label: cat.devices ? cat.name : i18n("%1 – %2 of %3 plugged in", cat.name, on, total)
                    CategoryGlyph {
                        anchors.centerIn: parent
                        width: c.tile * 0.5; height: width
                        glyph: cat.glyph
                        color: !cat.devices && on === 0 ? c.tint(c.ink, 0.45) : c.ink
                    }
                    Rectangle {                                   // apps of this category wait for an answer
                        visible: asks > 0
                        width: c.tile * 0.32; height: width; radius: width / 2
                        anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: -width * 0.2
                        color: c.acc
                        PlasmaComponents.Label {
                            anchors.centerIn: parent
                            text: asks
                            font.pixelSize: parent.height * 0.7
                            font.weight: Font.Bold
                            color: Kirigami.Theme.backgroundColor
                        }
                    }
                }
                // one dot per app: filled = online, a ring = paused (devices: none)
                Row {
                    visible: !cat.devices
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 2
                    Repeater {
                        model: cat.apps ? cat.apps.slice(0, 6) : []
                        Rectangle {
                            required property var modelData
                            readonly property bool lit: modelData.on && !c.app.paused
                            width: Math.max(4, c.tile * 0.09); height: width; radius: width / 2
                            color: lit ? c.acc : "transparent"
                            border.width: 1
                            border.color: lit ? c.acc : c.tint(c.ink, 0.5)
                        }
                    }
                }
            }
        }
    }

    // one square of the strip, with the desktop's roundness
    component Tile: Item {
        id: t
        property bool lit: false
        property bool border: false
        property color mark: "transparent"           // the guitar: a ring in this colour, a hint of it inside
        property bool armed: false                   // waits for its second click: red, as Avola's power buttons
        property string label
        signal clicked()
        default property alias content: inner.data
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: c.tile
        Layout.preferredHeight: c.tile
        Rectangle {
            anchors.fill: parent
            radius: Math.min(width, height) / 2 * c.app.round
            color: t.armed ? c.tint(Kirigami.Theme.negativeTextColor, 0.55) : t.lit ? c.tint(c.acc, 0.32) : t.mark.a > 0 ? c.tint(t.mark, (hover.hovered ? 0.3 : 0.2) * t.mark.a) : c.tint(c.ink, hover.hovered ? 0.12 : 0.06)
            border.width: 1
            border.color: t.armed ? Kirigami.Theme.negativeTextColor : t.lit || t.border ? c.acc : t.mark.a > 0 ? t.mark : c.tint(c.ink, 0.14)
        }
        Item { id: inner; anchors.fill: parent }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: t.clicked() }
        PlasmaComponents.ToolTip { text: t.label; visible: hover.hovered }
    }
}
