// PLUG – "Pause Lovely Uplinks Globally" – the window (Markus 2026-12-23). The header with the mark, the
// name and the tagline sits on every page. Pages on the left; Overview and one app are built, the others follow.
// Colours only from the desktop palette (SystemPalette). Reading: `app-plug status --json` (no password).
// Every change: `app-plug …`, which asks for the admin password through polkit every time.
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
    property string page: "overview"         // overview | app | traffic | places | rules | categories | devices | settings
    property string appId: "ollama"
    property string range: "today"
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
        call(["app-plug", "status", "--json", "--range", range], (code, text) => {
            try { st = JSON.parse(text) } catch (e) { msg = "⚠ " + text.trim().split("\n").pop() }
        })
    }
    function act(args) { call(["app-plug"].concat(args), (code, text) => { msg = code ? "⚠ " + text.trim().split("\n").pop() : ""; refresh() }) }
    Component.onCompleted: refresh()
    Timer { interval: 2000; running: true; repeat: true; onTriggered: win.refresh() }

    function bytes(v) {
        if (v === undefined || v === null || isNaN(v)) return "–"
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0
        while (v >= 1000 && i < u.length - 1) { v /= 1000; i++ }
        return ((v >= 100 || i === 0) ? Math.round(v) : v.toFixed(1)) + " " + u[i]
    }
    readonly property var allApps: st ? st.categories.filter(c => c.apps).reduce((l, c) => l.concat(c.apps.map(a => Object.assign({ cat: c.name }, a))), []) : []
    readonly property var curApp: allApps.find(a => a.id === appId) || null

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
                mode: win.st && win.st.paused ? "unplugged" : "ripping"
                accent: win.st && win.st.paused ? win.tint(sp.text, 0.6) : sp.highlight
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
                text: win.st ? "↑ " + win.bytes(win.st.rate.up) + "/s   ↓ " + win.bytes(win.st.rate.down) + "/s" : ""
                opacity: 0.75
            }
            Btn {
                accent: !!(win.st && win.st.paused)
                text: win.st && win.st.paused ? qsTr("Plug everything back in") : qsTr("Pause everything")
                onClicked: win.act(["all", win.st && win.st.paused ? "resume" : "pause"])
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
                    model: [["overview", qsTr("Overview")], ["app", qsTr("Apps")], ["traffic", qsTr("Traffic")],
                            ["places", qsTr("Places")], ["rules", qsTr("Rules and schedules")],
                            ["categories", qsTr("Categories")], ["devices", qsTr("Devices")], ["settings", qsTr("Settings")]]
                    ItemDelegate {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData[1]
                        highlighted: win.page === modelData[0]
                        onClicked: win.page = modelData[0]
                        topPadding: Math.round(8 * win.s); bottomPadding: topPadding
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
                Rectangle {                                         // which engine runs (tracks A and B)
                    Layout.fillWidth: true
                    implicitHeight: eng.implicitHeight + win.gap
                    radius: win.cardRadius
                    color: win.tint(sp.text, 0.06); border.width: 1; border.color: win.tint(sp.text, 0.10)
                    ColumnLayout {
                        id: eng
                        anchors.fill: parent; anchors.margins: win.gap / 2
                        spacing: 2
                        Label { text: qsTr("Engine"); opacity: 0.65; font.pixelSize: Math.round(win.font.pixelSize * 0.85) }
                        Label { text: win.st && win.st.engine === "opensnitch" ? qsTr("OpenSnitch engine") : qsTr("PLUG engine (test)"); font.weight: Font.DemiBold }
                    }
                }
            }

            // the page
            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                sourceComponent: win.page === "overview" ? overview : win.page === "app" ? appPage : later
            }
        }
        Label { visible: win.msg !== ""; text: win.msg; Layout.fillWidth: true; wrapMode: Text.WordWrap }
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
            Label { visible: parent.parent.title !== ""; text: parent.parent.title; font.weight: Font.DemiBold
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
        Image { anchors.fill: parent; visible: !!(parent.app && parent.app.iconPath)
                source: parent.app && parent.app.iconPath ? "file://" + parent.app.iconPath : ""; fillMode: Image.PreserveAspectFit }
        Rectangle {                                              // no icon: the first letter on a soft tile
            anchors.fill: parent
            visible: !(parent.app && parent.app.iconPath)
            radius: width * 0.24
            color: win.tint(sp.text, 0.14)
            Label { anchors.centerIn: parent; text: parent.parent.app ? parent.parent.app.name[0] : ""; font.weight: Font.Bold }
        }
    }
    component Toggle: Button {                                   // the guitar switch of one app
        id: tg
        property bool on: false
        padding: Math.round(4 * win.s)
        implicitWidth: Math.round(40 * win.s); implicitHeight: implicitWidth
        background: Rectangle {
            radius: width / 2 * Math.max(0.35, win.look ? win.round : 1)
            color: tg.on ? win.tint(sp.highlight, tg.down ? 0.5 : 0.22) : win.tint(sp.text, tg.hovered ? 0.12 : 0.06)
            border.width: 1
            border.color: tg.on ? sp.highlight : win.tint(sp.text, 0.3)
        }
        contentItem: PlugMark { small: true; mode: tg.on ? "plugged" : "unplugged"
                                accent: tg.on ? sp.highlight : win.tint(sp.text, 0.6); ink: sp.text; ground: sp.window }
    }

    // ---- Overview ------------------------------------------------------------------------------------------
    Component {
        id: overview
        ColumnLayout {
            spacing: win.gap
            RowLayout {
                Layout.fillWidth: true
                Label { text: qsTr("Overview"); font.pixelSize: Math.round(win.font.pixelSize * 1.7); font.weight: Font.DemiBold; Layout.fillWidth: true }
                Repeater {
                    model: [["today", qsTr("Today")], ["7d", qsTr("7 days")], ["30d", qsTr("30 days")]]
                    Btn { required property var modelData; text: modelData[1]; checked: win.range === modelData[0]
                          onClicked: { win.range = modelData[0]; win.refresh() } }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: win.gap
                Tile { title: qsTr("Sent today"); value: win.st ? win.bytes(win.st.totals.up) : "–"; note: qsTr("What left this computer") }
                Tile { title: qsTr("Received today"); value: win.st ? win.bytes(win.st.totals.down) : "–"; note: qsTr("Mostly updates and models") }
                Tile { title: qsTr("Apps online"); value: win.st ? qsTr("%1 of %2").arg(win.allApps.filter(a => a.on).length).arg(win.allApps.length) : "–"
                       note: win.st && win.st.waiting.length ? qsTr("%n waiting for you", "", win.st.waiting.length) : "" }
                Tile { title: qsTr("Blocked attempts"); value: win.st ? String(win.st.totals.blocked) : "–"; note: qsTr("Since midnight") }
            }
            Card {
                title: qsTr("Sent per hour, by app")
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
                            Label { text: modelData.name; opacity: 0.85 }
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
                                  + chart.ser.map(s => s.name + " " + win.bytes(s.values[h])).join(" · ")
                        }
                        onExited: { chart.hover = -1; tip.text = qsTr("Point at an hour to see its values") }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: win.gap
                Card {
                    title: qsTr("Top senders today")
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 3
                    Repeater {
                        model: win.allApps.slice().sort((x, y) => y.up - x.up).slice(0, 5)
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: win.gap
                            AppIcon { app: modelData }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
                                Label { text: modelData.name; font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                                Label { text: modelData.cat; opacity: 0.65; font.pixelSize: Math.round(win.font.pixelSize * 0.88) }
                            }
                            Label { text: "↑ " + win.bytes(modelData.up); Layout.preferredWidth: Math.round(80 * win.s) }
                            Label { text: "↓ " + win.bytes(modelData.down); opacity: 0.7; Layout.preferredWidth: Math.round(80 * win.s) }
                            Toggle { on: modelData.on; onClicked: win.act(["app", modelData.id, modelData.on ? "unplug" : "plug"]) }
                            Btn { text: qsTr("Details"); onClicked: { win.appId = modelData.id; win.page = "app" } }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
                Card {
                    title: qsTr("New connections")
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 2
                    Repeater {
                        model: win.st ? win.st.feed : []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: win.gap
                            Label { text: modelData.time; opacity: 0.65; font.features: { "tnum": 1 } }
                            Label { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.StyledText
                                    text: "<b>" + modelData.app + "</b> → " + modelData.host }
                            Tag { text: modelData.result === "waiting" ? qsTr("Waiting") : modelData.result === "blocked" ? qsTr("Blocked") : qsTr("Allowed")
                                  strong: modelData.result === "waiting" }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }

    // ---- One app -------------------------------------------------------------------------------------------------
    Component {
        id: appPage
        RowLayout {
            spacing: win.gap
            readonly property var ap: win.curApp
            readonly property var det: win.st && win.st.details ? win.st.details[win.appId] : null
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: win.gap
                RowLayout {
                    Layout.fillWidth: true
                    spacing: win.gap
                    AppIcon { app: ap; implicitWidth: Math.round(48 * win.s) }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Label { text: ap ? ap.name : ""; font.pixelSize: Math.round(win.font.pixelSize * 1.7); font.weight: Font.DemiBold }
                        Label { text: det ? det.where : ""; opacity: 0.65; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    Toggle { on: !!(ap && ap.on); implicitWidth: Math.round(56 * win.s)
                             onClicked: win.act(["app", win.appId, ap.on ? "unplug" : "plug"]) }
                }
                RowLayout {
                    spacing: Math.round(4 * win.s)
                    Repeater {
                        model: [["online", qsTr("Online")], ["lan", qsTr("Local network only")], ["ask", qsTr("Ask each time")], ["paused", qsTr("Paused")]]
                        Btn { required property var modelData; text: modelData[1]
                              checked: det && det.mode === modelData[0]
                              onClicked: win.act(["app", win.appId, "mode", modelData[0]]) }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: win.gap
                    Tile { title: qsTr("Sent today"); value: ap ? win.bytes(ap.up) : "–" }
                    Tile { title: qsTr("Received today"); value: ap ? win.bytes(ap.down) : "–" }
                    Tile { title: qsTr("Connections"); value: det ? String(det.connections) : "–" }
                    Tile { title: qsTr("Blocked"); value: det ? String(det.blocked) : "–" }
                }
                Card {
                    title: qsTr("Sent per day, last 7 days")
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(200 * win.s)
                    Canvas {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        readonly property var days: det ? det.days : []
                        onDaysChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const g = getContext("2d"); g.reset()
                            if (!days.length) return
                            const mx = Math.max.apply(null, days.map(d => d.up)) * 1.15, H = height - 20 * win.s
                            const slot = width / days.length, bw = Math.min(slot * 0.5, 56 * win.s)
                            g.font = Math.round(11 * win.s) + "px sans-serif"; g.textAlign = "center"
                            g.strokeStyle = win.tint(sp.text, 0.15); g.beginPath(); g.moveTo(0, H + 0.5); g.lineTo(width, H + 0.5); g.stroke()
                            days.forEach((d, i) => {
                                const h = d.up / mx * H, x = i * slot + (slot - bw) / 2, r = Math.min(4 * win.s, h / 2)
                                g.fillStyle = win.series[0]
                                g.beginPath(); g.moveTo(x, H); g.lineTo(x, H - h + r); g.arcTo(x, H - h, x + r, H - h, r)
                                g.lineTo(x + bw - r, H - h); g.arcTo(x + bw, H - h, x + bw, H - h + r, r); g.lineTo(x + bw, H); g.fill()
                                g.fillStyle = sp.text; g.fillText(win.bytes(d.up), x + bw / 2, H - h - 5)
                                g.fillStyle = win.tint(sp.text, 0.6); g.fillText(d.day, x + bw / 2, height - 3)
                            })
                        }
                    }
                }
                Card {
                    title: qsTr("Places it talks to")
                    Layout.fillWidth: true; Layout.fillHeight: true
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: win.gap
                        opacity: 0.6
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Place"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2.7 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Address, country"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2.6 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Port"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 0.9 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Sent"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1.6 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Received"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1.6 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Connections"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1.8 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Last"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1 }
                        Label { font.pixelSize: Math.round(win.font.pixelSize * 0.82); elide: Text.ElideRight; text: qsTr("Rule"); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2.1 }
                    }
                    Repeater {
                        model: det ? det.places : []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: win.gap
                            Label { elide: Text.ElideRight; text: modelData.host; font.weight: Font.Medium; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2.7 }
                            Label { elide: Text.ElideRight; text: modelData.address; opacity: 0.75; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2.6 }
                            Label { elide: Text.ElideRight; text: modelData.port; opacity: 0.75; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 0.9 }
                            Label { elide: Text.ElideRight; text: modelData.local ? "–" : win.bytes(modelData.up); Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1.6 }
                            Label { elide: Text.ElideRight; text: modelData.local ? "–" : win.bytes(modelData.down); opacity: 0.75; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1.6 }
                            Label { elide: Text.ElideRight; text: modelData.count; opacity: 0.75; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1.8 }
                            Label { elide: Text.ElideRight; text: modelData.last; opacity: 0.75; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1 }
                            Btn { text: modelData.rule === "block" ? qsTr("Blocked") : modelData.rule === "always" ? qsTr("Always") : qsTr("Allowed")
                                  Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 2.1 }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
            ColumnLayout {
                Layout.preferredWidth: Math.round(300 * win.s)
                Layout.maximumWidth: Math.round(300 * win.s)
                Layout.fillHeight: true
                spacing: win.gap
                Card {
                    title: qsTr("Schedule"); Layout.fillWidth: true
                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.8
                            text: qsTr("Online only while you use it, or at set times: for example model updates on Sunday evening.") }
                    Btn { text: qsTr("Add a time window"); Layout.fillWidth: true }
                }
                Card {
                    title: qsTr("Category"); Layout.fillWidth: true
                    Label { text: ap ? ap.cat : ""; opacity: 0.8 }
                    Btn { text: qsTr("Change category"); Layout.fillWidth: true }
                }
                Card {
                    title: qsTr("How it is recognised"); Layout.fillWidth: true
                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.8
                            text: qsTr("By its program file and checksum. If an update changes the file, PLUG asks again before it goes online.") }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }

    Component {
        id: later
        Label { text: qsTr("This page comes next."); opacity: 0.6; verticalAlignment: Text.AlignTop }
    }
}
