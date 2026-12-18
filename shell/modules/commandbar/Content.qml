// LOCAL PATCH: command bar content — apps · windows · calculator/conversions · commands · files · clipboard ("clip ") · web.
pragma ComponentBehavior: Bound

import HyprDuo.State
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import HyprDuo.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property real maxHeight

    readonly property string home: Quickshell.env("HOME")
    property string query: ""
    property int current: -1
    property int armed: -1
    property var results: []

    // async provider results; each remembers the query it was made for, so late answers are dropped
    property string calcResult: ""
    property var files: []
    property var clips: []

    // "clip" or "clip <filter>" — but not apps like "clipchamp"
    readonly property bool clipMode: /^\s*clip(\s|$)/i.test(query)

    implicitWidth: 720
    implicitHeight: col.implicitHeight + Tokens.padding.large * 2

    function close(): void {
        screenState.commandBar = false;
    }
    function run(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }
    function q(s: var): string {
        return "'" + String(s).replace(/'/g, "'\\''") + "'";
    }
    function reset(): void {
        calcResult = "";
        files = [];
        clips = [];
        input.text = screenState.commandPreset;
        screenState.commandPreset = "";
        query = input.text;
        rebuild();
        debounce.restart();
        input.forceActiveFocus();
    }

    Component.onCompleted: reset()

    // settings/app list can finish loading after the bar opened (first open after a restart) — rebuild then
    Connections {
        target: GlassSettings.data
        function onUsageChanged(): void {
            root.rebuild();
        }
        function onPinnedChanged(): void {
            root.rebuild();
        }
    }
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged(): void {
            root.rebuild();
        }
    }
    Connections {
        target: root.screenState
        function onCommandBarChanged(): void {
            if (root.screenState.commandBar)
                root.reset();
        }
    }

    function score(text: string, qq: string): int {
        if (!text)
            return 0;
        const t = text.toLowerCase();
        if (t === qq)
            return 120;
        if (t.startsWith(qq))
            return 100;
        if (t.split(/[\s\-_.]+/).some(w => w.startsWith(qq)))
            return 80;
        if (t.includes(qq))
            return 60;
        let i = 0;
        for (const ch of t)
            if (ch === qq[i])
                i++;
        return i === qq.length ? 25 : 0;
    }

    readonly property var commands: [
        { icon: "lock", title: "Lock screen", keys: "lock", act: () => run("hyprduo shell lock lock") },
        { icon: "bedtime", title: "Sleep", danger: true, keys: "sleep suspend standby hibernate", act: () => run("systemctl suspend") },
        { icon: "restart_alt", title: "Restart", danger: true, keys: "restart reboot", act: () => run("systemctl reboot") },
        { icon: "power_settings_new", title: "Shut down", danger: true, keys: "shutdown shut down poweroff power off turn off", act: () => run("systemctl poweroff") },
        { icon: "logout", title: "Log out", danger: true, keys: "log out logout sign out signout exit", act: () => run("hyprctl dispatch exit") },
        { icon: Colours.light ? "dark_mode" : "light_mode", title: Colours.light ? "Switch to dark mode" : "Switch to light mode", keys: "dark light mode theme toggle", act: () => run(home + "/.local/bin/glass-theme toggle") },
        { icon: "wallpaper", title: "Next wallpaper", keys: "wallpaper random change background", act: () => run("caelestia wallpaper -r " + q(home + "/Pictures/Wallpapers")) },
        { icon: "apps", title: "App Library", keys: "apps launcher library all applications", act: () => { root.screenState.appLibrary = true; } },
        { icon: "view_carousel", title: "Workspace overview", keys: "workspaces overview desks expose mission control", act: () => run("qs ipc -c hyprduo call glass overview") },
        { icon: "tune", title: "Settings", keys: "settings preferences config nexus glass", act: () => run("hyprduo shell nexus openPage 'Wallpaper & style'") },
        { icon: "wifi", title: "Wi-Fi & Bluetooth settings", keys: "wifi network bluetooth audio sound", act: () => run("hyprduo shell nexus openPage Network") },
        { icon: "toggle_on", title: "Control Center", keys: "control center quick toggles volume brightness", act: () => { root.screenState.controlCenter = true; } },
        { icon: "screenshot_region", title: "Screenshot (region)", keys: "screenshot capture snip", act: () => run("sleep 0.4; hyprduo shell picker open") },
        { icon: "screen_record", title: "Record screen", keys: "record video screen recording", act: () => run("caelestia record") },
        { icon: "notifications_off", title: "Toggle Do Not Disturb", keys: "dnd do not disturb notifications silence focus", act: () => { PersistentState.doNotDisturb = !PersistentState.doNotDisturb; } },
        { icon: "content_paste", title: "Clipboard history", keepOpen: true, keys: "clipboard paste history", act: () => { input.text = "clip "; } },
        { icon: "mood", title: "Emoji picker", keys: "emoji smiley", act: () => run("caelestia emoji -p") },
        { icon: "delete", title: "Empty trash", keys: "trash empty bin", act: () => run("gio trash --empty") },
        { icon: "timer", title: "Start a timer", keepOpen: true, keys: "timer countdown alarm stopwatch", act: () => { input.text = "timer "; } },
        { icon: "event", title: "Add an event", keepOpen: true, keys: "event calendar reminder meeting schedule", act: () => { input.text = "event "; } },
        { icon: "sync", title: "Refresh calendar", keys: "calendar refresh sync google", act: () => Activities.refreshCalendar() },
        { icon: "dock_to_bottom", title: "Toggle dock auto-hide", keys: "dock autohide", act: () => { GlassSettings.data.dockAutohide = !GlassSettings.data.dockAutohide; } }
    ]

    function appItem(e: var): var {
        return { icon: Quickshell.iconPath(e.icon, "application-x-executable"), isPath: true, title: e.name, sub: e.genericName || e.comment || "Application", hint: "Open", act: () => Apps.launch(e) };
    }
    function cmdItem(c: var): var {
        return { icon: c.icon, title: c.title, sub: c.danger ? "Press Enter twice to confirm" : "Command", hint: "Run", danger: !!c.danger, keepOpen: !!c.keepOpen, act: c.act };
    }

    function rebuild(): void {
        const raw = query.trim();
        const qq = raw.toLowerCase();
        const out = [];
        const section = (name, items, max) => {
            if (!items.length)
                return;
            out.push({ header: true, title: name });
            for (const it of items.slice(0, max))
                out.push(it);
        };
        armed = -1;

        if (clipMode) {
            const f = raw.slice(4).trim().toLowerCase();
            section("Clipboard", clips.filter(c => !f || c.text.toLowerCase().includes(f)).map(c => ({ icon: "content_paste", title: c.text, sub: "Clipboard", hint: "Copy", act: () => run("printf %s " + q(c.line) + " | cliphist decode | wl-copy") })), 12);
            if (!out.length)
                out.push({ header: true, title: clips.length ? "No clipboard entries match" : "Clipboard is empty" });
            results = out;
            current = out.findIndex(r => !r.header);
            return;
        }

        const allApps = DesktopEntries.applications.values.filter(e => !e.noDisplay);

        if (!qq) {
            const u = GlassSettings.data.usage || {};
            const used = allApps.filter(e => u[e.id]).sort((a, b) => u[b.id] - u[a.id]);
            for (const id of GlassSettings.data.pinned) {
                const e = allApps.find(x => x.id === id);
                if (e && !used.includes(e))
                    used.push(e);
            }
            section("Suggestions", used.map(e => appItem(e)), 5);
            section("Commands", commands.filter(c => !c.danger).slice(0, 4).map(c => cmdItem(c)), 4);
            results = out;
            current = out.findIndex(r => !r.header);
            return;
        }

        if (calcResult)
            out.push({ header: true, title: "Calculator" }, { icon: "calculate", title: calcResult, sub: raw + "  =", hint: "Copy", big: true, act: () => {
                const nums = calcResult.match(/-?[\d.,]+(e[+-]?\d+)?/gi) || [];
                run("printf %s " + q(nums.length === 1 ? nums[0] : calcResult) + " | wl-copy"); // "AED 36.725" → copies 36.725
            } });

        // LOCAL PATCH (2026-11-26): island timers and events
        if (/^timers?\b/.test(qq)) {
            const spec = raw.replace(/^timers?\s*/i, "");
            const p = Activities.parseDuration(spec);
            out.push({ header: true, title: "Timer" });
            if (p.secs > 0)
                out.push({ icon: "timer", title: `Start ${Activities.fmtDur(p.secs * 1000)} timer${p.label ? " · " + p.label : ""}`, sub: "Counts down in the Dynamic Island", hint: "Start", big: true, act: () => Activities.startTimer(spec) });
            else
                out.push({ icon: "timer", title: "Type a length, e.g. timer 10m tea, timer 1h30m", sub: "Plain numbers are minutes", hint: "", keepOpen: true, act: () => {} });
            for (const t of Activities.timers)
                out.push({ icon: "timer_off", title: `Cancel ${Activities.fmtClock(Activities.left(t))} timer${t.label ? " · " + t.label : ""}`, sub: "Running timer", hint: "Cancel", act: () => Activities.cancelTimer(t.id) });
            results = out;
            current = out.findIndex(r => !r.header && !r.keepOpen);
            if (current < 0) current = out.findIndex(r => !r.header);
            return;
        }
        if (/^(event|events|remind)\b/.test(qq)) {
            const spec = raw.replace(/^(event|events|remind)\s*/i, "");
            const e = spec ? Activities.parseWhen(spec) : null;
            out.push({ header: true, title: "Calendar" });
            if (e)
                out.push({ icon: "event", title: `Add "${e.title}"`, sub: Qt.formatDateTime(new Date(e.start), "dddd d MMM, h:mm AP") + ` · ${Math.round((e.end - e.start) / 60000)} min`, hint: "Add", big: true, act: () => Activities.addEvent(spec) });
            else
                out.push({ icon: "event", title: "Type when and what, e.g. event tomorrow 9:30 Dentist", sub: "Also: 5pm Call · fri 3pm Review · 27 nov 10am Visa · in 2h Gym for 1h", hint: "", keepOpen: true, act: () => {} });
            for (const x of Activities.allEvents.slice(0, 6))
                out.push({ icon: x.source === "local" ? "event_note" : "calendar_month", title: x.title, sub: Qt.formatDateTime(new Date(x.start), "ddd d MMM, h:mm AP") + (x.source === "local" ? " · added here" : " · Google"), hint: x.source === "local" ? "Remove" : "", act: () => { if (x.source === "local") Activities.removeEvent(x.id); } });
            results = out;
            current = out.findIndex(r => !r.header && !r.keepOpen);
            if (current < 0) current = out.findIndex(r => !r.header);
            return;
        }

        const apps = allApps.map(e => ({ e, s: Math.max(score(e.name, qq), score(e.genericName, qq) * 0.6, (e.keywords || []).some(k => k.toLowerCase().startsWith(qq)) ? 50 : 0) }))
            .filter(x => x.s > 0).sort((a, b) => b.s - a.s).map(x => appItem(x.e));
        section("Applications", apps, 6);

        const wins = ToplevelManager.toplevels.values
            .filter(t => score(t.title, qq) > 25 || score(t.appId, qq) > 25)
            .map(t => ({ icon: Quickshell.iconPath(DesktopEntries.heuristicLookup(t.appId)?.icon ?? t.appId, "application-x-executable"), isPath: true, title: t.title, sub: t.appId, hint: "Switch", act: () => t.activate() }));
        section("Open windows", wins, 4);

        // power commands only on a real word match (never fuzzy), and never pre-selected
        const cmds = commands.map(c => ({ c, s: Math.max(score(c.title, qq), score(c.keys, qq)) })).filter(x => x.s > (x.c.danger ? 70 : 25)).sort((a, b) => b.s - a.s).map(x => cmdItem(x.c)); // no loose subsequence matches ("fire" ≠ Wi-Fi)
        section("Commands", cmds, 5);

        section("Files", files.map(f => ({ icon: f.endsWith("/") ? "folder" : "description", title: f.replace(/\/$/, "").split("/").pop(), sub: f.replace(home, "~"), hint: "Open", act: () => run("xdg-open " + q(f)) })), 6);

        const isUrl = /^(https?:\/\/|www\.)\S+$/.test(raw) || /^[\w-]+(\.[\w-]+)*\.(com|org|net|io|dev|in|ae|ai|co|app|me|tv)(\/\S*)?$/.test(raw);
        out.push({ header: true, title: "Web" });
        if (isUrl)
            out.push({ icon: "link", title: "Open " + raw, sub: "Browser", hint: "Open", act: () => run("xdg-open " + q(raw.startsWith("http") ? raw : "https://" + raw)) });
        out.push({ icon: "travel_explore", title: "Search the web for \"" + raw + "\"", sub: "Google", hint: "Search", act: () => run("xdg-open " + q("https://www.google.com/search?q=" + encodeURIComponent(raw))) });

        results = out;
        current = out.findIndex(r => !r.header && !r.danger);
        if (current < 0)
            current = out.findIndex(r => !r.header);
        list.positionViewAtBeginning();
    }

    function activate(i: int): void {
        const r = results[i];
        if (!r || r.header)
            return;
        if (r.danger && armed !== i) { // first Enter/click arms, second runs
            armed = i;
            return;
        }
        r.act();
        if (!r.keepOpen)
            close();
    }

    function move(d: int): void {
        if (!results.length)
            return;
        let i = current;
        for (let n = 0; n < results.length; n++) {
            i = (i + d + results.length) % results.length;
            if (!results[i].header) {
                current = i;
                armed = -1;
                list.positionViewAtIndex(i, ListView.Contain);
                return;
            }
        }
    }

    // ---------- async providers ----------
    Timer {
        id: debounce

        interval: 150
        onTriggered: root.runProviders()
    }

    function runProviders(): void {
        const raw = query.trim();
        if (clipMode) {
            clipProc.running = false;
            clipProc.running = true;
            return;
        }
        const looksCalc = /^=/.test(raw) || (/\d/.test(raw) && (/^[\d\s+\-*/^().,%x×÷]+$/.test(raw) || /\d\s*\w*\s+(to|in)\s+\w+/i.test(raw) || /^(sqrt|sin|cos|tan|log|ln)\(/i.test(raw)));
        let changed = false;
        if (looksCalc) {
            calc.forQuery = raw;
            calc.command = ["qalc", "-t", raw.replace(/^=/, "")];
            calc.running = false;
            calc.running = true;
        } else if (calcResult) {
            calcResult = "";
            changed = true;
        }
        if ((raw.length < 3 || looksCalc) && files.length) {
            files = [];
            changed = true;
        }
        if (changed)
            rebuild();
        if (raw.length >= 3 && !looksCalc) {
            fdProc.forQuery = raw;
            fdProc.command = ["fd", "-i", "--max-results", "8", "--max-depth", "6", "--exclude", ".*", "--exclude", "node_modules", "--", raw, home];
            fdProc.running = false;
            fdProc.running = true;
        }
    }

    Process {
        id: calc

        property string forQuery
        stdout: StdioCollector {
            onStreamFinished: {
                if (calc.forQuery !== root.query.trim())
                    return; // stale answer for an older query
                const t = text.trim();
                root.calcResult = t && !/error|warning/i.test(t) && t !== calc.forQuery ? t : "";
                root.rebuild();
            }
        }
    }
    Process {
        id: fdProc

        property string forQuery
        stdout: StdioCollector {
            onStreamFinished: {
                if (fdProc.forQuery !== root.query.trim())
                    return;
                root.files = text.trim() ? text.trim().split("\n").slice(0, 8) : [];
                root.rebuild();
            }
        }
    }
    Process {
        id: clipProc

        command: ["sh", "-c", "cliphist list | head -50"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.clips = text.split("\n").filter(l => l.trim()).map(l => ({ line: l, text: l.replace(/^\d+\t/, "").slice(0, 160) }));
                if (root.clipMode)
                    root.rebuild();
            }
        }
    }

    // ---------- UI ----------
    ColumnLayout {
        id: col

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.small

        SearchBar {
            id: input

            Layout.fillWidth: true
            font: Tokens.font.body.large
            placeholderText: "Search apps, files, commands, or calculate…"
            searchIcon.text: root.clipMode ? "content_paste" : "search"
            searchIcon.color: Colours.palette.m3primary

            onTextChanged: {
                root.query = text;
                root.rebuild();
                debounce.restart();
            }

            Keys.onPressed: ev => {
                const ctrl = ev.modifiers & Qt.ControlModifier;
                if (ev.key === Qt.Key_Escape) {
                    if (input.text)
                        input.text = "";
                    else
                        root.close();
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab || (ctrl && (ev.key === Qt.Key_N || ev.key === Qt.Key_J))) {
                    root.move(1);
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab || (ctrl && (ev.key === Qt.Key_P || ev.key === Qt.Key_K))) {
                    root.move(-1);
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                    root.activate(root.current);
                    ev.accepted = true;
                }
            }
        }

        ListView {
            id: list

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, root.maxHeight - input.implicitHeight - footer.implicitHeight - Tokens.padding.large * 4)
            visible: count > 0
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: root.results

            Behavior on Layout.preferredHeight {
                Anim {}
            }

            delegate: Item {
                id: row

                required property var modelData
                required property int index
                readonly property bool sel: root.current === index

                width: list.width
                implicitHeight: modelData.header ? 32 : (modelData.big ? 64 : 52)

                StyledText {
                    visible: !!row.modelData.header
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Tokens.padding.small
                    x: Tokens.padding.large
                    text: (row.modelData.title ?? "").toUpperCase()
                    font: Tokens.font.label.builders.small.weight(Font.Bold).build()
                    color: Colours.palette.m3onSurfaceVariant
                }

                StyledRect {
                    visible: !row.modelData.header
                    anchors.fill: parent
                    radius: Tokens.rounding.large
                    color: row.sel ? Colours.palette.m3primaryContainer : mouse.containsMouse ? Qt.alpha(Colours.palette.m3onSurface, 0.08) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.padding.medium
                        anchors.rightMargin: Tokens.padding.large
                        spacing: Tokens.spacing.medium

                        Item {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34

                            IconImage {
                                anchors.fill: parent
                                visible: !!row.modelData.isPath
                                source: row.modelData.isPath ? row.modelData.icon : ""
                                asynchronous: true
                            }

                            StyledRect {
                                anchors.fill: parent
                                visible: !row.modelData.isPath
                                radius: Tokens.rounding.medium
                                color: row.modelData.danger && root.armed === row.index ? Colours.palette.m3error : row.sel ? Colours.palette.m3primary : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: row.modelData.isPath ? "" : (row.modelData.icon ?? "")
                                    color: row.modelData.danger && root.armed === row.index ? Colours.palette.m3onError : row.sel ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                    fontStyle: Tokens.font.icon.medium
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: row.modelData.title ?? ""
                                font: row.modelData.big ? Tokens.font.title.large : Tokens.font.body.builders.medium.weight(Font.Medium).build()
                                color: row.sel ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }
                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                visible: !!row.modelData.sub
                                text: row.modelData.sub ?? ""
                                font: Tokens.font.label.small
                                color: row.sel ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                                opacity: row.sel ? 0.8 : 1
                            }
                        }

                        StyledRect {
                            visible: row.sel && !!row.modelData.hint
                            implicitWidth: hint.implicitWidth + Tokens.padding.medium * 2
                            implicitHeight: 24
                            radius: Tokens.rounding.full
                            color: root.armed === row.index ? Colours.palette.m3error : Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.1)

                            StyledText {
                                id: hint

                                anchors.centerIn: parent
                                text: (root.armed === row.index ? "Press Enter again" : (row.modelData.hint ?? "")) + "  ↵"
                                font: Tokens.font.label.builders.small.weight(Font.DemiBold).build()
                                color: root.armed === row.index ? Colours.palette.m3onError : Colours.palette.m3onPrimaryContainer
                            }
                        }
                    }

                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // only follow real mouse movement, so scrolling the list under a still cursor doesn't steal the selection
                        onPositionChanged: if (root.current !== row.index) {
                            root.current = row.index;
                            root.armed = -1;
                        }
                        onClicked: root.activate(row.index)
                    }
                }
            }
        }

        RowLayout {
            id: footer

            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.large
            Layout.rightMargin: Tokens.padding.large
            Layout.topMargin: Tokens.spacing.extraSmall

            StyledText {
                text: "= calculate · 10 usd to aed · clip  clipboard"
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
            Item {
                Layout.fillWidth: true
            }
            StyledText {
                text: "↑↓ navigate   ↵ open   esc close"
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }
    }
}
