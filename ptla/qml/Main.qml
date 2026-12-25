// PTLA-portal – Portal to Lovely Apps (v1, 2026-12-20). Colours only from the desktop palette.
// Pages: Welcome · the app groups · App icons · More apps · Review & install · Your apps.
// First start: the welcome alone (big logo); from then on the page menu is always on the left.
// Everything is done by `backend` (runner.run); nothing is ticked by default.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1180
    height: 800
    minimumWidth: 760
    minimumHeight: 520
    visible: true
    title: qsTr("PTLA-portal")
    color: sp.window
    // the controls take the desktop's palette too (on Plasma they already do; elsewhere Fusion's
    // own could differ from SystemPalette)
    palette.window: sp.window
    palette.windowText: sp.windowText
    palette.base: sp.base
    palette.alternateBase: sp.alternateBase
    palette.text: sp.text
    palette.button: sp.button
    palette.buttonText: sp.buttonText
    palette.highlight: sp.highlight
    palette.highlightedText: sp.highlightedText
    palette.toolTipBase: sp.window
    palette.toolTipText: sp.windowText

    SystemPalette { id: sp; colorGroup: SystemPalette.Active }
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // --- size: starts from the desktop's own font, grows a little with the window ---------------
    readonly property real s: Math.max(1.0, Math.min(1.35, Math.min(width / 1180, height / 800)))
    readonly property int m: Math.round(18 * s)
    readonly property int gap: Math.round(12 * s)
    font.pixelSize: Math.round(Qt.application.font.pixelSize * s)
    // Btn.qml / Tag.qml: the pill look with Avola's Roundness
    readonly property bool look: true
    readonly property real round: st && st.roundness !== undefined ? st.roundness / 100 : 1
    readonly property int cardRadius: Math.round((4 + 10 * round) * s)

    // --- data ---------------------------------------------------------------------------------
    property var st: null                  // backend status
    property var mine: []                  // backend installed (Your apps)
    property var upd: ({ appimages: "notify", flatpaks: "discover" })   // backend update-settings
    property var picked: ({})              // key → true (catalogue apps)
    property var pickedMore: ({})          // Flathub id → name (More apps)
    property var results: []               // More apps search
    property bool searching: false
    property var prog: ({})                // key → {state, text}
    property bool installing: false
    property string msg: ""
    property string logoPath: ""
    property int page: 0                   // index into pageList
    property bool welcomeOnly: false       // the first start: no menu yet
    property var jobs: ({})
    property var lineBuf: ({})

    readonly property var pages: st ? st.pages.filter(p => p.kind === "apps") : []
    readonly property var pageList: {
        const l = [{ kind: "welcome", title: qsTr("Welcome") }];
        pages.forEach(p => l.push({ kind: "apps", title: p.title, page: p }));
        l.push({ kind: "icons", title: qsTr("App icons") });
        l.push({ kind: "more", title: qsTr("More apps") });
        l.push({ kind: "review", title: qsTr("Review & install") });
        l.push({ kind: "mine", title: qsTr("Your apps") });
        return l;
    }
    readonly property var cur: pageList[Math.min(page, pageList.length - 1)] || pageList[0]
    function goTo(kind) { const i = pageList.findIndex(p => p.kind === kind); if (i >= 0) page = i; }

    function allApps() { let a = []; pages.forEach(p => a = a.concat(p.apps)); return a; }
    function appByKey(k) { return allApps().find(a => a.key === k); }
    // ticked apps plus what they need (Homebrew for Ollama …)
    readonly property var chosen: {
        const keys = Object.keys(picked).filter(k => picked[k]);
        const out = [];
        keys.forEach(k => {
            const a = appByKey(k);
            if (!a) return;
            (a.requires || []).forEach(r => { const ra = appByKey(r); if (ra && !ra.installed && out.indexOf(r) < 0) out.push(r); });
            if (out.indexOf(k) < 0) out.push(k);
        });
        return out;
    }
    function pulledIn(k) { return chosen.indexOf(k) >= 0 && !picked[k]; }
    readonly property int count: chosen.length + Object.keys(pickedMore).length

    function toggle(k) {
        const p = Object.assign({}, picked);
        if (p[k]) delete p[k]; else p[k] = true;
        picked = p;
    }

    // --- running the backend ----------------------------------------------------------------
    // "Portal To Lovely Apps" with the four initials of PTLA in the highlight colour, like SLIDE's tagline
    function tagline(restAlpha) {
        const rest = restAlpha < 1 ? Qt.rgba(sp.text.r, sp.text.g, sp.text.b, restAlpha) : sp.text;
        return ["Portal", "To", "Lovely", "Apps"].map(w => "<font color='" + sp.highlight + "'><b>" + w[0] + "</b></font>"
               + "<font color='" + rest + "'>" + w.slice(1) + "</font>").join("<font color='" + rest + "'> </font>");
    }

    function run(args, done, onLine) {
        const id = runner.run([runner.libexec + "/backend"].concat(args));
        const j = Object.assign({}, jobs); j[id] = { done: done, line: onLine }; jobs = j;
    }
    Connections {
        target: runner
        function onOutput(id, chunk) {
            const j = win.jobs[id];
            if (!j || !j.line) return;
            const buf = (win.lineBuf[id] || "") + chunk;
            const parts = buf.split("\n");
            win.lineBuf[id] = parts.pop();
            parts.forEach(l => j.line(l));
        }
        function onFinished(id, code, text) {
            const j = win.jobs[id];
            if (!j) return;
            delete win.jobs[id];
            if (j.done) j.done(code, text);
        }
    }
    function refresh() {
        run(["status"], (code, text) => {
            try { st = JSON.parse(text.trim().split("\n").pop()); } catch (e) { msg = qsTr("Could not read the app list."); return; }
            if (!logoPath) makeLogo();
        });
        run(["installed"], (code, text) => { try { mine = JSON.parse(text.trim().split("\n").pop()); } catch (e) {} });
    }
    function makeLogo() {
        const path = (Qt.platform.os === "linux" ? "/tmp/ptla-logo-" : "") + Date.now() + ".svg";
        run(["logo", String(sp.highlight), String(sp.windowText), path], (code, text) => { if (code === 0) logoPath = "file://" + path; });
    }
    // `ptla --page mine|icons|more|review|<group title>` opens on that page (e.g. after an image switch)
    readonly property string startPage: {
        const a = Qt.application.arguments, i = a.indexOf("--page");
        return i >= 0 && i + 1 < a.length ? a[i + 1] : "";
    }
    property bool startDone: false
    onPageListChanged: if (startPage && !startDone && pages.length) {
        const i = pageList.findIndex(p => p.kind === startPage || p.title === startPage || (p.page && p.page.id === startPage));
        if (i >= 0) { startDone = true; welcomeOnly = false; page = i; }
    }
    Component.onCompleted: {
        refresh();
        run(["welcome-state"], (code, text) => { welcomeOnly = text.trim() === "new" && !startPage; });
        run(["update-settings"], (code, text) => { try { upd = JSON.parse(text); } catch (e) {} });
    }

    function install() {
        const keys = chosen.slice();
        const more = Object.keys(pickedMore);
        if (!keys.length && !more.length) return;
        installing = true;
        const p = {};
        keys.concat(more).forEach(k => p[k] = { state: "waiting", text: "" });
        prog = p;
        const onLine = l => {
            const m = l.match(/^@@app (\S+) (\S+) ?(.*)$/);
            if (!m) return;
            const q = Object.assign({}, prog);
            const old = q[m[1]] || { state: "waiting", text: "" };
            q[m[1]] = m[2] === "line" ? { state: old.state === "waiting" ? "running" : old.state, text: m[3] }
                                     : { state: m[2] === "start" ? "running" : m[2], text: m[3] };
            prog = q;
        };
        const finish = () => {
            installing = false;
            picked = ({}); pickedMore = ({});
            refresh();
        };
        if (keys.length)
            run(["install"].concat(keys), () => {
                if (more.length) run(["install-flatpak"].concat(more), finish, onLine); else finish();
            }, onLine);
        else run(["install-flatpak"].concat(more), finish, onLine);
    }
    readonly property int doneCount: Object.keys(prog).filter(k => prog[k].state === "done" || prog[k].state === "failed").length

    // --- layout -------------------------------------------------------------------------------
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // the page menu (from the second start on, always)
        Rectangle {
            visible: !win.welcomeOnly
            Layout.fillHeight: true
            Layout.preferredWidth: Math.round(230 * win.s)
            color: win.tint(sp.text, 0.04)
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(10 * win.s)
                spacing: Math.round(2 * win.s)
                RowLayout {
                    Layout.bottomMargin: Math.round(8 * win.s)
                    Image {
                        source: win.logoPath
                        Layout.preferredWidth: Math.round(44 * win.s)
                        Layout.preferredHeight: Layout.preferredWidth
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectFit
                    }
                    ColumnLayout {
                        spacing: 0
                        Label { text: "PTLA-portal"; font.weight: Font.DemiBold }
                        Label { text: win.tagline(0.6); textFormat: Text.StyledText
                                font.pixelSize: Math.round(Qt.application.font.pixelSize * 0.85 * win.s) }
                    }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
                    readonly property real barW: ScrollBar.vertical.visible ? ScrollBar.vertical.width : 0
                    model: win.pageList
                    spacing: Math.round(1 * win.s)
                    delegate: ItemDelegate {
                        required property var modelData
                        required property int index
                        width: ListView.view.width - ListView.view.barW
                        highlighted: index === win.page
                        // "&" would be read as a keyboard mnemonic in a button text
                        text: modelData.title.replace(/&/g, "&&") + (modelData.kind === "review" && win.count ? "  (" + win.count + ")" : "")
                        font.weight: modelData.kind === "review" || modelData.kind === "mine" ? Font.DemiBold : Font.Normal
                        onClicked: win.page = index
                        background: Rectangle {
                            radius: Math.min(height / 2, 6 * win.s) * win.round + 2
                            color: parent.highlighted ? win.tint(sp.highlight, 0.28) : parent.hovered ? win.tint(sp.text, 0.07) : "transparent"
                        }
                    }
                }
            }
        }

        // the pages
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // ---- Welcome ----
            Item {
                anchors.fill: parent
                visible: win.cur.kind === "welcome"
                RowLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 2 * win.m, Math.round(980 * win.s))
                    spacing: Math.round(36 * win.s)
                    Image {
                        source: win.logoPath
                        Layout.preferredWidth: Math.round((win.welcomeOnly ? 380 : 300) * win.s)
                        Layout.preferredHeight: Layout.preferredWidth
                        sourceSize: Qt.size(512, 512)
                        fillMode: Image.PreserveAspectFit
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(10 * win.s)
                        Label { text: "PTLA"; font.pixelSize: Math.round(46 * win.s); font.weight: Font.Bold; color: sp.highlight }
                        Label { text: win.tagline(1); textFormat: Text.StyledText; font.pixelSize: Math.round(20 * win.s) }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: qsTr("Portal is Avola's home for apps. Pick what you like from a hand-picked list, see everything that is installed – however it got there – and add anything from Flathub. Nothing is ticked for you.")
                        }
                        Repeater {
                            model: [[qsTr("Add apps"), qsTr("hand-picked groups, each app explained when you point at it")],
                                    [qsTr("App icons"), qsTr("your icons in the theme's colours, if you like")],
                                    [qsTr("More apps"), qsTr("search all of Flathub")],
                                    [qsTr("Your apps"), qsTr("everything installed, removed the way it came in")]]
                            RowLayout {
                                required property var modelData
                                spacing: Math.round(8 * win.s)
                                Rectangle { width: Math.round(8 * win.s); height: width; radius: width / 2; color: sp.highlight }
                                Label { text: modelData[0]; font.weight: Font.DemiBold }
                                Label { text: "– " + modelData[1]; opacity: 0.75; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                            }
                        }
                        RowLayout {
                            Layout.topMargin: Math.round(10 * win.s)
                            Btn {
                                accent: true
                                text: qsTr("Let's start")
                                onClicked: {
                                    if (win.welcomeOnly) run(["welcome-done"], () => {});
                                    win.welcomeOnly = false;
                                    win.page = 1;
                                }
                            }
                            Btn { text: qsTr("Your apps"); onClicked: { if (win.welcomeOnly) run(["welcome-done"], () => {}); win.welcomeOnly = false; win.goTo("mine"); } }
                        }
                    }
                }
            }

            // ---- an app group ----
            ScrollView {
                id: groupView
                anchors.fill: parent
                visible: win.cur.kind === "apps"
                contentWidth: availableWidth
                ScrollBar.vertical.policy: ScrollBar.vertical.size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                ColumnLayout {
                    width: groupView.availableWidth
                    spacing: win.gap
                    Item { Layout.preferredHeight: win.m - win.gap }
                    Label { Layout.leftMargin: win.m; text: win.cur.title || ""; font.pixelSize: Math.round(24 * win.s); font.weight: Font.DemiBold }
                    Label {
                        Layout.leftMargin: win.m; Layout.rightMargin: win.m; Layout.fillWidth: true
                        visible: !!(win.cur.page && win.cur.page.intro)
                        text: win.cur.page ? (win.cur.page.intro || "") : ""
                        wrapMode: Text.WordWrap; opacity: 0.8
                    }
                    GridLayout {
                        Layout.leftMargin: win.m; Layout.rightMargin: win.m; Layout.fillWidth: true
                        columns: Math.max(1, Math.floor((groupView.availableWidth - 2 * win.m) / Math.round(300 * win.s)))
                        columnSpacing: win.gap; rowSpacing: win.gap
                        Repeater {
                            model: win.cur.page ? win.cur.page.apps : []
                            AppCard {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                app: modelData
                                picked: !!win.picked[modelData.key] || win.pulledIn(modelData.key)
                                pulledIn: win.pulledIn(modelData.key)
                                onToggled: win.toggle(modelData.key)
                                onOpenSwitcher: runner.run(["bootc-image-switcher"])
                            }
                        }
                    }
                    Item { Layout.preferredHeight: win.m }
                }
            }

            // ---- App icons ----
            IconsPage {
                id: iconsPage
                anchors.fill: parent
                anchors.margins: win.m
                visible: win.cur.kind === "icons"
                win: win
                onVisibleChanged: if (visible) load()
            }

            // ---- More apps: Flathub search ----
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: win.m
                visible: win.cur.kind === "more"
                spacing: win.gap
                Label { text: qsTr("More apps"); font.pixelSize: Math.round(24 * win.s); font.weight: Font.DemiBold }
                Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.8
                        text: qsTr("Search all of Flathub – the same list KDE's Discover shows. Ticked apps go to Review & install.") }
                RowLayout {
                    TextField {
                        id: q
                        Layout.fillWidth: true
                        placeholderText: qsTr("Search Flathub, e.g. video editor")
                        onAccepted: go.clicked()
                    }
                    Btn {
                        id: go
                        text: win.searching ? qsTr("Searching …") : qsTr("Search")
                        enabled: !win.searching && q.text.trim().length > 1
                        onClicked: {
                            win.searching = true;
                            run(["search"].concat(q.text.trim().split(/\s+/)), (code, text) => {
                                win.searching = false;
                                try { win.results = JSON.parse(text.trim().split("\n").pop()); } catch (e) { win.results = []; }
                            });
                        }
                    }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
                    readonly property real barW: ScrollBar.vertical.visible ? ScrollBar.vertical.width : 0
                    model: win.results
                    spacing: Math.round(4 * win.s)
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width - ListView.view.barW
                        height: Math.round(54 * win.s)
                        radius: win.cardRadius
                        color: win.pickedMore[modelData.id] ? win.tint(sp.highlight, 0.14) : win.tint(sp.text, 0.04)
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: Math.round(8 * win.s)
                            Image { source: modelData.icon ? "file://" + modelData.icon : ""; sourceSize: Qt.size(64, 64)
                                    Layout.preferredWidth: Math.round(36 * win.s); Layout.preferredHeight: Layout.preferredWidth }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                Label { text: modelData.name; font.weight: Font.DemiBold }
                                Label { text: modelData.summary; opacity: 0.7; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Label { visible: modelData.installed; text: qsTr("Installed ✓"); color: sp.highlight }
                            CheckBox {
                                visible: !modelData.installed
                                checked: !!win.pickedMore[modelData.id]
                                onClicked: {
                                    const p = Object.assign({}, win.pickedMore);
                                    if (p[modelData.id]) delete p[modelData.id]; else p[modelData.id] = modelData.name;
                                    win.pickedMore = p;
                                }
                            }
                        }
                    }
                }
            }

            // ---- Review & install ----
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: win.m
                visible: win.cur.kind === "review"
                spacing: win.gap
                Label { text: qsTr("Review & install"); font.pixelSize: Math.round(24 * win.s); font.weight: Font.DemiBold }
                Label {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.8
                    text: win.count === 0 && !Object.keys(win.prog).length
                          ? qsTr("Nothing ticked yet – pick apps on the group pages or in More apps.")
                          : qsTr("Flatpaks may ask for your password with Flatpak's own window (as in Discover). Homebrew's first setup opens a terminal window for the password.")
                }
                ProgressBar {
                    Layout.fillWidth: true
                    visible: Object.keys(win.prog).length > 0
                    from: 0; to: Math.max(1, Object.keys(win.prog).length)
                    value: win.doneCount
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
                    readonly property real barW: ScrollBar.vertical.visible ? ScrollBar.vertical.width : 0
                    spacing: Math.round(4 * win.s)
                    model: Object.keys(win.prog).length ? Object.keys(win.prog) : win.chosen.concat(Object.keys(win.pickedMore))
                    delegate: Rectangle {
                        required property var modelData
                        readonly property var a: win.appByKey(modelData)
                        readonly property var p: win.prog[modelData]
                        width: ListView.view.width - ListView.view.barW
                        height: Math.max(Math.round(48 * win.s), reviewRow.implicitHeight + Math.round(16 * win.s))
                        radius: win.cardRadius
                        color: win.tint(sp.text, 0.04)
                        RowLayout {
                            id: reviewRow
                            anchors.fill: parent
                            anchors.margins: Math.round(8 * win.s)
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                Label { text: a ? a.name : (win.pickedMore[modelData] || modelData); font.weight: Font.DemiBold }
                                Label {
                                    Layout.fillWidth: true; elide: Text.ElideRight; opacity: 0.7
                                    // why it failed: the whole reason, up to three lines
                                    wrapMode: p && p.state === "failed" ? Text.WordWrap : Text.NoWrap
                                    maximumLineCount: p && p.state === "failed" ? 3 : 1
                                    text: p ? p.text : (a ? (win.pulledIn(modelData) ? qsTr("added – another app needs it · %1").arg(a.source) : a.source) : qsTr("Flathub"))
                                }
                            }
                            BusyIndicator { visible: !!p && p.state === "running"; running: visible
                                            Layout.preferredWidth: Math.round(28 * win.s); Layout.preferredHeight: Layout.preferredWidth }
                            Label {
                                visible: !!p && p.state !== "running"
                                text: !p ? "" : p.state === "done" ? qsTr("Installed ✓") : p.state === "failed" ? qsTr("Failed") : qsTr("Waiting")
                                color: p && p.state === "failed" ? "#da4453" : p && p.state === "done" ? sp.highlight : sp.text
                            }
                            Btn {
                                visible: !p && !win.installing
                                text: "×"
                                flat: true
                                onClicked: {
                                    if (win.picked[modelData]) win.toggle(modelData);
                                    else if (win.pickedMore[modelData]) { const q2 = Object.assign({}, win.pickedMore); delete q2[modelData]; win.pickedMore = q2; }
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Btn {
                        accent: true
                        enabled: win.count > 0 && !win.installing
                        text: win.installing ? qsTr("Installing %1 of %2 …").arg(Math.min(win.doneCount + 1, Object.keys(win.prog).length)).arg(Object.keys(win.prog).length)
                                             : win.count === 0 ? qsTr("Install") : win.count === 1 ? qsTr("Install 1 app")
                                             : qsTr("Install %1 apps").arg(win.count)
                        onClicked: win.install()
                    }
                    Btn { visible: Object.keys(win.prog).length > 0 && !win.installing; text: qsTr("Clear the list"); onClicked: win.prog = ({}) }
                }
            }

            // ---- Your apps ----
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: win.m
                visible: win.cur.kind === "mine"
                spacing: win.gap
                Label { text: qsTr("Your apps"); font.pixelSize: Math.round(24 * win.s); font.weight: Font.DemiBold }
                Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.8
                        text: qsTr("Everything installed on this computer, once, with how it got there – also apps from Discover. Remove an app the way it came in. Apps that are part of the system image stay; hide them from the menu in KDE's menu editor.") }
                CheckBox { id: alsoData; text: qsTr("Also delete settings and data when removing (Flatpaks, Podman services)"); checked: false }
                // Updates (Markus 2026-12-22): once a day PTLA updates what has no updater of its own
                // (Flatpak files, npm, Podman services); AppImages and Flathub apps by these two switches
                RowLayout {
                    Layout.fillWidth: true
                    spacing: win.gap
                    Switch {
                        text: qsTr("Update AppImages automatically")
                        checked: win.upd.appimages === "auto"
                        onToggled: run(["update-settings", "set", "appimages", checked ? "auto" : "notify"],
                                       (c, t) => { try { win.upd = JSON.parse(t); } catch (e) {} })
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("On: Gear Lever updates them once a day. Off: a notification says which ones can be updated.")
                    }
                    Switch {
                        text: qsTr("Update Flathub apps automatically")
                        checked: win.upd.flatpaks === "auto"
                        onToggled: run(["update-settings", "set", "flatpaks", checked ? "auto" : "discover"],
                                       (c, t) => { try { win.upd = JSON.parse(t); } catch (e) {} })
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("On: updated once a day. Off: Discover tells you, you update there.")
                    }
                    Item { Layout.fillWidth: true }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
                    readonly property real barW: ScrollBar.vertical.visible ? ScrollBar.vertical.width : 0
                    spacing: Math.round(4 * win.s)
                    model: win.mine
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width - ListView.view.barW
                        height: Math.round(52 * win.s)
                        radius: win.cardRadius
                        color: win.tint(sp.text, 0.04)
                        border.width: modelData.twice ? 1 : 0
                        border.color: sp.highlight
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: Math.round(8 * win.s)
                            Item {
                                Layout.preferredWidth: Math.round(34 * win.s); Layout.preferredHeight: Layout.preferredWidth
                                Image { anchors.fill: parent; visible: !!modelData.icon
                                        source: modelData.icon ? "file://" + modelData.icon : ""; sourceSize: Qt.size(64, 64) }
                                Rectangle {
                                    anchors.fill: parent; visible: !modelData.icon
                                    radius: width * 0.22; color: win.tint(sp.highlight, 0.22)
                                    Label { anchors.centerIn: parent; text: (modelData.name || "?").charAt(0).toUpperCase()
                                            font.pixelSize: parent.height * 0.5; font.weight: Font.DemiBold }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                Label { text: modelData.name; font.weight: Font.DemiBold }
                                Label { text: modelData.how + (modelData.note ? " · " + modelData.note : ""); opacity: 0.7; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Tag { visible: !!modelData.twice; text: qsTr("Installed twice – keep one?"); strong: true }
                            Btn {
                                visible: win.st && win.st.discover && modelData.kind.indexOf("flatpak") === 0
                                text: qsTr("Open in Discover")
                                onClicked: runner.run(["plasma-discover", "--application", "appstream://" + modelData.id])
                            }
                            Btn {
                                visible: modelData.removable
                                text: qsTr("Remove")
                                onClicked: {
                                    win.msg = qsTr("Removing %1 …").arg(modelData.name);
                                    run(["remove", modelData.kind, modelData.id].concat(alsoData.checked && modelData.data ? ["--data"] : []),
                                        (code, text) => { win.msg = code === 0 ? qsTr("%1 removed.").arg(modelData.name) : text.trim().split("\n").pop(); win.refresh(); });
                                }
                            }
                        }
                    }
                }
                Label { visible: !!win.msg; text: win.msg; opacity: 0.8 }
            }
        }
    }
}
