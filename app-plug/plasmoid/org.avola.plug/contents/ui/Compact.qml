// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// In a panel. Vertical side panel: the dock strip – the guitar (opens everything), a thin
// line, then one icon per category (opens that category). Top bar: only the guitar, with a gold dot when an
// app waits for an answer.
import QtQuick
import QtQuick.Layouts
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

    // solid, not see-through: the lines of an icon cross each other
    readonly property color grey: { const g = Kirigami.Theme.backgroundColor, m = (x, y) => x * 0.48 + y * 0.52; return Qt.rgba(m(ink.r, g.r), m(ink.g, g.g), m(ink.b, g.b), 1); }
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
                    label: cat.devices ? cat.name : c.app.off ? i18n("%1 – PLUG is off", cat.name) : total === 0 ? cat.name : i18n("%1 – %2 of %3 plugged in", cat.name, on, total)
                    CategoryGlyph {
                        anchors.centerIn: parent
                        width: c.tile * 0.5; height: width
                        glyph: cat.glyph
                        // grey: PLUG is off, or everything here is unplugged
                        color: c.app.off || (total > 0 && on === 0 && !cat.devices) ? c.grey : c.ink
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
                // one dot per app: filled = online, a ring = paused (devices, and while PLUG is off: none)
                Row {
                    visible: !cat.devices && !c.app.off
                    Layout.preferredHeight: Math.max(4, c.tile * 0.09)      // no app yet: the same distance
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
        property color mark: "transparent"           // the guitar: a ring in this colour, a hint of it inside
        property string label
        signal clicked()
        default property alias content: inner.data
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: c.tile
        Layout.preferredHeight: c.tile
        Rectangle {
            anchors.fill: parent
            radius: Math.min(width, height) / 2 * c.app.round
            color: t.lit ? c.tint(c.acc, 0.32) : t.mark.a > 0 ? c.tint(t.mark, (hover.hovered ? 0.3 : 0.2) * t.mark.a) : c.tint(c.ink, hover.hovered ? 0.12 : 0.06)
            border.width: 1
            border.color: t.lit ? c.acc : t.mark.a > 0 ? t.mark : c.tint(c.ink, 0.14)
        }
        Item { id: inner; anchors.fill: parent }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: t.clicked() }
        PlasmaComponents.ToolTip { text: t.label; visible: hover.hovered }
    }
}
