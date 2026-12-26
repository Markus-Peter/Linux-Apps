// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// The pop-up (Markus 2026-12-23): the header (mark, PLUG, tagline, pin), what goes out right now, Pause
// everything, an app waiting for an answer, then the categories – all of them, or the one opened from the dock –
// with one row per app (its own icon, never recoloured; today's traffic; the guitar switch). Devices: Bluetooth,
// connected devices and the microphone with KDE's own switches. At the bottom: "Open PLUG" for the window.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Item {
    id: panel
    property var app
    readonly property var a: app
    readonly property real gu: Kirigami.Units.gridUnit
    readonly property real sp: Kirigami.Units.smallSpacing
    readonly property color ink: Kirigami.Theme.textColor
    readonly property color acc: Kirigami.Theme.highlightColor
    function tint(col, al) { return Qt.rgba(col.r, col.g, col.b, al); }
    readonly property var shown: a.focusCat ? a.cats.filter(c => c.id === a.focusCat) : a.cats.filter(c => c.devices || c.apps.length)
    readonly property var asks: a.focusCat ? a.waiting.filter(w => w.category === a.focusCat) : a.waiting

    Layout.minimumWidth: gu * 18
    Layout.preferredWidth: gu * 22
    Layout.minimumHeight: gu * 16
    Layout.preferredHeight: Math.min(col.implicitHeight + list.implicitHeight + gu, gu * 40)

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: panel.sp * 2
        spacing: panel.sp * 1.5

        // ---- header: mark, PLUG, tagline, pin --------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: panel.gu * 0.6
            PlugMark {
                Layout.preferredWidth: panel.gu * 3.2
                Layout.preferredHeight: Layout.preferredWidth
                mode: panel.a.paused ? "unplugged" : "ripping"
                accent: panel.a.paused || panel.a.off ? panel.tint(panel.ink, 0.6) : panel.acc
                ink: panel.ink; ground: Kirigami.Theme.backgroundColor
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents.Label {
                    text: "PLUG"                                        // the name stays English
                    color: panel.acc
                    font.pixelSize: panel.gu * 1.6
                    font.weight: Font.DemiBold
                    font.letterSpacing: panel.gu * 0.22
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    readonly property string c: panel.acc.toString()
                    function word(w) { return "<font color='" + c + "'><b>" + w[0] + "</b></font>" + w.slice(1); }
                    textFormat: Text.StyledText
                    text: ["Pause", "Lovely", "Uplinks", "Globally"].map(word).join(" ")   // stays English
                    font.pixelSize: panel.gu * 0.8
                    wrapMode: Text.WordWrap
                }
            }
            Pin { app: panel.a }
        }

        // ---- switched off: what PLUG does, and the button to switch it on -------------------------
        ColumnLayout {
            visible: panel.a.off
            Layout.fillWidth: true
            spacing: panel.sp * 1.5
            PlasmaComponents.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: i18n("PLUG is off: every app is online and nothing is counted.")
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                font: Kirigami.Theme.smallFont
                text: i18n("Switched on, the apps you have now stay online. An app installed later has to ask before it goes online. What each app sends is counted on this computer only.")
            }
            Pill { Layout.fillWidth: true; accent: true; text: i18n("Switch PLUG on"); onClicked: panel.a.switchOn() }
        }

        // ---- what goes out now, and Pause everything ---------------------------------------------
        RowLayout {
            visible: !panel.a.off
            Layout.fillWidth: true
            spacing: panel.sp * 2
            Spark {
                Layout.fillWidth: true
                Layout.preferredHeight: panel.gu * 1.6
                values: panel.a.st && panel.a.st.spark ? panel.a.st.spark : []
                colour: panel.acc
                base: panel.tint(panel.ink, 0.15)
            }
            ColumnLayout {
                spacing: 0
                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignRight
                    text: "↑ " + panel.a.bytes(panel.a.st && panel.a.st.rate ? panel.a.st.rate.up : NaN, true)
                    font: Kirigami.Theme.smallFont
                }
                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignRight
                    text: "↓ " + panel.a.bytes(panel.a.st && panel.a.st.rate ? panel.a.st.rate.down : NaN, true)
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                }
            }
        }
        ArmPill {
            visible: !panel.a.off
            Layout.fillWidth: true
            accent: panel.a.paused && !armed
            armed: panel.a.armed === "all"
            text: armed ? i18n("Click again to plug everything back in") : panel.a.paused ? i18n("Plug everything back in") : i18n("Unplug everything")
            onClicked: panel.a.setAll(!panel.a.paused)
        }
        PlasmaComponents.Label {
            visible: !panel.a.off
            Layout.fillWidth: true
            readonly property int on: panel.a.cats.reduce((n, c) => n + panel.a.onlineCount(c), 0)
            readonly property int all: panel.a.cats.reduce((n, c) => n + (c.apps ? c.apps.length : 0), 0)
            text: i18n("%1 of %2 apps plugged in", on, all)
                  + (panel.a.waiting.length ? " · " + i18np("1 waits for you", "%1 wait for you", panel.a.waiting.length) : "")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        // ---- one category (opened from the dock): its name and the way back to all --------------
        RowLayout {
            visible: panel.a.focusCat !== ""
            Layout.fillWidth: true
            CategoryGlyph {
                Layout.preferredWidth: panel.gu * 1.2; Layout.preferredHeight: Layout.preferredWidth
                glyph: panel.shown.length ? panel.shown[0].glyph : "other"
                color: panel.ink
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: panel.shown.length ? panel.shown[0].name : ""
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Pill {
                text: i18n("All categories")
                font: Kirigami.Theme.smallFont
                onClicked: panel.a.focusCat = ""
            }
        }

        // ---- an app waits for an answer -----------------------------------------------------------
        Repeater {
            model: panel.asks.slice(0, 1)
            Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: ask.implicitHeight + panel.sp * 3
                radius: Kirigami.Units.cornerRadius * 1.5
                color: panel.tint(panel.acc, 0.1)
                border.width: 1
                border.color: panel.acc
                ColumnLayout {
                    id: ask
                    anchors.fill: parent
                    anchors.margins: panel.sp * 1.5
                    spacing: panel.sp
                    PlasmaComponents.Label {
                        text: i18n("WAITS FOR YOU")
                        color: panel.acc
                        font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.92
                        font.letterSpacing: 0.6
                        font.weight: Font.DemiBold
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Kirigami.Icon { source: modelData.icon; Layout.preferredWidth: panel.gu * 1.6; Layout.preferredHeight: Layout.preferredWidth }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: i18n("<b>%1</b> wants to go online for the first time: %2, port %3",
                                       modelData.name, modelData.host, modelData.port)
                            textFormat: Text.StyledText
                            wrapMode: Text.WordWrap
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Pill { Layout.fillWidth: true; accent: true; text: i18n("Allow"); onClicked: panel.a.answer(modelData.id, "allow") }
                        Pill { Layout.fillWidth: true; text: i18n("Once"); onClicked: panel.a.answer(modelData.id, "once") }
                        Pill { Layout.fillWidth: true; text: i18n("Block"); onClicked: panel.a.answer(modelData.id, "block") }
                    }
                }
            }
        }

        // ---- the categories -------------------------------------------------------------------------
        QQC2.ScrollView {
            id: scroller
            clip: true
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            QQC2.ScrollBar.vertical.policy: QQC2.ScrollBar.vertical.size < 1 ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff
            ColumnLayout {
                id: list
                width: scroller.availableWidth - (scroller.QQC2.ScrollBar.vertical.visible ? scroller.QQC2.ScrollBar.vertical.width + 3 : 0)
                spacing: panel.sp * 0.75
                Repeater {
                    model: panel.shown
                    ColumnLayout {
                        id: catCol
                        required property var modelData
                        readonly property var cat: modelData
                        Layout.fillWidth: true
                        spacing: panel.sp * 0.75
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: panel.sp
                            Sub {
                                visible: a.focusCat === ""
                                text: catCol.cat.devices ? catCol.cat.name
                                      : catCol.cat.name + " · " + i18n("%1 of %2", a.onlineCount(catCol.cat), catCol.cat.apps.length)
                                fold: catCol.cat.id
                                panel: a
                            }
                            Item { visible: panel.a.focusCat !== ""; Layout.fillWidth: true }
                            // the whole category. It shows the state, like the guitars; one click unplugs, two clicks plug back in
                            ArmPill {
                                id: catSwitch
                                readonly property bool on: !catCol.cat.devices && panel.a.onlineCount(catCol.cat) > 0
                                visible: !catCol.cat.devices && !panel.a.paused && (catCol.cat.apps || []).some(x => x.allowed)
                                armed: panel.a.armed === "cat:" + catCol.cat.id
                                readonly property bool partly: on && (catCol.cat.apps || []).some(x => x.allowed && !x.on)
                                accent: on && !partly && !armed
                                font: Kirigami.Theme.smallFont
                                text: armed ? i18n("Click again") : partly ? i18n("Partly plugged") : on ? i18n("Plugged") : i18n("Unplugged")
                                PlasmaComponents.ToolTip.visible: hovered
                                PlasmaComponents.ToolTip.text: on ? i18n("Click to unplug all of %1", catCol.cat.name) : i18n("Click twice to plug all of %1 back in", catCol.cat.name)
                                onClicked: panel.a.setCategory(catCol.cat.id, !on)
                            }
                        }
                        PlasmaComponents.Label {
                            visible: !panel.a.off && !catCol.cat.devices && catCol.cat.apps.length === 0
                            Layout.fillWidth: true
                            text: i18n("No app here has been online yet. It appears as soon as you open it.")
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            wrapMode: Text.WordWrap
                        }
                        Repeater {
                            model: panel.a.focusCat !== "" || !panel.a.isFolded(catCol.cat.id) ? (catCol.cat.apps || []) : []
                            AppRow { required property var modelData; item: modelData }
                        }
                        Repeater {
                            model: panel.a.focusCat !== "" || !panel.a.isFolded(catCol.cat.id) ? (catCol.cat.items || []) : []
                            DeviceRow { required property var modelData; item: modelData }
                        }
                    }
                }
            }
        }

        // ---- bottom: the window, and the message line ---------------------------------------------------
        Pill {
            Layout.fillWidth: true
            text: i18n("Open PLUG")
            icon.name: "window-new"
            onClicked: panel.a.openWindow(panel.a.focusCat ? "category:" + panel.a.focusCat : "")
        }
        PlasmaComponents.Label {
            visible: panel.a.msg !== ""
            Layout.fillWidth: true
            text: panel.a.msg
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
        }
    }

    function note(i) {
        return ({ "no-adapter": i18n("This computer has no Bluetooth adapter"), "off": i18n("Off"), "connected": i18n("Connected over Bluetooth"),
                  "not-connected": i18n("Not connected"), "listening": i.on ? i18n("Listening – an app is using it") : i18n("Muted"),
                  "quiet": i.on ? i18n("On, no app is using it") : i18n("Muted"),
                  "on": i.n ? i18np("On · 1 device connected", "On · %1 devices connected", i.n) : i18n("On, nothing connected") })[i.note] || "";
    }

    // the menu's button with room for round ends (Plasma's own margins are too tight for them)
    component Pill: PillButton {
        leftPadding: panel.gu * 0.7; rightPadding: panel.gu * 0.7
        topPadding: panel.sp * 1.25; bottomPadding: panel.sp * 1.25
    }

    // a pill that can wait for its second click: red, as Avola's power buttons
    component ArmPill: Pill {
        id: ap
        property bool armed: false
        Rectangle {
            anchors.fill: parent
            z: -1
            visible: ap.armed
            radius: Math.min(width, height) / 2 * ap.round
            color: panel.tint(Kirigami.Theme.negativeTextColor, 0.55)
            border.width: 1
            border.color: Kirigami.Theme.negativeTextColor
        }
    }

    // one app: its icon, name, today's traffic, the guitar switch
    component AppRow: Rectangle {
        id: r
        property var item
        readonly property bool on: item.on && !panel.a.paused
        readonly property bool armed: panel.a.armed === "app:" + item.id
        Layout.fillWidth: true
        implicitHeight: Math.max(panel.gu * 2.6, rc.implicitHeight + panel.sp * 2)
        radius: Kirigami.Units.cornerRadius * 1.5
        color: panel.tint(panel.ink, 0.05)
        border.width: 1
        border.color: panel.tint(panel.ink, 0.09)
        RowLayout {
            id: rc
            anchors.fill: parent
            anchors.leftMargin: panel.sp * 1.5
            anchors.rightMargin: panel.sp
            spacing: panel.sp * 1.5
            Kirigami.Icon { source: r.item.icon; Layout.preferredWidth: panel.gu * 1.6; Layout.preferredHeight: Layout.preferredWidth }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents.Label { Layout.fillWidth: true; text: r.item.name; elide: Text.ElideRight }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: r.armed ? i18n("Click again to plug it back in")
                          : r.item.asks ? i18n("New – has to ask before it goes online")
                          : !r.on && r.item.blocked ? i18np("Unplugged · tried once today", "Unplugged · tried %1 times today", r.item.blocked)
                          : !r.on ? i18n("Unplugged")
                          : r.item.mode === "lan" ? i18n("Local network only")
                          : (r.item.up || r.item.down) ? i18n("↑ %1  ↓ %2 today", panel.a.bytes(r.item.up), panel.a.bytes(r.item.down))
                          : i18n("Nothing sent today")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.65
                    elide: Text.ElideRight
                }
            }
            PlasmaComponents.Button {
                id: sw
                Layout.preferredWidth: panel.gu * 2.2
                Layout.preferredHeight: Layout.preferredWidth
                padding: 0
                enabled: !panel.a.paused
                onClicked: r.item.asks ? panel.a.answer(r.item.id, "allow") : panel.a.setApp(r.item.id, !r.item.on)
                PlasmaComponents.ToolTip.text: r.on ? i18n("Plugged – click to unplug %1", r.item.name)
                                                    : i18n("Unplugged – click twice to plug %1 back in", r.item.name)
                PlasmaComponents.ToolTip.visible: hovered
                background: Rectangle {
                    radius: width / 2 * Math.max(0.35, panel.a.round)
                    color: r.armed ? panel.tint(Kirigami.Theme.negativeTextColor, 0.55) : r.on ? panel.tint(panel.acc, sw.down ? 0.5 : 0.22) : panel.tint(panel.ink, sw.hovered ? 0.12 : 0.06)
                    border.width: 1
                    border.color: r.armed ? Kirigami.Theme.negativeTextColor : r.on ? panel.acc : panel.tint(panel.ink, 0.3)
                }
                contentItem: PlugMark {
                    small: true
                    mode: r.on ? "plugged" : "unplugged"
                    accent: r.on ? panel.acc : panel.tint(panel.ink, 0.6)
                    ink: panel.ink; ground: Kirigami.Theme.backgroundColor
                }
            }
        }
    }

    // one device: Bluetooth, a connected device, the microphone – KDE's own switches
    component DeviceRow: Rectangle {
        id: d
        property var item
        Layout.fillWidth: true
        implicitHeight: Math.max(panel.gu * 2.6, dc.implicitHeight + panel.sp * 2)
        radius: Kirigami.Units.cornerRadius * 1.5
        color: panel.tint(panel.ink, 0.05)
        border.width: 1
        border.color: panel.tint(panel.ink, 0.09)
        RowLayout {
            id: dc
            anchors.fill: parent
            anchors.leftMargin: panel.sp * 1.5
            anchors.rightMargin: panel.sp * 1.5
            spacing: panel.sp * 1.5
            Kirigami.Icon { source: d.item.icon; Layout.preferredWidth: panel.gu * 1.6; Layout.preferredHeight: Layout.preferredWidth }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents.Label { Layout.fillWidth: true; text: d.item.name; elide: Text.ElideRight }
                PlasmaComponents.Label { Layout.fillWidth: true; text: panel.note(d.item); font: Kirigami.Theme.smallFont; opacity: 0.65; elide: Text.ElideRight }
            }
            PlasmaComponents.Switch {
                visible: d.item.switchable !== false
                checked: !!d.item.on
                onToggled: panel.a.setDevice(d.item.id, checked)
            }
        }
    }

    // the upload of the last minutes, one line
    component Spark: Canvas {
        property var values: []
        property color colour
        property color base
        onValuesChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"); g.reset();
            g.strokeStyle = base; g.lineWidth = 1;
            g.beginPath(); g.moveTo(0, height - 0.5); g.lineTo(width, height - 0.5); g.stroke();
            if (values.length < 2) return;
            const mx = Math.max.apply(null, values) || 1;
            g.strokeStyle = colour; g.lineWidth = 1.6; g.lineJoin = "round";
            g.beginPath();
            values.forEach((v, i) => {
                const x = i / (values.length - 1) * width, y = height - 2 - v / mx * (height - 4);
                if (i) g.lineTo(x, y); else g.moveTo(x, y);
            });
            g.stroke();
        }
    }
}
