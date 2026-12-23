// SLIDE (the Bootc Image Switcher, renamed for people 2026-12-22: "Switch Lovely Images Directly and
// Easily"; its ids stay) – main window. Colours only from the desktop palette (SystemPalette).
// Reading: `backend` (no password). Every change: `pkexec helper <verb>` (password every time).
import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 470
    height: 780
    minimumWidth: 380
    minimumHeight: 440
    visible: true
    title: qsTr("SLIDE")

    SystemPalette { id: sp; colorGroup: SystemPalette.Active }

    // --- size ---------------------------------------------------------------------------
    // Everything grows with the window (Markus 2026-12-20: on the half screen it was small with
    // a lot of empty space). Starts from the desktop's own font, so KDE's font setting still rules;
    // ×1.15 at the smallest, up to ×1.6 on a big window.
    // Compact (Markus 2026-12-22: "shrink all the functions … and lose empty space"): from the
    // desktop's font up to ×1.35 on a big window, smaller margins and gaps.
    readonly property real s: Math.max(1.0, Math.min(1.35, Math.min(width / 620, height / 900)))
    readonly property int m: Math.round(12 * s)                      // side margin
    readonly property int gap: Math.round(8 * s)                     // space between blocks
    readonly property int iconPx: Math.round(16 * s)                 // button icons
    font.pixelSize: Math.round(Qt.application.font.pixelSize * s)

    // --- data ---------------------------------------------------------------------------
    property var st: null              // backend status
    property var tags: null            // backend tags for the chosen system
    property string busy: ""           // what is running now ("" = nothing)
    property string log: ""
    property string msg: ""
    property string pickImage: ""
    property string pickChannel: ""
    property int pickVersion: 0        // 0 = latest on the channel, else versions[i-1]
    readonly property var running: st ? st.deployments.find(d => d.booted) : null
    readonly property var next: st ? st.deployments.find(d => d.staged) : null
    readonly property var upd: st && st.update ? st.update : null
    // The desktop's look, if the build's config points to it ([look]); null = the style's own.
    readonly property var look: st && st.look ? st.look : null
    readonly property real round: look ? look.roundness / 100 : 0
    // corners of the cards: with a look from the roundness (like Avola's panels), else a soft fixed one
    readonly property int cardRadius: Math.round((look ? 4 + 14 * round : 8) * s)
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    property var jobs: ({})            // id -> callback(code, text)
    // Progress of a download (bootc --progress-fd, passed on by `helper` as "@@progress {json}")
    property var prog: null            // { fraction (0..1 or -1), text }
    property var progSamples: []       // [{t, b}] for the speed over the last ~20 s
    property string outBuf: ""
    property bool longJob: false       // update or switch: show the progress bar
    function fmtBytes(b) {
        return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB"
             : Math.round(b / 1e3) + " kB"
    }
    function fmtLeft(sec) {
        if (!isFinite(sec) || sec <= 0) return ""
        if (sec < 60) return qsTr("less than a minute left")
        if (sec < 3600) return qsTr("about %1 min left").arg(Math.round(sec / 60))
        return qsTr("about %1 h %2 min left").arg(Math.floor(sec / 3600)).arg(Math.round(sec % 3600 / 60))
    }
    // Unpacking after the download (Markus 2026-12-22): bootc only says "step 0 of 1" until it is done,
    // so the bar is an estimate – from the downloaded size and how long unpacking took per GB on this
    // computer the last times (remembered below); it stops at 95 % until bootc reports the end.
    Settings {
        id: learned
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/bootc-image-switcher-unpack.ini"
        property real secPerGB: 45
    }
    property real dlBytes: 0           // the size of the download (bootc's bytesTotal)
    property real unpackStart: 0       // ms, 0 = not unpacking
    property string unpackWhat: ""
    function unpackTick() {
        if (!unpackStart) return
        const gb = Math.max(0.2, dlBytes / 1e9)
        const expected = learned.secPerGB * gb
        const el = (Date.now() - unpackStart) / 1000
        const left = expected - el
        prog = { fraction: Math.min(0.95, el / expected),
                 text: unpackWhat + " · " + (left > 5 ? qsTr("%1 (estimated)").arg(fmtLeft(left))
                                                      : qsTr("almost done (estimated)")) }
    }
    Timer { interval: 500; repeat: true; running: win.unpackStart > 0; onTriggered: win.unpackTick() }
    function startUnpack(what) {
        if (!unpackStart) unpackStart = Date.now()
        unpackWhat = qsTr("Unpacking into the system")
        unpackTick()
    }
    function endUnpack(ok) {
        if (ok && unpackStart && dlBytes > 1e8) {          // learn: half the old value, half this run
            const sec = (Date.now() - unpackStart) / 1000
            learned.secPerGB = Math.max(5, Math.min(600, learned.secPerGB * 0.5 + 0.5 * sec / (dlBytes / 1e9)))
        }
        unpackStart = 0
    }
    function onProgress(ev) {
        const now = Date.now()
        const what = ev.task === "pulling" || /pull|fetch|download/i.test(ev.description || "")
                     ? qsTr("Downloading") : (ev.description || qsTr("Working"))
        if (!(ev.bytesTotal > 0) && dlBytes > 0
            && (ev.task === "staging" || (ev.stepsTotal > 0 && (ev.steps || 0) < ev.stepsTotal) || ev.stepsTotal <= 1)) {
            startUnpack()                                    // after the download: an estimate
        } else if (ev.task === "staging" && !(ev.bytesTotal > 0)) {   // no download before: no numbers
            prog = { fraction: -1, text: ev.description || qsTr("Installing for the next start") }
        } else if (ev.bytesTotal > 0) {
            dlBytes = ev.bytesTotal
            const b = ev.bytes || 0
            progSamples = progSamples.concat([{ t: now, b: b }]).filter(x => now - x.t < 20000)
            const first = progSamples[0]
            const rate = now > first.t + 2000 ? (b - first.b) / ((now - first.t) / 1000) : 0
            const left = rate > 0 ? fmtLeft((ev.bytesTotal - b) / rate) : qsTr("estimating time …")
            prog = { fraction: Math.min(1, b / ev.bytesTotal),
                     text: what + " · " + qsTr("%1 of %2").arg(fmtBytes(b)).arg(fmtBytes(ev.bytesTotal))
                           + (left ? " · " + left : "") }
        } else if (ev.stepsTotal > 0) {
            prog = { fraction: Math.min(1, (ev.steps || 0) / ev.stepsTotal),
                     text: what + " · " + qsTr("step %1 of %2").arg((ev.steps || 0)).arg(ev.stepsTotal) }
        }
    }

    function call(argv, done) {
        const id = runner.run(argv)
        jobs[id] = done
    }
    Connections {
        target: runner
        function onOutput(id, text) {
            if (!(jobs[id] && jobs[id].live)) return
            const lines = (win.outBuf + text).split("\n")
            win.outBuf = lines.pop()                        // keep a half line for the next chunk
            for (const l of lines) {
                if (l.startsWith("@@progress ")) {
                    try { win.onProgress(JSON.parse(l.slice(11))) } catch (e) {}
                } else {
                    win.log += l + "\n"
                }
            }
        }
        function onFinished(id, code, text) {
            const f = jobs[id]; delete jobs[id]
            if (f) f(code, text)
        }
    }

    function parse(text) { try { return JSON.parse(text) } catch (e) { return { error: text } } }

    function refresh() {
        call([runner.libexec + "/backend", "status"], function (code, text) {
            const s = parse(text)
            if (s.error) { msg = qsTr("Could not read the system images: %1").arg(s.error); return }
            st = s
            if (!pickImage) {
                const own = running && s.images.some(i => i.id === running.image)
                pickImage = own ? running.image : (s.images.length ? s.images[0].id : "")
                pickChannel = running && running.tag && s.channels.indexOf(running.tag) >= 0
                              ? running.tag : (s.channels.length ? s.channels[s.channels.length - 1] : "")
                loadTags()
            }
        })
    }
    function loadTags() {
        tags = null
        if (!pickImage) return
        call([runner.libexec + "/backend", "tags", pickImage], function (code, text) {
            const t = parse(text)
            tags = t.error ? { error: t.error, channels: [], versions: [] } : t
            pickVersion = 0
        })
    }
    function check() {
        busy = qsTr("Checking for updates …")
        call([runner.libexec + "/backend", "check", "0"], function (code, text) {
            busy = ""
            const r = parse(text)
            msg = r.error ? qsTr("Check failed: %1").arg(r.error)
                : r.ready ? (r.remoteVersion ? qsTr("%1 is available.").arg(r.remoteVersion)
                                             : qsTr("A newer image is available."))
                : qsTr("You are up to date.")
            refresh()
        })
    }
    // Look by itself when the window opens and every 30 minutes while it is open (Markus
    // 2026-12-19: a finished build didn't show up – the last check was hours old). Quiet: the
    // banner shows a newer image; nothing is said when there is none.
    function quietCheck(maxAge) {
        if (busy) return
        call([runner.libexec + "/backend", "check", String(maxAge)], function (code, text) { refresh() })
    }
    Timer { interval: 30 * 60 * 1000; running: true; repeat: true; onTriggered: win.quietCheck(0) }
    // A change: shows the exact command, asks for the password (pkexec), shows the output.
    function change(what, args, after) {
        if (busy) return
        busy = what
        prog = null; progSamples = []; outBuf = ""; dlBytes = 0; unpackStart = 0
        longJob = args[0] === "upgrade" || args[0] === "switch"
        const argv = ["pkexec", runner.libexec + "/helper"].concat(args)
        log += "\n$ " + argv.slice(1).join(" ") + "\n"
        const done = function (code, text) {
            busy = ""
            endUnpack(code === 0)
            prog = null; progSamples = []; longJob = false
            if (outBuf && !outBuf.startsWith("@@progress ")) log += outBuf + "\n"
            outBuf = ""
            msg = code === 0 ? qsTr("%1 – done.").arg(what)
                : code === 126 || code === 127 ? qsTr("Cancelled – no password given.")
                : qsTr("%1 – failed. See the output below.").arg(what)
            if (code !== 0) showLog = true
            refresh()
            if (code === 0 && after) after()
        }
        done.live = true
        call(argv, done)
    }
    property bool showLog: false

    Component.onCompleted: { refresh(); quietCheck(300) }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: if (!win.busy) win.refresh() }

    // --- view ---------------------------------------------------------------------------
    ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        ScrollBar.vertical.policy: ScrollBar.vertical.size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: win.gap

            Item { Layout.preferredHeight: win.gap / 2 }

            // Header: SLIDE's mark and name across the whole width (Markus 2026-12-22): the name and the
            // tagline are fitted to the width, the mark is as high as both lines together
            RowLayout {
                id: brand
                Layout.leftMargin: win.m; Layout.rightMargin: win.m
                Layout.fillWidth: true
                spacing: Math.round(12 * win.s)
                SlideLogo {
                    Layout.preferredWidth: brandText.height
                    Layout.preferredHeight: brandText.height
                }
                ColumnLayout {
                    id: brandText
                    spacing: 0
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: "SLIDE"
                        color: sp.highlight
                        font.pixelSize: Math.round(win.font.pixelSize * 3.6)
                        font.weight: Font.DemiBold
                        font.letterSpacing: Math.round(win.font.pixelSize * 0.9)
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: win.font.pixelSize
                    }
                    Label {
                        Layout.fillWidth: true
                        // the five initials in the highlight colour, like PULSE's
                        function word(w) { return w === "and" ? w : "<font color='" + sp.highlight + "'><b>" + w[0] + "</b></font>" + w.slice(1); }
                        textFormat: Text.StyledText
                        text: ["Switch", "Lovely", "Images", "Directly", "and", "Easily"].map(word).join(" ")
                        font.pixelSize: Math.round(win.font.pixelSize * 1.62)
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: Math.round(win.font.pixelSize * 0.8)
                    }
                }
            }
            Label {
                Layout.leftMargin: win.m; Layout.rightMargin: win.m
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: (!win.st ? qsTr("Reading …")
                    : win.running ? qsTr("Running %1").arg(win.running.version || "?")
                                    + (win.running.tag ? " · " + win.running.tag : "")
                                    + (win.running.locked ? " · " + qsTr("locked") : "")
                    : qsTr("No running image found"))
                opacity: 0.85
            }
            Label {
                Layout.leftMargin: win.m; Layout.rightMargin: win.m
                Layout.topMargin: -win.gap + 2
                text: qsTr("Every change asks for your password.")
                opacity: 0.6
                font.pixelSize: win.font.pixelSize * 0.85
            }

            // Banner: a newer image is waiting / available
            Frame {
                Layout.fillWidth: true; Layout.leftMargin: win.m; Layout.rightMargin: win.m
                visible: !!win.st && (!!win.next || (!!win.upd && win.upd.ready))
                padding: Math.round(9 * win.s)
                background: Rectangle {
                    radius: win.cardRadius
                    color: win.tint(sp.highlight, 0.15)
                    border.color: sp.highlight
                }
                ColumnLayout {
                    anchors.fill: parent
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        font.weight: Font.DemiBold
                        text: win.next ? qsTr("%1 is installed and starts next time.").arg(win.next.version)
                            : win.running && win.running.locked
                              ? qsTr("A newer image is ready. This one is locked – unlock and try the new one?")
                              : (win.upd && win.upd.remoteVersion ? qsTr("%1 is ready to download.").arg(win.upd.remoteVersion)
                                 : qsTr("A newer image is ready."))
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * win.s)
                        Btn {
                            visible: !win.next
                            enabled: !win.busy
                            text: win.running && win.running.locked ? qsTr("Unlock and install for next start")
                                                                     : qsTr("Install for next start")
                            icon.name: "system-software-update"
                            onClicked: win.running && win.running.locked
                                ? win.change(qsTr("Unlock"), ["unlock"],
                                             () => win.change(qsTr("Update"), ["upgrade"]))
                                : win.change(qsTr("Update"), ["upgrade"])
                        }
                        Btn {
                            visible: !!win.next
                            enabled: !win.busy
                            text: qsTr("Don't install it")
                            icon.name: "edit-delete"
                            onClicked: win.change(qsTr("Drop the waiting image"), ["remove", win.next.checksum])
                        }
                        Item { Layout.fillWidth: true; visible: !!win.next }
                        // Restart now (Markus 2026-12-22): only while a new image is staged; click twice,
                        // like the Avola menu's power buttons – a restart closes every app. No password:
                        // a restart by the logged-in user changes nothing on the system.
                        Btn {
                            id: restartBtn
                            property bool armed: false
                            visible: !!win.next
                            enabled: !win.busy
                            accent: armed
                            text: armed ? qsTr("Click again to restart") : qsTr("Restart now")
                            icon.name: "system-reboot"
                            onClicked: {
                                if (!armed) { armed = true; disarm.restart(); return }
                                armed = false
                                const argv = (win.st && win.st.reboot && win.st.reboot.length) ? win.st.reboot : ["systemctl", "reboot"]
                                win.msg = qsTr("Restarting …")
                                win.call(argv, (code, text) => { if (code !== 0) { win.msg = qsTr("Restart failed: %1").arg((text || "").trim()); } })
                            }
                            Timer { id: disarm; interval: 4000; onTriggered: restartBtn.armed = false }
                        }
                    }
                }
            }

            // Image cards
            Repeater {
                model: win.st ? win.st.deployments : []
                delegate: ImageCard {
                    Layout.fillWidth: true; Layout.leftMargin: win.m; Layout.rightMargin: win.m
                    d: modelData
                    pinning: win.st.pinning
                    busy: win.busy !== ""
                    onAct: (what, args) => win.change(what, args)
                }
            }

            // Check / update
            RowLayout {
                Layout.leftMargin: win.m; Layout.rightMargin: win.m
                spacing: Math.round(8 * win.s)
                Btn {
                    text: qsTr("Check for updates")
                    icon.name: "view-refresh"
                    enabled: !win.busy
                    onClicked: win.check()
                }
                Btn {
                    text: qsTr("Update now")
                    icon.name: "system-software-update"
                    enabled: !win.busy && !(win.running && win.running.locked)
                    onClicked: win.change(qsTr("Update"), ["upgrade"])
                }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    opacity: 0.65
                    text: win.upd && win.upd.checked
                          ? qsTr("checked %1").arg(new Date(win.upd.checked * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat))
                          : ""
                }
            }

            // Switch image
            Frame {
                Layout.fillWidth: true; Layout.leftMargin: win.m; Layout.rightMargin: win.m
                padding: Math.round(9 * win.s)
                background: Rectangle {
                    radius: win.cardRadius
                    color: win.look ? win.tint(sp.text, 0.06) : sp.base
                    border.color: win.look ? win.tint(sp.text, 0.10) : sp.mid
                }
                GridLayout {
                    anchors.fill: parent
                    columns: 2
                    columnSpacing: Math.round(10 * win.s)
                    rowSpacing: Math.round(6 * win.s)

                    Label {
                        Layout.columnSpan: 2
                        text: qsTr("Switch image")
                        font.pixelSize: win.font.pixelSize * 1.05
                        font.weight: Font.DemiBold
                    }
                    Label {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        text: win.st ? qsTr("Your images on %1").arg(win.st.registry || "?") : ""
                    }

                    Label { text: qsTr("System") }
                    Choice {
                        id: sysBox
                        Layout.fillWidth: true
                        model: win.st ? win.st.images : []
                        textRole: "name"
                        valueRole: "id"
                        currentIndex: win.st ? win.st.images.findIndex(i => i.id === win.pickImage) : -1
                        onActivated: { win.pickImage = currentValue; win.loadTags() }
                    }

                    Label { text: qsTr("Channel") }
                    RowLayout {
                        spacing: Math.round(6 * win.s)
                        Repeater {
                            model: win.st ? win.st.channels : []
                            delegate: Btn {
                                text: modelData
                                flat: modelData !== win.pickChannel
                                highlighted: !win.look && modelData === win.pickChannel
                                accent: modelData === win.pickChannel
                                enabled: !win.tags || win.tags.error || win.tags.channels.indexOf(modelData) >= 0
                                onClicked: { win.pickChannel = modelData; win.pickVersion = 0 }
                            }
                        }
                    }

                    Label { text: qsTr("Version") }
                    Choice {
                        Layout.fillWidth: true
                        model: [qsTr("latest on %1").arg(win.pickChannel || "…")]
                               .concat(win.tags ? win.tags.versions : [])
                        currentIndex: win.pickVersion
                        onActivated: win.pickVersion = currentIndex
                    }

                    Label {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        visible: !!win.tags && !!win.tags.error
                        text: win.tags && win.tags.error ? qsTr("Could not read the versions: %1").arg(win.tags.error) : ""
                    }
                    Item { Layout.preferredWidth: 1 }
                    Btn {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("Switch at next start")
                        icon.name: "go-next"
                        enabled: !win.busy && !!win.pickImage && !!win.pickChannel
                                 && !(win.running && win.running.locked)
                        onClicked: win.change(qsTr("Switch"), ["switch", win.pickImage,
                            win.pickVersion === 0 ? win.pickChannel : win.tags.versions[win.pickVersion - 1]])
                    }
                    Label {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        font.pixelSize: win.font.pixelSize * 0.9
                        text: qsTr("Only images with the same base are listed. The signature is checked before switching.")
                    }
                }
            }

            // Status line + command output
            RowLayout {
                Layout.leftMargin: win.m; Layout.rightMargin: win.m
                BusyIndicator { running: win.busy !== ""; visible: running; Layout.preferredHeight: win.iconPx * 1.5; Layout.preferredWidth: win.iconPx * 1.5 }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: win.busy || win.msg
                }
                Btn {
                    flat: true
                    text: win.showLog ? qsTr("Hide output") : qsTr("Show output")
                    visible: win.log !== ""
                    onClicked: win.showLog = !win.showLog
                }
            }
            // Progress bar while a change runs: with numbers and time left once bootc reports
            // them (download), a moving bar before that and for steps without numbers.
            ColumnLayout {
                Layout.fillWidth: true; Layout.leftMargin: win.m; Layout.rightMargin: win.m
                visible: win.busy !== "" && win.longJob
                spacing: Math.round(4 * win.s)
                ProgressLine {
                    Layout.fillWidth: true
                    from: 0; to: 1
                    indeterminate: !win.prog || win.prog.fraction < 0
                    value: win.prog && win.prog.fraction >= 0 ? win.prog.fraction : 0
                }
                Label {
                    Layout.fillWidth: true
                    opacity: 0.8
                    text: win.prog ? win.prog.text + (win.prog.fraction >= 0 ? " · " + Math.round(win.prog.fraction * 100) + " %" : "")
                                   : qsTr("Preparing …")
                }
            }
            TextArea {
                Layout.fillWidth: true; Layout.leftMargin: win.m; Layout.rightMargin: win.m
                Layout.preferredHeight: Math.max(Math.round(180 * win.s),
                                                 scroll.availableHeight - y - win.gap)
                visible: win.showLog
                readOnly: true
                wrapMode: Text.WrapAnywhere
                font.family: "monospace"
                text: win.log.trim()
                onTextChanged: cursorPosition = length
            }
            Item { Layout.preferredHeight: win.gap }
        }
    }
}
