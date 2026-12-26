// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Markus Peter
// PLUG – "Pause Lovely Uplinks Globally" – the window (Markus 2026-12-23). The header with the mark, the
// name and the tagline sits on every page. Pages on the left: Overview, Apps (and one app), Devices, Settings.
// Colours only from the desktop palette (SystemPalette). Reading: `app-plug status --json` (no password).
// Every change: `app-plug …`. Unplugging is one click, plugging back in two (red in between, 4 s), like Avola's
// power buttons; only an app that was never allowed asks for the admin password (the engine decides that).
// Runs on any desktop: QtQuick.Controls only, no Plasma or Kirigami.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1280
    height: 820
    minimumWidth: 900
    minimumHeight: 600
    visible: true
    title: "PLUG"

    SystemPalette { id: sp; colorGroup: SystemPalette.Active }
    palette.window: sp.window; palette.windowText: sp.windowText; palette.base: sp.base; palette.text: sp.text
    palette.button: sp.button; palette.buttonText: sp.buttonText; palette.highlight: sp.highlight
    palette.highlightedText: sp.highlightedText; palette.mid: sp.mid; palette.dark: sp.dark; palette.light: sp.light
    color: sp.window

    // --- size: from the desktop's font, up to ×1.35 on a big window ---------------------------------
    readonly property real s: Math.max(1, Math.min(1.35, Math.min(width / 1180, height / 800)))
    readonly property int m: Math.round(18 * s)
    readonly property int gap: Math.round(12 * s)
    font.pixelSize: Math.round(Qt.application.font.pixelSize * s)

    // --- data -----------------------------------------------------------------------------------------
    property var st: null
    property string msg: ""
    property string page: startPage.split(":")[0] || "overview"    // overview | apps | app | blocked | devices | settings
    property string appId: page === "app" ? startPage.slice(4) : ""
    property string range: "today"
    property string search: ""
    readonly property bool off: !!(st && st.off)
    readonly property bool paused: !!(st && st.paused)
    readonly property var look: st && st.look ? st.look : null
    readonly property real round: look ? look.roundness / 100 : 0
    readonly property int cardRadius: Math.round((look ? 4 + 12 * round : 8) * s)
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    // chart colours from the desktop: the accent, its partner (the opposite hue), a third hue between, rest grey
    readonly property var series: [sp.highlight,
        Qt.hsla((sp.highlight.hslHue + 0.5) % 1, 0.62, 0.58, 1),
        Qt.hsla((sp.highlight.hslHue + 0.33) % 1, 0.55, 0.5, 1),
        tint(sp.text, 0.35)]

    property var jobs: ({})
    function call(argv, cb) { const id = runner.run(argv); jobs[id] = cb }
    Connections {
        target: runner
        function onFinished(id, code, text) { const cb = win.jobs[id]; delete win.jobs[id]; if (cb) cb(code, text) }
    }
    function refresh() {
        const one = page === "app" ? ["--app", appId] : []
        call(["app-plug", "status", "--json", "--range", range].concat(one, page === "devices" ? [] : ["--light"]), (code, text) => {
            try {
                const n = JSON.parse(text)
                // lists keep their rows while nothing was added or removed, so a click never lands on a row that is just rebuilt
                const k = JSON.stringify(n.categories.map(c => [c.id, (c.apps || c.items).map(a => a.id)]))
                st = n
                if (k !== rowKey) { rowKey = k; rows = n.categories.filter(c => c.apps && c.apps.length).map(c => ({ id: c.id, apps: c.apps.map(a => a.id).sort((x, y) => appOf(x).name.localeCompare(appOf(y).name)) })) }
                if (n.detail) { detail = n.detail; detailOf = appId }
                broken = ""
            } catch (e) { broken = "⚠ " + (text.trim().split("\n").pop() || qsTr("PLUG's service does not answer")) }
        })
    }
    property string rowKey: ""
    property var rows: []
    property var detail: null
    property string detailOf: ""
    property string broken: ""
    // the command answers in English; these three can reach the user
    function said(t) {
        t = String(t).trim().split("\n").pop();
        return ({ "Not allowed – nothing was changed.": qsTr("Not allowed – nothing was changed."),
                  "PLUG was not switched on.": qsTr("PLUG was not switched on."),
                  "PLUG was not switched off.": qsTr("PLUG was not switched off.") })[t] || t;
    }
    function act(args) { call(["app-plug"].concat(args), (code, text) => { msg = code ? "⚠ " + said(text) : ""; refresh() }) }
    onPageChanged: { armed = ""; refresh() }
    onAppIdChanged: if (page === "app") refresh()
    Component.onCompleted: refresh()
    Timer { interval: 3000; repeat: true; running: win.visibility !== Window.Minimized && win.visibility !== Window.Hidden; onTriggered: win.refresh() }

    // less strict needs two clicks: the first turns the button red, the second (within 4 s) does it
    property string armed: ""
    Timer { id: disarm; interval: 4000; onTriggered: win.armed = "" }
    function twice(key, args) {
        if (armed !== key) { armed = key; disarm.restart(); return }
        armed = ""; act(args)
    }
    function setApp(id, on) { if (on) twice("app:" + id, ["app", id, "plug"]); else act(["app", id, "unplug"]) }
    function setAll(on) { if (on) twice("all", ["all", "plug"]); else act(["all", "unplug"]) }
    function setMode(id, mode) {
        const order = ["paused", "lan", "online"], a = appOf(id)
        const name = ({ paused: "unplugged", lan: "lan", online: "plugged" })[mode]
        if (order.indexOf(mode) > order.indexOf(a.mode)) twice("mode:" + id + mode, ["app", id, "mode", name])
        else act(["app", id, "mode", name])
    }
    function openApp(id) { appId = id; page = "app" }
    function openPage(p) {                                       // from a second start: app-plug window --page …
        if (p.indexOf("app:") === 0) openApp(p.slice(4)); else if (p) page = p.split(":")[0] === "category" ? "apps" : p
    }
    readonly property var catNames: ({ ai: qsTr("AI"), web: qsTr("Web browsers"), office: qsTr("Office"), mail: qsTr("Mail and chat"),
        system: qsTr("System"), games: qsTr("Games"), other: qsTr("Other apps"), devices: qsTr("Devices") })
    function since() { return range === "today" ? qsTr("Since midnight") : range === "7d" ? qsTr("Last 7 days") : qsTr("Last 30 days") }
    function stateLine(a) {
        return a.asks ? qsTr("New – has to ask before it goes online")
             : !a.on || paused ? (a.blocked ? qsTr("Unplugged · %1 attempts blocked").arg(a.blocked) : qsTr("Unplugged"))
             : a.mode === "lan" ? qsTr("Local network only")
             : a.up || a.down ? "↑ " + bytes(a.up) + "   ↓ " + bytes(a.down) : qsTr("Nothing sent")
    }

    function esc(t) { return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;") }
    // red for the second click: KDE's own "negative" colour, reported by app-plug (SystemPalette has none); else Breeze's
    readonly property color red: st && st.negative ? st.negative : "#DA4453"
    function bytes(v) {
        if (v === undefined || v === null || isNaN(v)) return "–"
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0
        while (v >= 1000 && i < u.length - 1) { v /= 1000; i++ }
        return ((v >= 100 || i === 0) ? Math.round(v) : v.toFixed(1)) + " " + u[i]
    }
    readonly property var allApps: st ? st.categories.filter(c => c.apps).reduce((l, c) => l.concat(c.apps.map(a => Object.assign({ cat: c.id }, a))), []) : []
    readonly property var none: ({ id: "", name: "", on: false, asks: false, mode: "", cat: "other", up: 0, down: 0, blocked: 0, conns: 0, allowed: false })
    function appOf(id) { return allApps.find(a => a.id === id) || none }
    readonly property int onCount: paused ? 0 : allApps.filter(a => a.on).length

    // ---- layout: header on top (every page), page list left, the page right ----------------------------
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: win.m
        spacing: win.gap

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(12 * win.s)
            PlugMark {
                Layout.preferredWidth: Math.round(56 * win.s); Layout.preferredHeight: Layout.preferredWidth
                mode: win.paused || win.off ? "unplugged" : "ripping"
                accent: win.paused || win.off ? win.tint(sp.text, 0.6) : sp.highlight
                ink: sp.text; ground: sp.window
            }
            Label {
                text: "PLUG"                                                // the name stays English
                color: sp.highlight
                font.pixelSize: Math.round(win.font.pixelSize * 2.4)
                font.weight: Font.DemiBold
                font.letterSpacing: Math.round(win.font.pixelSize * 0.5)
            }
            Label {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                function word(w) { return "<font color='" + sp.highlight + "'><b>" + w[0] + "</b></font>" + w.slice(1) }
                textFormat: Text.StyledText
                text: ["Pause", "Lovely", "Uplinks", "Globally"].map(word).join(" ")   // stays English
                font.pixelSize: Math.round(win.font.pixelSize * 1.35)
                elide: Text.ElideRight
            }
            Label {
                text: win.st && !win.off ? "↑ " + win.bytes(win.st.rate.up) + "/s   ↓ " + win.bytes(win.st.rate.down) + "/s" : ""
                opacity: 0.75
            }
            ArmBtn {
                visible: !!win.st && !win.off
                accent: win.paused
                armed: win.armed === "all"
                text: armed ? qsTr("Click again to plug everything back in") : win.paused ? qsTr("Plug everything back in") : qsTr("Unplug everything")
                onClicked: win.setAll(win.paused)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: win.gap

            // the page list
            ColumnLayout {
                Layout.preferredWidth: Math.round(200 * win.s)
                Layout.maximumWidth: Math.round(200 * win.s)
                Layout.fillWidth: false
                Layout.fillHeight: true
                spacing: Math.round(3 * win.s)
                Repeater {
                    model: [["overview", qsTr("Overview")], ["apps", qsTr("Apps")], ["blocked", qsTr("Blocked")], ["devices", qsTr("Devices")], ["settings", qsTr("Settings")]]
                    ItemDelegate {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData[1]
                        highlighted: win.page === modelData[0] || (win.page === "app" && modelData[0] === "apps")
                        onClicked: win.page = modelData[0]
                        topPadding: Math.round(8 * win.s); bottomPadding: topPadding; leftPadding: Math.round(14 * win.s)
                        contentItem: Label { text: parent.text; color: sp.text; font.weight: parent.highlighted ? Font.DemiBold : Font.Normal }
                        background: Rectangle {
                            radius: Math.min(width, height) / 2 * win.round
                            color: parent.highlighted ? win.tint(sp.highlight, 0.32) : parent.hovered ? win.tint(sp.text, 0.08) : "transparent"
                            border.width: parent.highlighted ? 1 : 0
                            border.color: sp.highlight
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // the page
            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: !!win.st
                sourceComponent: win.page === "settings" ? settingsPage : win.page === "devices" ? devicesPage : win.off ? offPage
                               : win.page === "app" ? appPage : win.page === "blocked" ? blockedPage : win.page === "apps" ? appsPage : overview
            }
        }
        Label { visible: text !== ""; text: win.broken || win.msg; Layout.fillWidth: true; wrapMode: Text.WordWrap }
    }

    // ---- parts -------------------------------------------------------------------------------------------
    component Card: Rectangle {
        default property alias content: box.data
        property string title
        radius: win.cardRadius
        color: win.tint(sp.text, 0.06)
        border.width: 1
        border.color: win.tint(sp.text, 0.10)
        implicitHeight: box.implicitHeight + win.gap * 2
        ColumnLayout {
            id: box
            anchors.fill: parent
            anchors.margins: win.gap
            spacing: Math.round(8 * win.s)
            Label { visible: parent.parent.title !== ""; text: parent.parent.title; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true; Layout.minimumWidth: 0
                    font.pixelSize: Math.round(win.font.pixelSize * 1.1) }
        }
    }
    component Tile: Card {
        property string value
        property string note
        Layout.fillWidth: true
        Label { text: value; font.pixelSize: Math.round(win.font.pixelSize * 1.9); font.weight: Font.DemiBold }
        Label { text: note; opacity: 0.65; visible: note !== ""; font.pixelSize: Math.round(win.font.pixelSize * 0.9) }
    }
    component AppIcon: Item {
        property var app
        implicitWidth: Math.round(28 * win.s); implicitHeight: implicitWidth
        id: ai
        readonly property string icon: app && app.icon ? app.icon : ""
        Image {                                                  // from the desktop's icon theme
            id: themed
            anchors.fill: parent; fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
            source: ai.icon && ai.icon[0] !== "/" && ai.icon !== "application-x-executable" && runner && runner.hasIcon(ai.icon) ? "image://theme/" + ai.icon : ""
        }
        Image {                                                  // else the file app-plug found
            id: filed
            anchors.fill: parent; fillMode: Image.PreserveAspectFit
            visible: themed.status !== Image.Ready
            sourceSize: themed.sourceSize
            source: visible && ai.app && ai.app.iconPath ? "file://" + ai.app.iconPath : ""
        }
        Rectangle {                                              // no icon: the first letter on a soft tile
            anchors.fill: parent
            visible: themed.status !== Image.Ready && filed.status !== Image.Ready
            radius: width * 0.24
            color: win.tint(sp.text, 0.14)
            Label { anchors.centerIn: parent; text: ((parent.parent.app && parent.parent.app.name) || " ")[0]; font.weight: Font.Bold }
        }
    }
    component ArmBtn: Item {                                     // a button that can wait for its second click: red
        id: ab
        property bool armed: false
        property alias text: abb.text
        property alias accent: abb.accent
        property alias checked: abb.checked
        signal clicked()
        implicitWidth: abb.implicitWidth; implicitHeight: abb.implicitHeight
        Rectangle {
            anchors.fill: parent; visible: ab.armed
            radius: Math.min(width, height) / 2 * win.round
            color: win.tint(win.red, 0.55); border.width: 1; border.color: win.red
        }
        Btn { id: abb; anchors.fill: parent; flat: ab.armed; onClicked: ab.clicked() }
    }
    component Title: Label { font.pixelSize: Math.round(win.font.pixelSize * 1.7); font.weight: Font.DemiBold; elide: Text.ElideRight }
    component Small: Label { opacity: 0.65; font.pixelSize: Math.round(win.font.pixelSize * 0.88); elide: Text.ElideRight }
    component Body: Label { opacity: 0.85; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    component Page: ScrollView {                                 // scrolls when the window is small; the bar stays visible then
        id: pg
        default property alias content: pgc.data
        contentWidth: availableWidth
        ScrollBar.vertical.policy: ScrollBar.vertical.size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        ColumnLayout { id: pgc; width: pg.availableWidth - (pg.ScrollBar.vertical.visible ? pg.ScrollBar.vertical.width + 4 : 0); spacing: win.gap }
    }
    component Toggle: Button {                                   // the guitar switch of one app
        id: tg
        property var app: win.none
        readonly property bool on: app.on && !win.paused
        readonly property bool armed: win.armed === "app:" + app.id
        enabled: !win.paused && !app.asks
        onClicked: win.setApp(app.id, !app.on)
        ToolTip.visible: hovered; ToolTip.delay: 500
        ToolTip.text: armed ? qsTr("Click again to plug it back in") : on ? qsTr("Plugged – click to unplug %1").arg(app.name) : qsTr("Unplugged – click twice to plug %1 back in").arg(app.name)
        padding: 0
        implicitWidth: Math.round(40 * win.s); implicitHeight: implicitWidth
        background: Rectangle {
            radius: width / 2 * Math.max(0.35, win.look ? win.round : 1)
            color: tg.armed ? win.tint(win.red, 0.55) : tg.on ? win.tint(sp.highlight, tg.down ? 0.5 : 0.22) : win.tint(sp.text, tg.hovered ? 0.12 : 0.06)
            border.width: 1
            border.color: tg.armed ? win.red : tg.on ? sp.highlight : win.tint(sp.text, 0.3)
        }
        contentItem: PlugMark { small: true; mode: tg.on ? "plugged" : "unplugged"
                                accent: tg.on ? sp.highlight : win.tint(sp.text, 0.6); ink: sp.text; ground: sp.window }
    }

    component Waiting: Repeater {                                // new apps that ask; only: just this one
        property string only: ""
        model: win.st ? win.st.waiting.filter(w => !only || w.id === only || w.row === only).length : 0
        Rectangle {
            id: wc
            required property int index
            readonly property var w: (win.st ? win.st.waiting.filter(x => !wc.one || x.id === wc.one || x.row === wc.one) : [])[index] || ({ id: "", name: "", host: "", port: 0 })
            readonly property string one: win.page === "app" ? win.appId : ""
            Layout.fillWidth: true
            implicitHeight: wr.implicitHeight + win.gap * 2
            radius: win.cardRadius
            color: win.tint(sp.highlight, 0.12); border.width: 1; border.color: sp.highlight
            RowLayout {
                id: wr
                anchors.fill: parent; anchors.margins: win.gap; spacing: win.gap
                Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; textFormat: Text.StyledText
                        text: qsTr("<b>%1</b> wants to go online for the first time: %2, port %3").arg(win.esc(wc.w.name)).arg(win.esc(wc.w.host)).arg(wc.w.port) }
                Btn { accent: true; text: qsTr("Allow"); onClicked: win.act(["answer", wc.w.id, "allow"]) }
                Btn { text: qsTr("Once"); onClicked: win.act(["answer", wc.w.id, "once"]) }
                Btn { text: qsTr("Block"); onClicked: win.act(["answer", wc.w.id, "block"]) }
            }
        }
    }

    // ---- Overview ------------------------------------------------------------------------------------------
    Component {
        id: overview
        Page {
            Waiting {}
            RowLayout {
                Layout.fillWidth: true
                Title { text: qsTr("Overview"); Layout.fillWidth: true }
                Repeater {
                    model: [["today", qsTr("Today")], ["7d", qsTr("7 days")], ["30d", qsTr("30 days")]]
                    Btn { required property var modelData; text: modelData[1]; checked: win.range === modelData[0]
                          onClicked: { win.range = modelData[0]; win.refresh() } }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: win.gap
                Tile { title: qsTr("Sent"); value: win.st ? win.bytes(win.st.totals.up) : "–"; note: win.since() }
                Tile { title: qsTr("Received"); value: win.st ? win.bytes(win.st.totals.down) : "–"; note: win.since() }
                Tile { title: qsTr("Apps plugged in"); value: qsTr("%1 of %2").arg(win.onCount).arg(win.allApps.length)
                       note: win.st && win.st.waiting.length ? qsTr("%1 waiting for you").arg(win.st.waiting.length) : qsTr("None is waiting") }
                Tile { title: qsTr("Blocked attempts"); value: win.st ? String(win.st.totals.blocked) : "–"; note: win.since()
                       TapHandler { onTapped: win.page = "blocked" }
                       HoverHandler { cursorShape: Qt.PointingHandCursor } }
            }
            Card {
                title: win.range === "today" ? qsTr("Sent per hour, by app") : qsTr("Sent by hour of the day, by app")
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(250 * win.s)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: win.gap
                    Label { id: tip; Layout.fillWidth: true; opacity: 0.8; elide: Text.ElideRight
                            text: qsTr("Point at an hour to see its values") }
                    Repeater {
                        model: win.st ? win.st.hourly.series : []
                        RowLayout {
                            required property var modelData
                            required property int index
                            spacing: 4
                            Rectangle { width: 10; height: 10; radius: 3; color: win.series[Math.min(index, 3)] }
                            Label { text: modelData.id === "other" ? qsTr("Other") : modelData.name; opacity: 0.85 }
                        }
                    }
                }
                Canvas {
                    id: chart
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    property int hover: -1
                    readonly property var ser: win.st ? win.st.hourly.series : []
                    onSerChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHoverChanged: requestPaint()
                    readonly property real padL: 44 * win.s
                    readonly property real padB: 18 * win.s
                    readonly property real slot: (width - padL) / 24
                    function maxV() { let m = 1; for (let h = 0; h < 24; h++) m = Math.max(m, ser.reduce((t, s) => t + s.values[h], 0)); return m }
                    onPaint: {
                        const g = getContext("2d"); g.reset()
                        if (!ser.length) return
                        const mx = maxV() * 1.1, H = height - padB
                        const step = Math.pow(10, Math.floor(Math.log10(mx / 3))) * (mx / 3 / Math.pow(10, Math.floor(Math.log10(mx / 3))) > 5 ? 5 : mx / 3 / Math.pow(10, Math.floor(Math.log10(mx / 3))) > 2 ? 2 : 1)
                        g.font = Math.round(11 * win.s) + "px sans-serif"
                        for (let v = 0; v <= mx; v += step) {                 // grid, quiet
                            const y = H - v / mx * H
                            g.strokeStyle = win.tint(sp.text, 0.12); g.lineWidth = 1
                            g.beginPath(); g.moveTo(padL, y + 0.5); g.lineTo(width, y + 0.5); g.stroke()
                            g.fillStyle = win.tint(sp.text, 0.6); g.fillText(win.bytes(v), 0, y + 4)
                        }
                        const bw = Math.min(slot * 0.66, 30 * win.s)
                        for (let h = 0; h < 24; h++) {
                            let y = H; const x = padL + h * slot + (slot - bw) / 2
                            const top = ser.reduce((k, s, i) => s.values[h] > 0 ? i : k, -1)
                            ser.forEach((s, i) => {
                                const v = s.values[h]; if (!v) return
                                const hh = v / mx * H
                                g.fillStyle = win.series[Math.min(i, 3)]
                                const r = i === top ? Math.min(4 * win.s, bw / 2) : 0
                                const y0 = y - hh, y1 = y - (i === 0 ? 0 : 2)     // 2 px gap between segments
                                g.beginPath(); g.moveTo(x, y1); g.lineTo(x, y0 + r)
                                g.arcTo(x, y0, x + r, y0, r); g.lineTo(x + bw - r, y0); g.arcTo(x + bw, y0, x + bw, y0 + r, r)
                                g.lineTo(x + bw, y1); g.closePath(); g.fill()
                                y -= hh
                            })
                            if (h === hover) { g.strokeStyle = win.tint(sp.text, 0.5); g.lineWidth = 1; g.strokeRect(x - 2.5, y - 3.5, bw + 5, H - y + 4) }
                            if (h % 3 === 0) { g.fillStyle = win.tint(sp.text, 0.6); g.fillText(String(h).padStart(2, "0"), x, height - 3) }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true
                        onPositionChanged: (e) => {
                            const h = Math.floor((e.x - chart.padL) / chart.slot)
                            chart.hover = h >= 0 && h < 24 ? h : -1
                            tip.text = chart.hover < 0 ? qsTr("Point at an hour to see its values")
                                : String(h).padStart(2, "0") + ":00 – " + String(h + 1).padStart(2, "0") + ":00 · "
                                  + chart.ser.map(s => (s.id === "other" ? qsTr("Other") : s.name) + " " + win.bytes(s.values[h])).join(" · ")
                        }
                        onExited: { chart.hover = -1; tip.text = qsTr("Point at an hour to see its values") }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: win.gap
                Card {
                    title: qsTr("Who sends the most")
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 3
                    Repeater {
                        model: Math.min(5, win.allApps.filter(a => a.up).length)
                        RowLayout {
                            required property int index
                            readonly property var ap: win.allApps.slice().sort((x, y) => y.up - x.up)[index] || win.none
                            Layout.fillWidth: true
                            spacing: win.gap
                            AppIcon { app: ap }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
                                Label { text: ap.name; font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                                Small { text: win.catNames[ap.cat] || "" }
                            }
                            Label { text: "↑ " + win.bytes(ap.up); Layout.preferredWidth: Math.round(80 * win.s) }
                            Label { text: "↓ " + win.bytes(ap.down); opacity: 0.7; Layout.preferredWidth: Math.round(80 * win.s) }
                            Btn { text: qsTr("Details"); onClicked: win.openApp(ap.id) }
                        }
                    }
                    Body { visible: !win.allApps.some(a => a.up); text: qsTr("Nothing sent yet."); opacity: 0.65 }
                    Item { Layout.fillHeight: true }
                }
                Card {
                    title: qsTr("New places today")
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 2
                    Repeater {
                        model: win.st ? win.st.feed.slice(0, 8) : []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: win.gap
                            Label { text: modelData.time; opacity: 0.65; font.features: { "tnum": 1 } }
                            Label { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.StyledText
                                    text: "<b>" + win.esc(modelData.app) + "</b> → " + win.esc(modelData.host) }
                            Tag { visible: modelData.result === "blocked"; text: qsTr("Blocked") }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }

    // ---- PLUG is off -----------------------------------------------------------------------------------------
    Component {
        id: offPage
        Page {
            Title { text: qsTr("PLUG is off"); Layout.fillWidth: true }
            Card {
                Layout.fillWidth: true
                Body { text: qsTr("Every app is online and nothing is counted.") }
                Body { text: qsTr("Switched on, the apps you have now stay online. An app installed later has to ask before it goes online. What each app sends is counted on this computer only.") }
                Btn { accent: true; text: qsTr("Switch PLUG on"); onClicked: win.act(["on"]) }
            }
        }
    }

    // ---- Apps: all of them, by category ------------------------------------------------------------------------
    Component {
        id: appsPage
        Page {
            RowLayout {
                Layout.fillWidth: true
                spacing: win.gap
                Title { text: qsTr("Apps") }
                Small { Layout.fillWidth: true; text: qsTr("%1 of %2 apps plugged in").arg(win.onCount).arg(win.allApps.length) }
                TextField { placeholderText: qsTr("Search"); text: win.search; onTextEdited: win.search = text; Layout.preferredWidth: Math.round(220 * win.s)
                            color: sp.text; placeholderTextColor: win.tint(sp.text, 0.55); leftPadding: Math.round(12 * win.s); rightPadding: leftPadding
                            topPadding: Math.round(5 * win.s); bottomPadding: topPadding
                            background: Rectangle { radius: Math.min(width, height) / 2 * win.round; color: win.tint(sp.text, 0.06); border.width: 1
                                                    border.color: parent.activeFocus ? sp.highlight : win.tint(sp.text, 0.14) } }
            }
            Waiting {}
            Repeater {
                model: win.rows
                ColumnLayout {
                    id: cat
                    required property var modelData
                    readonly property var list: modelData.apps.map(i => win.appOf(i))
                    readonly property int on: win.paused ? 0 : list.filter(a => a.on).length
                    readonly property bool partly: on > 0 && list.some(a => a.allowed && !a.on)
                    readonly property bool found: list.some(a => a.name.toLowerCase().indexOf(win.search.toLowerCase()) >= 0)
                    visible: found
                    Layout.fillWidth: true
                    spacing: Math.round(6 * win.s)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: win.gap
                        Label { text: win.catNames[cat.modelData.id] || cat.modelData.id; font.weight: Font.DemiBold; font.pixelSize: Math.round(win.font.pixelSize * 1.1) }
                        Small { text: qsTr("%1 of %2").arg(cat.on).arg(cat.list.length) }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.tint(sp.text, 0.15) }
                        ArmBtn {                                 // shows the state; one click unplugs, two plug back in
                            visible: !win.paused && cat.list.some(a => a.allowed)
                            armed: win.armed === "cat:" + cat.modelData.id
                            accent: cat.on > 0 && !cat.partly && !armed
                            text: armed ? qsTr("Click again") : cat.partly ? qsTr("Partly plugged") : cat.on ? qsTr("Plugged") : qsTr("Unplugged")
                            onClicked: cat.on ? win.act(["category", cat.modelData.id, "unplug"])
                                              : win.twice("cat:" + cat.modelData.id, ["category", cat.modelData.id, "plug"])
                        }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(1, Math.floor(cat.width / (330 * win.s)))
                        columnSpacing: Math.round(8 * win.s); rowSpacing: columnSpacing
                        Repeater {
                            model: cat.modelData.apps
                            AbstractButton {
                                id: row
                                required property string modelData
                                readonly property var ap: win.appOf(modelData)
                                visible: ap.name.toLowerCase().indexOf(win.search.toLowerCase()) >= 0
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0; Layout.preferredWidth: 1; Layout.maximumWidth: (cat.width - (parent.columns - 1) * parent.columnSpacing) / parent.columns
                                padding: Math.round(8 * win.s)
                                onClicked: win.openApp(modelData)
                                background: Rectangle { radius: win.cardRadius; color: win.tint(sp.text, row.hovered ? 0.10 : 0.06); border.width: 1
                                                        border.color: row.visualFocus ? sp.highlight : win.tint(sp.text, 0.10) }
                                contentItem: RowLayout {
                                    spacing: win.gap
                                    AppIcon { app: row.ap }
                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
                                        Label { text: row.ap.name; elide: Text.ElideRight; Layout.fillWidth: true; font.weight: Font.Medium }
                                        Small { text: win.armed === "app:" + row.modelData ? qsTr("Click again to plug it back in") : win.stateLine(row.ap); Layout.fillWidth: true }
                                    }
                                    Toggle { app: row.ap }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- One app -------------------------------------------------------------------------------------------------
    component Cell: Label { elide: Text.ElideRight; Layout.fillWidth: true; Layout.minimumWidth: 0; horizontalAlignment: Text.AlignLeft }
    Component {
        id: appPage
        Page {
            id: one
            readonly property var ap: win.appOf(win.appId)
            readonly property var det: win.detailOf === win.appId ? win.detail : null
            RowLayout {
                Layout.fillWidth: true
                spacing: win.gap
                Btn { text: "‹ " + qsTr("Apps"); onClicked: win.page = "apps" }
                AppIcon { app: one.ap; implicitWidth: Math.round(48 * win.s) }
                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                    Title { text: one.ap.name || win.appId; Layout.fillWidth: true }
                    Small { text: win.stateLine(one.ap); Layout.fillWidth: true }
                }
                Toggle { app: one.ap; implicitWidth: Math.round(56 * win.s) }
            }
            Waiting { only: win.appId }
            Flow {
                Layout.fillWidth: true
                visible: !one.ap.asks && one.ap.id !== ""
                enabled: !win.paused
                spacing: Math.round(4 * win.s)
                Repeater {
                    model: [["online", qsTr("Plugged")], ["lan", qsTr("Local network only")], ["paused", qsTr("Unplugged")]]
                    ArmBtn {
                        required property var modelData
                        armed: win.armed === "mode:" + win.appId + modelData[0]
                        text: armed ? qsTr("Click again") : modelData[1]
                        accent: one.ap.mode === modelData[0] && !armed
                        onClicked: if (one.ap.mode !== modelData[0]) win.setMode(win.appId, modelData[0])
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: win.gap
                Tile { title: qsTr("Sent"); value: win.bytes(one.ap.up); note: win.since() }
                Tile { title: qsTr("Received"); value: win.bytes(one.ap.down); note: win.since() }
                Tile { title: qsTr("Connections"); value: String(one.ap.conns); note: win.since() }
                Tile { title: qsTr("Blocked attempts"); value: String(one.ap.blocked); note: win.since() }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: win.gap
                Card {
                    title: qsTr("Sent per day, last 7 days")
                    Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 3
                    Layout.preferredHeight: Math.round(210 * win.s); Layout.fillHeight: true
                    Canvas {
                        id: week
                        Layout.fillWidth: true; Layout.fillHeight: true
                        readonly property var days: one.det ? one.det.days : []
                        onDaysChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            const g = getContext("2d"); g.reset()
                            if (!days.length) return
                            const mx = Math.max(1, Math.max.apply(null, days.map(d => d[1]))) * 1.2, H = height - 20 * win.s
                            const slot = width / days.length, bw = Math.min(slot * 0.5, 56 * win.s)
                            g.font = Math.round(11 * win.s) + "px sans-serif"; g.textAlign = "center"
                            g.strokeStyle = win.tint(sp.text, 0.15); g.beginPath(); g.moveTo(0, H + 0.5); g.lineTo(width, H + 0.5); g.stroke()
                            days.forEach((d, i) => {
                                const h = d[1] / mx * H, x = i * slot + (slot - bw) / 2, r = Math.min(4 * win.s, h / 2)
                                if (h > 0) {
                                    g.fillStyle = win.series[0]
                                    g.beginPath(); g.moveTo(x, H); g.lineTo(x, H - h + r); g.arcTo(x, H - h, x + r, H - h, r)
                                    g.lineTo(x + bw - r, H - h); g.arcTo(x + bw, H - h, x + bw, H - h + r, r); g.lineTo(x + bw, H); g.fill()
                                }
                                g.fillStyle = sp.text; g.fillText(win.bytes(d[1]), x + bw / 2, H - h - 5)
                                g.fillStyle = win.tint(sp.text, 0.6)
                                g.fillText(i === days.length - 1 ? qsTr("Today") : new Date(d[0] * 1000).toLocaleDateString(Qt.locale(), "ddd"), x + bw / 2, height - 3)
                            })
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2; Layout.alignment: Qt.AlignTop
                    spacing: win.gap
                    Card {
                        title: qsTr("Category"); Layout.fillWidth: true
                        Flow {
                            Layout.fillWidth: true
                            spacing: Math.round(4 * win.s)
                            Repeater {
                                model: ["ai", "web", "office", "mail", "system", "games", "other"]
                                Btn { required property string modelData; text: win.catNames[modelData]; accent: one.ap.cat === modelData
                                      onClicked: if (!accent) win.act(["category", modelData, "add", win.appId]) }
                            }
                        }
                    }
                    Card {
                        title: qsTr("How it is recognised"); Layout.fillWidth: true
                        Body { text: qsTr("By the name the desktop starts it under. Commands started in a terminal count as the terminal.") }
                        Small { text: win.appId; Layout.fillWidth: true }
                    }
                }
            }
            Card {
                title: qsTr("Places it talks to")
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true; spacing: win.gap; opacity: 0.6
                    Cell { text: qsTr("Place"); Layout.preferredWidth: 3.4 }
                    Cell { text: qsTr("Address"); Layout.preferredWidth: 2 }
                    Cell { text: qsTr("Port"); Layout.preferredWidth: 0.8 }
                    Cell { text: qsTr("Sent"); Layout.preferredWidth: 1.2 }
                    Cell { text: qsTr("Received"); Layout.preferredWidth: 1.2 }
                    Cell { text: qsTr("Connections"); Layout.preferredWidth: 1.4 }
                    Cell { text: qsTr("Last"); Layout.preferredWidth: 1.2 }
                }
                Repeater {
                    model: one.det ? one.det.places : []
                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true; spacing: win.gap
                        Cell { text: modelData.host; font.weight: Font.Medium; Layout.preferredWidth: 3.4 }
                        Cell { text: modelData.ip + (modelData.ips > 1 ? " +" + (modelData.ips - 1) : ""); opacity: 0.75; Layout.preferredWidth: 2 }
                        Cell { text: modelData.port; opacity: 0.75; Layout.preferredWidth: 0.8 }
                        Cell { text: modelData.blocked ? qsTr("Blocked") : win.bytes(modelData.up); Layout.preferredWidth: 1.2 }
                        Cell { text: modelData.blocked ? "–" : win.bytes(modelData.down); opacity: 0.75; Layout.preferredWidth: 1.2 }
                        Cell { text: modelData.conns; opacity: 0.75; Layout.preferredWidth: 1.4 }
                        Cell { opacity: 0.75; Layout.preferredWidth: 1.2
                               text: { const d = new Date(modelData.last * 1000); return d.toDateString() === new Date().toDateString() ? Qt.formatTime(d, "HH:mm") : d.toLocaleDateString(Qt.locale(), "d MMM") } }
                    }
                }
                Small { visible: !!one.det && one.det.places.some(p => p.host.indexOf(" / ") > 0); Layout.fillWidth: true; wrapMode: Text.WordWrap
                        text: qsTr("Several names: these websites share one address, and PLUG can not tell which of them the app reached.") }
                Body { visible: !one.det || !one.det.places.length; opacity: 0.65; text: qsTr("None in this time.") }
            }
        }
    }

    // ---- Blocked: which app tried to go online, and where to (Markus 2026-12-26) ----------------------------------
    function when(t) {
        const d = new Date(t * 1000)
        return d.toDateString() === new Date().toDateString() ? Qt.formatTime(d, "HH:mm") : d.toLocaleDateString(Qt.locale(), "d MMM") + " " + Qt.formatTime(d, "HH:mm")
    }
    Component {
        id: blockedPage
        Page {
            id: bp
            readonly property var tried: win.st && win.st.tried ? win.st.tried : []
            RowLayout {
                Layout.fillWidth: true
                Title { text: qsTr("Blocked attempts") }
                Small { Layout.fillWidth: true; Layout.leftMargin: win.gap
                        text: bp.tried.length ? qsTr("%1 attempts by %2 apps").arg(bp.tried.reduce((n, a) => n + a.blocked, 0)).arg(bp.tried.length) : "" }
                Repeater {
                    model: [["today", qsTr("Today")], ["7d", qsTr("7 days")], ["30d", qsTr("30 days")]]
                    Btn { required property var modelData; text: modelData[1]; checked: win.range === modelData[0]
                          onClicked: { win.range = modelData[0]; win.refresh() } }
                }
            }
            Waiting {}
            Repeater {
                model: bp.tried.length
                Card {
                    id: tc
                    required property int index
                    readonly property var ap: bp.tried[index] || ({ id: "", name: "", state: "", blocked: 0, places: [] })
                    Layout.fillWidth: true
                    RowLayout {
                        Layout.fillWidth: true; spacing: win.gap
                        AppIcon { app: tc.ap }
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
                            Label { text: tc.ap.name; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                            Small { Layout.fillWidth: true; text: tc.ap.blocked === 1 ? qsTr("Tried once") : qsTr("Tried %1 times").arg(tc.ap.blocked) }
                        }
                        Tag { visible: tc.ap.state !== ""; text: tc.ap.state === "new" ? qsTr("Waits for you") : tc.ap.state === "lan" ? qsTr("Local network only")
                                    : tc.ap.state === "paused" ? qsTr("Unplugged") : qsTr("Plugged now"); strong: tc.ap.state === "new" }
                        Btn { visible: tc.ap.state !== ""; text: qsTr("Details"); onClicked: win.openApp(tc.ap.id) }
                    }
                    RowLayout {
                        visible: tc.ap.places.length > 0
                        Layout.fillWidth: true; spacing: win.gap; opacity: 0.6
                        Cell { text: qsTr("Wanted to reach"); Layout.preferredWidth: 4 }
                        Cell { text: qsTr("Address"); Layout.preferredWidth: 2.4 }
                        Cell { text: qsTr("Port"); Layout.preferredWidth: 0.8 }
                        Cell { text: qsTr("Attempts"); Layout.preferredWidth: 1 }
                        Cell { text: qsTr("Last"); Layout.preferredWidth: 1.3 }
                    }
                    Repeater {
                        model: tc.ap.places.slice(0, 8)
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true; spacing: win.gap
                            Cell { text: modelData.host === modelData.ip ? qsTr("name not known") : modelData.host; Layout.preferredWidth: 4
                                   font.weight: modelData.host === modelData.ip ? Font.Normal : Font.Medium; opacity: modelData.host === modelData.ip ? 0.55 : 1 }
                            Cell { text: modelData.ip + (modelData.ips > 1 ? " +" + (modelData.ips - 1) : ""); opacity: 0.75; Layout.preferredWidth: 2.4 }
                            Cell { text: modelData.port; opacity: 0.75; Layout.preferredWidth: 0.8 }
                            Cell { text: modelData.conns; opacity: 0.75; Layout.preferredWidth: 1 }
                            Cell { text: win.when(modelData.last); opacity: 0.75; Layout.preferredWidth: 1.3 }
                        }
                    }
                    Small { visible: tc.ap.places.length > 8; text: qsTr("and %1 more places").arg(tc.ap.places.length - 8) }
                }
            }
            Card {
                visible: !bp.tried.length
                Layout.fillWidth: true
                Body { text: qsTr("No app was blocked in this time.") }
            }
            Small { Layout.fillWidth: true; wrapMode: Text.WordWrap
                    text: qsTr("PLUG sees where an app wants to go, not what it wanted to send. An unplugged app can still look up a website's address, but it cannot connect. Kept for 30 days, on this computer only.") }
        }
    }

    // ---- Devices: the desktop's own switches ---------------------------------------------------------------------
    Component {
        id: devicesPage
        Page {
            Title { text: qsTr("Devices"); Layout.fillWidth: true }
            Card {
                Layout.fillWidth: true
                Repeater {
                    model: win.st ? (win.st.categories.find(c => c.devices) || { items: [] }).items : []
                    RowLayout {
                        id: dv
                        required property var modelData
                        Layout.fillWidth: true; spacing: win.gap
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
                            Label { text: dv.modelData.name; font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                            Small {
                                Layout.fillWidth: true
                                readonly property var i: dv.modelData
                                text: ({ "no-adapter": qsTr("This computer has no Bluetooth adapter"), off: qsTr("Off"), connected: qsTr("Connected over Bluetooth"),
                                         "not-connected": qsTr("Not connected"), listening: i.on ? qsTr("Listening – an app is using it") : qsTr("Muted"),
                                         quiet: i.on ? qsTr("On, no app is using it") : qsTr("Muted"),
                                         on: i.n ? qsTr("On · %1 connected").arg(i.n) : qsTr("On, nothing connected") })[i.note] || ""
                            }
                        }
                        Switch { checked: dv.modelData.on; enabled: dv.modelData.switchable !== false
                                 onClicked: win.act(["device", dv.modelData.id, checked ? "on" : "off"]) }
                    }
                }
                Body { opacity: 0.65; text: qsTr("These are the desktop's own switches for Bluetooth and the microphone.") }
            }
        }
    }

    // ---- Settings ------------------------------------------------------------------------------------------------
    Component {
        id: settingsPage
        Page {
            Title { text: qsTr("Settings"); Layout.fillWidth: true }
            Card {
                title: win.off ? qsTr("PLUG is off") : qsTr("PLUG is on"); Layout.fillWidth: true
                Body { text: win.off ? qsTr("Every app is online and nothing is counted.")
                                     : qsTr("Switched off, every app is online again and nothing is counted. Your choices stay saved.") }
                Btn { text: win.off ? qsTr("Switch PLUG on") : qsTr("Switch PLUG off"); accent: win.off; onClicked: win.act([win.off ? "on" : "off"]) }
            }
            Card {
                title: qsTr("When PLUG asks for the password"); Layout.fillWidth: true
                Body { text: qsTr("Unplugging is one click. Plugging back in takes two clicks: the button turns red, the second click does it. An app that was never allowed before needs the administrator password, and so does switching PLUG on or off.") }
            }
            Card {
                title: qsTr("What PLUG can not do"); Layout.fillWidth: true
                Body { text: qsTr("PLUG keeps normal apps in check. It is not protection against malware: a program that wants to cheat can start itself under another name.") }
                Body { text: qsTr("The system itself (updates, time, name lookups), containers and most background services stay online, also when everything is unplugged.") }
                Body { text: qsTr("What was counted is kept on this computer for 30 days, then deleted.") }
            }
        }
    }
}
