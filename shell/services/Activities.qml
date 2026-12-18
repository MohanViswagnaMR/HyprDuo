// LOCAL PATCH (2026-11-26): Dynamic Island activities — timers and calendar countdown.
// Timers + local events persist in ~/.local/state/caelestia/island.json (survive shell restarts).
// Google events come from ~/.local/state/caelestia/calendar-events.json (written by ~/.local/bin/island-calendar).
// Downloads: ~/Downloads watched by ~/.local/bin/island-downloads (active partial files, finished files).
// AI agents: Claude Code sessions followed by ~/.local/bin/island-agents (working / finished-long-task).
// IPC: hyprduo shell island timer "10m tea" | cancelTimers | event "tomorrow 9:30 Dentist" | refreshCalendar | list
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string alarmSound: "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"
    readonly property string bellSound: "/usr/share/sounds/freedesktop/stereo/bell.oga"

    property real now: Date.now()

    // ---------- timers ----------
    // {id, label, end (ms), dur (ms), pausedLeft (ms, -1 when running)}
    readonly property var timers: store.timers ?? []
    readonly property var timer: timers.length ? timers.slice().sort((a, b) => left(a) - left(b))[0] : null

    function left(t: var): real {
        return t.pausedLeft >= 0 ? t.pausedLeft : Math.max(0, t.end - now);
    }

    // ---------- events ----------
    readonly property var allEvents: (gcal.events ?? []).concat(store.localEvents ?? []).filter(e => !e.allDay && e.end > now).sort((a, b) => a.start - b.start)
    readonly property var nextEvent: allEvents.length ? allEvents[0] : null
    readonly property bool eventLive: !!nextEvent && nextEvent.start <= now
    readonly property bool eventSoon: !!nextEvent && (eventLive || nextEvent.start - now <= 60 * 60000)
    readonly property bool hasCalendar: (gcal.events ?? []).length > 0 || (store.localEvents ?? []).length > 0

    signal timerDone(var t)
    signal eventAlert(var e, bool starting)

    // ---------- AI agents (Claude Code sessions, via ~/.local/bin/island-agents) ----------
    property var agents: []        // working sessions: {id, title, project, model, since, turnOut}
    property real agentTodayOut: 0 // output tokens written today
    signal agentFinished(var a)    // {title, project, dur (s), turnOut}
    property var lastAgentFinished: null // same + at (ms)

    function fmtTokens(n: real): string {
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M";
        if (n >= 1e3) return Math.round(n / 1e3) + "K";
        return `${Math.round(n)}`;
    }

    Process {
        id: agentWatch
        running: true
        command: [root.home + "/.local/bin/island-agents"]
        stdout: SplitParser {
            onRead: line => {
                let d;
                try { d = JSON.parse(line); } catch (e) { return; }
                root.agents = d.agents ?? [];
                root.agentTodayOut = d.todayOut ?? 0;
                for (const f of d.finished ?? []) {
                    root.lastAgentFinished = Object.assign({ at: Date.now() }, f);
                    root.agentFinished(f);
                    Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/complete.oga"]);
                }
            }
        }
        onRunningChanged: if (!running) agentRestart.restart()
    }
    Timer { id: agentRestart; interval: 5000; onTriggered: agentWatch.running = true }

    // ---------- recently played (MPRIS gives no queue for Chrome, so the island keeps its own history) ----------
    readonly property var history: store.history ?? []
    readonly property string trackKey: {
        const p = Players.active;
        return p && (p.trackTitle ?? "") !== "" ? `${p.trackTitle}|${p.trackArtist ?? ""}` : "";
    }
    onTrackKeyChanged: historyDelay.restart()
    Timer {
        id: historyDelay
        interval: 2500 // let the cover art arrive, and skip quick skips
        onTriggered: {
            const p = Players.active;
            if (!p || root.trackKey === "")
                return;
            let art = p.trackArtUrl ?? "";
            // Chrome hands out covers as temp files it deletes later; keep our own copy
            if (art.startsWith("file://")) {
                let h = 0;
                for (const ch of `${p.trackTitle}|${p.trackArtist ?? ""}`)
                    h = (h * 31 + ch.charCodeAt(0)) | 0;
                const dest = `${root.home}/.cache/island-art/${(h >>> 0).toString(16)}.img`;
                Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$2")" && cp -f "$1" "$2"', "sh", decodeURIComponent(art.slice(7)), dest]);
                art = "file://" + dest;
            }
            const item = { title: p.trackTitle, artist: p.trackArtist ?? "", album: p.trackAlbum ?? "", art: art, player: p.identity ?? "", at: Date.now() };
            const rest = root.history.filter(h => !(h.title === item.title && h.artist === item.artist));
            store.history = [item].concat(rest).slice(0, 25);
        }
    }
    function playAgain(h: var): void {
        // YouTube Music has no "play this" API from outside the browser; search for it there.
        Quickshell.execDetached(["xdg-open", "https://music.youtube.com/search?q=" + encodeURIComponent(`${h.title} ${h.artist}`)]);
    }

    // ---------- shelf: park files, links and text, drag them out later ----------
    // items {id, kind: file|link|text, uri, name, text, at}; files are referenced, not copied
    readonly property var shelf: store.shelf ?? []
    function addToShelf(urls: var, text: string): int {
        const items = [];
        for (const u0 of urls ?? []) {
            const u = u0.toString();
            if (!u)
                continue;
            if (u.startsWith("file://")) {
                const path = decodeURIComponent(u.slice(7));
                items.push({ id: `${Date.now()}-${items.length}`, kind: "file", uri: u, path: path, name: path.split("/").filter(x => x).pop() ?? path, text: "", at: Date.now() });
            } else {
                items.push({ id: `${Date.now()}-${items.length}`, kind: "link", uri: u, path: "", name: u.replace(/^https?:\/\//, "").split("/")[0], text: u, at: Date.now() });
            }
        }
        if (!items.length && text && text.trim() !== "") {
            const t = text.trim();
            const isLink = /^https?:\/\/\S+$/.test(t);
            items.push({ id: `${Date.now()}`, kind: isLink ? "link" : "text", uri: isLink ? t : "", path: "", name: isLink ? t.replace(/^https?:\/\//, "").split("/")[0] : t.split("\n")[0].slice(0, 60), text: t, at: Date.now() });
        }
        const known = new Set(shelf.map(x => x.uri || x.text));
        const fresh = items.filter(x => !known.has(x.uri || x.text));
        if (fresh.length)
            store.shelf = fresh.concat(shelf).slice(0, 40);
        return fresh.length;
    }
    function removeFromShelf(id: string): void {
        store.shelf = shelf.filter(x => x.id !== id);
    }
    function clearShelf(): void {
        store.shelf = [];
    }
    function shelfFromClipboard(): void {
        clipGrab.running = true;
    }
    Process {
        id: clipGrab
        command: ["sh", "-c", "t=$(wl-paste --list-types 2>/dev/null); if printf %s \"$t\" | grep -q '^text/uri-list'; then echo URIS; wl-paste -t text/uri-list; else echo TEXT; wl-paste -n -t text 2>/dev/null; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n");
                const head = nl < 0 ? text : text.slice(0, nl);
                const body = nl < 0 ? "" : text.slice(nl + 1);
                if (head === "URIS")
                    root.addToShelf(body.split(/\r?\n/).filter(l => l && !l.startsWith("#")), "");
                else
                    root.addToShelf([], body);
            }
        }
    }

    // ---------- clipboard (cliphist via ~/.local/bin/island-clipboard) ----------
    property var clips: []
    function loadClips(): void {
        clipLoader.running = true;
    }
    function copyClip(id: string): void {
        Quickshell.execDetached([root.home + "/.local/bin/island-clipboard", "copy", id]);
    }
    function deleteClip(id: string): void {
        clips = clips.filter(c => c.id !== id);
        Quickshell.execDetached([root.home + "/.local/bin/island-clipboard", "delete", id]);
    }
    Process {
        id: clipLoader
        command: [root.home + "/.local/bin/island-clipboard", "list", "30"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.clips = JSON.parse(text); } catch (e) {}
            }
        }
    }

    // ---------- downloads (~/Downloads via ~/.local/bin/island-downloads) ----------
    property var downloads: []      // active: {name, size, speed}
    property var recentDownloads: [] // newest files in ~/Downloads: {name, path, size, mtime}
    property var lastFinished: null // {name, path, size, at}
    signal downloadFinished(var d)

    function fmtBytes(n: real): string {
        if (n >= 1073741824) return (n / 1073741824).toFixed(1) + " GB";
        if (n >= 1048576) return (n / 1048576).toFixed(n >= 104857600 ? 0 : 1) + " MB";
        if (n >= 1024) return Math.round(n / 1024) + " KB";
        return `${Math.round(n)} B`;
    }

    Process {
        id: dlWatch
        running: true
        command: [root.home + "/.local/bin/island-downloads"]
        stdout: SplitParser {
            onRead: line => {
                let d;
                try { d = JSON.parse(line); } catch (e) { return; }
                root.downloads = d.active ?? [];
                root.recentDownloads = d.recent ?? [];
                for (const f of d.finished ?? []) {
                    root.lastFinished = Object.assign({ at: Date.now() }, f);
                    root.downloadFinished(f);
                }
            }
        }
        onRunningChanged: if (!running) dlRestart.restart()
    }
    Timer { id: dlRestart; interval: 5000; onTriggered: dlWatch.running = true }

    // ---------- formatting ----------
    function fmtClock(ms: real): string {
        const s = Math.ceil(ms / 1000);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        const pad = n => (n < 10 ? "0" : "") + n;
        return h > 0 ? `${h}:${pad(m)}:${pad(sec)}` : `${m}:${pad(sec)}`;
    }
    function fmtDur(ms: real): string {
        const m = Math.round(ms / 60000);
        if (m < 1) return `${Math.round(ms / 1000)}s`;
        if (m < 60) return `${m}m`;
        const h = Math.floor(m / 60), r = m % 60;
        return r ? `${h}h ${r}m` : `${h}h`;
    }
    function fmtAgo(ms: real): string {
        const m = Math.floor((now - ms) / 60000);
        if (m < 1) return "just now";
        if (m < 60) return `${m}m ago`;
        const h = Math.floor(m / 60);
        if (h < 24) return `${h}h ago`;
        const d = Math.floor(h / 24);
        if (d === 1) return "yesterday";
        if (d < 7) return `${d} days ago`;
        return Qt.formatDate(new Date(ms), "d MMM");
    }
    function fmtUntil(e: var): string {
        if (!e) return "";
        if (e.start <= now) return `${fmtDur(e.end - now)} left`;
        return `in ${fmtDur(e.start - now)}`;
    }

    // ---------- parsing ----------
    // "10m", "1h30m", "90s", "25" (minutes), "1.5h", "10 min tea" → {secs, label}
    function parseDuration(spec: string): var {
        const toks = spec.trim().split(/\s+/).filter(t => t);
        let secs = 0, i = 0;
        const unit = u => /^h/.test(u) ? 3600 : /^s/.test(u) ? 1 : 60;
        for (; i < toks.length; i++) {
            const t = toks[i].toLowerCase();
            const parts = [];
            const re = /(\d+(?:\.\d+)?)(h|hr|hrs|hours?|m|mins?|minutes?|s|secs?|seconds?)?/g;
            let mt;
            while ((mt = re.exec(t)) !== null) {
                if (mt[0] === "") { re.lastIndex++; continue; }
                parts.push(mt);
            }
            if (!parts.length || parts.map(p => p[0]).join("") !== t) {
                // "10 min": a bare unit word after a number
                if (/^(h|hr|hrs|hours?|m|mins?|minutes?|s|secs?|seconds?)$/.test(t) && i > 0)
                    continue;
                break;
            }
            for (const p of parts) {
                const nextUnit = !p[2] && toks[i + 1] && /^(h|hr|hrs|hours?|m|mins?|minutes?|s|secs?|seconds?)$/i.test(toks[i + 1]) ? toks[i + 1].toLowerCase() : "";
                secs += parseFloat(p[1]) * unit(p[2] || nextUnit || "m");
            }
        }
        return { secs: Math.round(secs), label: toks.slice(i).join(" ") };
    }

    // "5pm Team call", "tomorrow 9:30 Dentist", "fri 3pm Review", "27 nov 10am Visa", "in 2h Call mom",
    // "17:30 Gym for 1h" → {start, end, title}
    function parseWhen(spec: string): var {
        let toks = spec.trim().split(/\s+/).filter(t => t);
        const base = new Date(now);
        let day = new Date(base.getFullYear(), base.getMonth(), base.getDate());
        let explicitDay = false;
        let start = null;
        let durMin = 30;
        const days = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
        const months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];

        const take = () => toks.shift();
        const peek = (k = 0) => (toks[k] ?? "").toLowerCase();

        if (peek() === "in") {
            take();
            const d = parseDuration(toks.join(" "));
            if (d.secs > 0) {
                start = new Date(now + d.secs * 1000);
                toks = d.label ? d.label.split(/\s+/) : [];
            }
        } else {
            for (let guard = 0; guard < 4 && toks.length; guard++) {
                const w = peek();
                if (w === "today") { take(); explicitDay = true; continue; }
                if (w === "tomorrow" || w === "tmrw") { take(); day.setDate(day.getDate() + 1); explicitDay = true; continue; }
                if (w === "on" || w === "at") { take(); continue; }
                const di = days.findIndex(d => w.startsWith(d) && w.length <= 9);
                if (di >= 0 && /^[a-z]+$/.test(w)) {
                    take();
                    let diff = (di - day.getDay() + 7) % 7;
                    if (diff === 0) diff = 7;
                    day.setDate(day.getDate() + diff);
                    explicitDay = true;
                    continue;
                }
                // "27 nov" / "nov 27"
                const m1 = months.findIndex(m => peek(1).startsWith(m));
                const m0 = months.findIndex(m => w.startsWith(m));
                if (/^\d{1,2}$/.test(w) && m1 >= 0) {
                    const n = parseInt(take()); take();
                    day = new Date(base.getFullYear(), m1, n);
                    if (day < new Date(base.getFullYear(), base.getMonth(), base.getDate())) day.setFullYear(day.getFullYear() + 1);
                    explicitDay = true;
                    continue;
                }
                if (m0 >= 0 && /^\d{1,2}$/.test(peek(1))) {
                    take(); const n = parseInt(take());
                    day = new Date(base.getFullYear(), m0, n);
                    if (day < new Date(base.getFullYear(), base.getMonth(), base.getDate())) day.setFullYear(day.getFullYear() + 1);
                    explicitDay = true;
                    continue;
                }
                // time: 5pm, 5:30pm, 17:30, 5 pm
                let tm = w.match(/^(\d{1,2})(?::(\d{2}))?(am|pm)?$/);
                if (tm && (tm[2] || tm[3] || ["am", "pm"].includes(peek(1)))) {
                    take();
                    let ap = tm[3];
                    if (!ap && ["am", "pm"].includes(peek())) ap = take().toLowerCase();
                    let h = parseInt(tm[1]);
                    const mi = parseInt(tm[2] ?? "0");
                    if (ap === "pm" && h < 12) h += 12;
                    if (ap === "am" && h === 12) h = 0;
                    start = new Date(day.getFullYear(), day.getMonth(), day.getDate(), h, mi);
                    if (!explicitDay && start.getTime() < now) start.setDate(start.getDate() + 1);
                    break;
                }
                break;
            }
        }
        // optional "for 1h" anywhere after the time
        const fi = toks.findIndex(t => t.toLowerCase() === "for");
        if (fi >= 0) {
            const d = parseDuration(toks.slice(fi + 1).join(" "));
            if (d.secs > 0) {
                durMin = d.secs / 60;
                toks = toks.slice(0, fi).concat(d.label ? d.label.split(/\s+/) : []);
            }
        }
        if (!start)
            return null;
        return { start: start.getTime(), end: start.getTime() + durMin * 60000, title: toks.join(" ") || "Event" };
    }

    // ---------- actions ----------
    function startTimer(spec: string): string {
        const p = parseDuration(spec);
        if (p.secs <= 0)
            return "Could not read a duration, try e.g. 10m or 1h30m";
        store.timers = timers.concat([{ id: Date.now(), label: p.label, end: Date.now() + p.secs * 1000, dur: p.secs * 1000, pausedLeft: -1 }]);
        return `Timer ${fmtDur(p.secs * 1000)} started`;
    }
    function togglePause(id: real): void {
        store.timers = timers.map(t => t.id !== id ? t : t.pausedLeft >= 0
            ? Object.assign({}, t, { end: Date.now() + t.pausedLeft, pausedLeft: -1 })
            : Object.assign({}, t, { pausedLeft: Math.max(0, t.end - Date.now()) }));
    }
    function cancelTimer(id: real): void {
        store.timers = timers.filter(t => t.id !== id);
    }
    function addMinute(id: real): void {
        store.timers = timers.map(t => t.id !== id ? t : t.pausedLeft >= 0
            ? Object.assign({}, t, { pausedLeft: t.pausedLeft + 60000, dur: t.dur + 60000 })
            : Object.assign({}, t, { end: t.end + 60000, dur: t.dur + 60000 }));
    }
    function addEvent(spec: string): string {
        const e = parseWhen(spec);
        if (!e)
            return "Could not read a time, try e.g. 'tomorrow 9:30 Dentist'";
        e.id = `local-${Date.now()}`;
        e.source = "local";
        e.allDay = false;
        store.localEvents = (store.localEvents ?? []).filter(x => x.end > Date.now()).concat([e]);
        return `Added "${e.title}" ${Qt.formatDateTime(new Date(e.start), "ddd d MMM, h:mm AP")}`;
    }
    function removeEvent(id: string): void {
        store.localEvents = (store.localEvents ?? []).filter(x => x.id !== id);
    }
    function refreshCalendar(): void {
        refresher.running = true;
    }

    // ---------- tick: finish timers, alert events ----------
    function tick(): void {
        now = Date.now();
        const done = timers.filter(t => t.pausedLeft < 0 && t.end <= now);
        if (done.length) {
            store.timers = timers.filter(t => !done.includes(t));
            for (const t of done) {
                timerDone(t);
                Quickshell.execDetached(["pw-play", alarmSound]);
                Quickshell.execDetached(["notify-send", "-a", "Timer", "-u", "critical", "-i", "alarm", t.label ? `${t.label} — time's up` : "Time's up", `${fmtDur(t.dur)} timer finished`]);
            }
        }
        const seen = Object.assign({}, store.alerted ?? {});
        let changed = false;
        for (const e of allEvents.slice(0, 5)) {
            const until = e.start - now;
            if (until <= 5 * 60000 && until > 60000 && !seen[e.id + ":5"]) {
                seen[e.id + ":5"] = now; changed = true;
                eventAlert(e, false);
                Quickshell.execDetached(["pw-play", bellSound]);
                Quickshell.execDetached(["notify-send", "-a", "Calendar", "-i", "event", e.title, `Starts ${fmtUntil(e)}${e.location ? " · " + e.location : ""}`]);
            } else if (until <= 0 && until > -60000 && !seen[e.id + ":0"]) {
                seen[e.id + ":0"] = now; changed = true;
                eventAlert(e, true);
                Quickshell.execDetached(["pw-play", bellSound]);
            }
        }
        if (changed) {
            // forget alerts older than a day
            for (const k of Object.keys(seen))
                if (now - seen[k] > 86400000) delete seen[k];
            store.alerted = seen;
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.tick()
    }

    // refresh Google events when the internet comes back
    Process {
        id: netWatch
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("Connectivity is now 'full'") !== -1)
                    netBack.restart();
            }
        }
        onRunningChanged: if (!running) netWatchRestart.restart()
    }
    Timer { id: netWatchRestart; interval: 10000; onTriggered: netWatch.running = true }
    Timer { id: netBack; interval: 4000; onTriggered: root.refreshCalendar() }

    Process {
        id: refresher
        command: [root.home + "/.local/bin/island-calendar"]
    }

    // ---------- storage ----------
    FileView {
        path: root.home + "/.local/state/caelestia/island.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: store
            property var timers: []
            property var localEvents: []
            property var alerted: ({})
            property var history: []
            property var shelf: []
        }
    }

    FileView {
        path: root.home + "/.local/state/caelestia/calendar-events.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: gcal
            property var events: []
            property real updated: 0
        }
    }

    IpcHandler {
        target: "island"

        function timer(spec: string): string {
            return root.startTimer(spec);
        }
        function cancelTimers(): void {
            store.timers = [];
        }
        function event(spec: string): string {
            return root.addEvent(spec);
        }
        function refreshCalendar(): void {
            root.refreshCalendar();
        }
        function clearShelf(): void {
            root.clearShelf();
        }
        function shelf(item: string): string {
            const isPath = item.startsWith("/") || item.startsWith("~/");
            const path = item.replace(/^~\//, root.home + "/");
            const n = isPath ? root.addToShelf(["file://" + path], "") : root.addToShelf([], item);
            return n ? "Added to shelf" : "Already on shelf";
        }
        function list(): string {
            const t = root.timers.map(x => `timer ${root.fmtClock(root.left(x))} ${x.label}`);
            const e = root.allEvents.slice(0, 8).map(x => `${Qt.formatDateTime(new Date(x.start), "ddd d MMM h:mm AP")}  ${x.title} (${x.source})`);
            return t.concat(e).join("\n") || "nothing scheduled";
        }
    }
}
