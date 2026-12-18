// LOCAL PATCH: native "top bar" tab — the Dynamic Island grown out of the top frame.
// Idle: clock + date (click → dashboard). Notification: expands into a card.
// 2026-11-26 (vorssaint-inspired): music strip = cover in the round end, title, clock, live cava bars
// that turn into play/pause on hover; horizontal swipe skips tracks with a nudge; hover grows the capsule;
// short "notices" (new song, charging, Bluetooth device, Caps Lock) appear and return to rest.
pragma ComponentBehavior: Bound

import HyprDuo.State
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import HyprDuo.Config
import HyprDuo.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    readonly property bool shouldBeActive: !screenState.dashboard && !screenState.commandBar // LOCAL PATCH: command bar takes its place
    property real offsetScale: shouldBeActive ? 0 : 1

    visible: offsetScale < 1
    anchors.topMargin: (-implicitHeight - 5) * offsetScale
    opacity: 1 - offsetScale
    clip: true

    Behavior on offsetScale {
        Anim {}
    }

    // ---- state ----
    readonly property var notifs: Notifs.popups.filter(n => !n.closed)
    readonly property var notif: notifs.length > 0 ? notifs[notifs.length - 1] : null
    readonly property var player: Players.active
    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool expanded: notif !== null
    readonly property bool hovered: hover.hovered

    // activities (services/Activities.qml): AI agent, timer, calendar countdown
    readonly property var tmr: Activities.timer
    readonly property var ev: Activities.eventSoon ? Activities.nextEvent : null
    readonly property var agent: Activities.agents.length ? Activities.agents[0] : null
    readonly property var dls: Activities.downloads
    readonly property int activityCount: (playing ? 1 : 0) + (tmr ? 1 : 0) + (ev ? 1 : 0) + (agent ? 1 : 0) + (dls.length ? 1 : 0)
    readonly property bool resting: activityCount === 0
    // only one activity is shown in full; the others collapse to an icon (hover shows everything)
    readonly property string primary: tmr ? "timer"
        : ev && (Activities.eventLive || ev.start - Activities.now <= 10 * 60000) ? "event"
        : playing ? "music"
        : agent ? "agent"
        : ev ? "event"
        : dls.length ? "download" : ""
    readonly property real titleMax: activityCount > 1 ? 130 : 190
    readonly property color timerTint: "#FF9F0A"
    readonly property color claudeTint: "#D97757"

    // lyrics (caelestia's Lyrics service; same binding trick as the dashboard's LyricList)
    readonly property var _lyricsTrack: {
        const p = Players.active;
        if (p)
            Lyrics.setTrack(p.trackArtist, p.trackTitle, p.trackAlbum, p.length);
        else
            Lyrics.clearTrack();
        return 0;
    }
    readonly property int lyricIndex: playing && Lyrics.hasLyrics ? Lyrics.indexForTime(player?.position ?? 0) : -1
    readonly property string lyricLine: lyricIndex >= 0 ? (Lyrics.lyrics[lyricIndex] ?? "").trim() : ""
    Timer {
        running: root.playing && Lyrics.hasLyrics
        interval: 350
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // visualiser levels, polled while playing (binding straight to Audio.cava.values stayed flat)
    property var levels: []
    Timer {
        running: root.playing && root.visible
        interval: 40
        repeat: true
        onTriggered: root.levels = Array.from(Audio.cava.values)
        onRunningChanged: if (!running) root.levels = []
    }

    readonly property bool noticing: notice !== null && !expanded
    readonly property date clockDate: clock.date
    readonly property string batTimeText: {
        const t = UPower.displayDevice.timeToEmpty;
        return t > 0 ? `${Math.floor(t / 3600)}h ${Math.floor(t % 3600 / 60)}m left` : "On battery";
    }

    // hover peek: rest on the island a moment and it opens into a small card
    property bool peeking: false
    Timer { id: peekDelay; interval: 350; onTriggered: root.peeking = root.hovered && !root.expanded && !root.noticing }
    onHoveredChanged: {
        if (hovered)
            peekDelay.restart();
        else {
            peekDelay.stop();
            peeking = false;
        }
    }
    onExpandedChanged: if (expanded) peeking = false
    onPeekingChanged: if (peeking) peekCol.openDefault()
    onNoticingChanged: if (noticing) peeking = false

    readonly property real grow: hovered && !expanded && !noticing && !peeking ? 1 : 0
    readonly property real stripH: 36 + grow * 4

    implicitWidth: expanded ? 420
        : noticing ? Math.max(noticeRow.implicitWidth + 30, 280)
        : peeking ? 680
        : idleRow.implicitWidth + (primary === "music" ? 22 : 36) + grow * 12
    implicitHeight: expanded ? notifCol.implicitHeight + 24 : noticing ? 42 : peeking ? peekCol.implicitHeight + 24 : stripH

    Behavior on implicitWidth {
        Anim { type: Anim.DefaultSpatial }
    }
    Behavior on implicitHeight {
        Anim { type: Anim.DefaultSpatial }
    }

    HoverHandler { id: hover }

    // pause auto-hide while hovering a notification
    Binding {
        when: root.expanded && root.hovered
        target: root.notif?.timer ?? null
        property: "running"
        value: false
        restoreMode: Binding.RestoreNone
    }
    Connections {
        target: hover
        function onHoveredChanged(): void {
            if (!hover.hovered && root.notif)
                root.notif.timer.restart();
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    ServiceRef { service: Audio.cava }

    // ===== notices =====
    // {icon, tint, title, sub, value, meter (0..1 or -1), art}
    property var notice: null
    property bool ready: false

    function showNotice(n: var): void {
        if (!ready)
            return;
        notice = n;
        noticeTimer.interval = n.hold ?? 2800;
        noticeTimer.restart();
    }

    Timer { interval: 3000; running: true; onTriggered: root.ready = true }
    Timer { id: noticeTimer; interval: 2800; onTriggered: root.notice = null }

    // new song
    readonly property string trackKey: playing ? `${player?.trackTitle ?? ""}|${player?.trackArtist ?? ""}` : ""
    onTrackKeyChanged: {
        if (trackKey !== "" && (player?.trackTitle ?? "") !== "")
            songNoticeDelay.restart(); // art often lands just after the title
    }
    Timer {
        id: songNoticeDelay
        interval: 400
        onTriggered: root.showNotice({ icon: "music_note", tint: Colours.palette.m3primary, title: root.player?.trackTitle ?? "", sub: root.player?.trackArtist ?? "", value: "", meter: -1, art: root.player?.trackArtUrl ?? "" })
    }

    // charging
    readonly property bool hasBattery: UPower.displayDevice.isLaptopBattery
    readonly property int batPct: Math.round(UPower.displayDevice.percentage * 100)
    readonly property bool charging: [UPowerDeviceState.Charging, UPowerDeviceState.PendingCharge, UPowerDeviceState.FullyCharged].includes(UPower.displayDevice.state)
    onChargingChanged: {
        if (hasBattery)
            showNotice({ icon: charging ? "bolt" : "battery_5_bar", tint: charging ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant, title: charging ? "Charging" : "On battery", sub: "", value: `${batPct}%`, meter: batPct / 100, art: "" });
    }

    // Bluetooth devices connecting / disconnecting
    readonly property var btConnected: Bluetooth.devices.values.filter(d => d.connected)
    property var btPrev: []
    onBtConnectedChanged: {
        const now = btConnected.map(d => d.address);
        if (ready) {
            const added = btConnected.find(d => !btPrev.includes(d.address));
            const removed = btPrev.find(a => !now.includes(a));
            if (added)
                showNotice({ icon: Icons.getBluetoothIcon(added.icon ?? ""), tint: Colours.palette.m3primary, title: added.name, sub: "Connected", value: added.batteryAvailable ? `${Math.round(added.battery * 100)}%` : "", meter: added.batteryAvailable ? added.battery : -1, art: "" });
            else if (removed)
                showNotice({ icon: "bluetooth_disabled", tint: Colours.palette.m3onSurfaceVariant, title: Bluetooth.devices.values.find(d => d.address === removed)?.name ?? "Bluetooth device", sub: "Disconnected", value: "", meter: -1, art: "" });
        }
        btPrev = now;
    }

    // Caps Lock
    readonly property bool caps: Hypr.capsLock
    Connections {
        target: Activities
        function onTimerDone(t: var): void {
            root.showNotice({ icon: "alarm", tint: root.timerTint, title: t.label || "Time's up", sub: `${Activities.fmtDur(t.dur)} timer finished`, value: "", meter: -1, art: "", hold: 7000 });
        }
        function onEventAlert(e: var, starting: bool): void {
            root.showNotice({ icon: "event", tint: Colours.palette.m3tertiary, title: e.title, sub: starting ? "Starting now" : `Starts ${Activities.fmtUntil(e)}${e.location ? " · " + e.location : ""}`, value: Qt.formatDateTime(new Date(e.start), "h:mm AP"), meter: -1, art: "", hold: 6000 });
        }
        function onDownloadFinished(d: var): void {
            root.showNotice({ icon: "download_done", tint: Colours.palette.m3secondary, title: d.name, sub: `Downloaded · ${Activities.fmtBytes(d.size)} · click to open`, value: "", meter: -1, art: "", hold: 6000, open: d.path });
        }
        function onAgentFinished(a: var): void {
            root.showNotice({ icon: "auto_awesome", tint: root.claudeTint, title: a.title, sub: `Claude finished · ${Activities.fmtDur(a.dur * 1000)} · ${Activities.fmtTokens(a.turnOut)} tokens`, value: a.project, meter: -1, art: "", hold: 6000 });
        }
    }

    onCapsChanged: showNotice({ icon: "keyboard_capslock", tint: caps ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant, title: caps ? "Caps Lock on" : "Caps Lock off", sub: "", value: "", meter: -1, art: "" })

    // swipe (two-finger horizontal) on the music strip → next / previous, with a nudge
    property real swipeAcc: 0
    WheelHandler {
        enabled: root.playing && !root.expanded
        acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
        orientation: Qt.Horizontal
        onWheel: e => {
            root.swipeAcc += e.angleDelta.x;
            if (Math.abs(root.swipeAcc) >= 240) {
                const next = root.swipeAcc < 0;
                if (next) root.player?.next(); else root.player?.previous();
                nudge.dir = next ? -1 : 1;
                nudge.restart();
                root.swipeAcc = 0;
            }
            swipeReset.restart();
        }
    }
    Timer { id: swipeReset; interval: 300; onTriggered: root.swipeAcc = 0 }
    SequentialAnimation {
        id: nudge
        property real dir: 1
        NumberAnimation { target: idleRow; property: "nudgeX"; to: 10 * nudge.dir; duration: 110; easing.type: Easing.OutCubic }
        NumberAnimation { target: idleRow; property: "nudgeX"; to: 0; duration: 260; easing.type: Easing.OutBack }
    }

    // ---------- idle: clock, or the music strip ----------
    RowLayout {
        id: idleRow

        property real nudgeX: 0

        x: (root.primary === "music" && !root.peeking ? 6 : (root.width - implicitWidth) / 2) + nudgeX
        y: (Math.min(root.height, root.peeking ? 36 : root.stripH) - height) / 2 - 1
        spacing: 10
        opacity: root.expanded || root.noticing || root.peeking ? 0 : 1
        visible: opacity > 0

        Behavior on opacity {
            Anim {}
        }

        // cover in the round end, concentric with the capsule
        StyledClippingRect {
            visible: root.playing
            implicitWidth: (root.primary === "music" ? 26 : 20) + root.grow * 2
            implicitHeight: implicitWidth
            radius: implicitWidth / 2
            color: Colours.palette.m3tertiaryContainer
            MaterialIcon {
                anchors.centerIn: parent
                visible: coverImg.status !== Image.Ready
                text: "music_note"
                color: Colours.palette.m3onTertiaryContainer
                fontStyle: Tokens.font.icon.small
            }
            Image { id: coverImg; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: root.player?.trackArtUrl ?? "" }
        }

        // title (artist joins it while hovered)
        StyledText {
            visible: root.playing && root.primary === "music"
            Layout.maximumWidth: root.hovered ? 300 : root.lyricLine ? root.titleMax + 70 : root.titleMax
            elide: Text.ElideRight
            text: root.hovered && root.player?.trackArtist ? `${root.player.trackTitle} — ${root.player.trackArtist}` : (root.lyricLine || (root.player?.trackTitle ?? ""))
            font: !root.hovered && root.lyricLine !== "" ? Tokens.font.label.builders.large.weight(Font.Normal).build() : Tokens.font.label.large
            color: Colours.palette.m3onSurface
        }

        // ---- AI agent: Claude Code working ----
        RowLayout {
            visible: !!root.agent
            spacing: 6
            MaterialIcon {
                text: "auto_awesome"
                color: root.claudeTint
                fill: 1
                fontStyle: Tokens.font.icon.small
                SequentialAnimation on opacity {
                    running: !!root.agent
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            }
            StyledText {
                visible: root.primary === "agent"
                Layout.maximumWidth: root.hovered ? 260 : 190
                elide: Text.ElideRight
                text: Activities.agents.length > 1 ? `${Activities.agents.length} agents working` : (root.agent?.title ?? "")
                font: Tokens.font.label.large
                color: Colours.palette.m3onSurface
            }
            StyledText {
                visible: root.primary === "agent"
                text: root.agent ? Activities.fmtDur(Activities.now - root.agent.since) : ""
                font: Tokens.font.label.medium
                color: root.claudeTint
            }
        }

        // ---- timer: ring + countdown (click pause/resume, right-click cancel) ----
        RowLayout {
            visible: !!root.tmr
            spacing: 6
            readonly property real leftMs: root.tmr ? Activities.left(root.tmr) : 0
            readonly property bool paused: (root.tmr?.pausedLeft ?? -1) >= 0
            CircularProgress {
                implicitSize: 18
                strokeWidth: 3
                spacing: 0
                fgColour: root.timerTint
                bgColour: Qt.alpha(root.timerTint, 0.22)
                value: root.tmr ? parent.leftMs / root.tmr.dur : 0
            }
            StyledText {
                text: Activities.fmtClock(parent.leftMs)
                font: Tokens.font.title.small
                color: root.timerTint
                opacity: parent.paused ? 0.55 : 1
            }
            StyledText {
                visible: !!root.tmr?.label
                Layout.maximumWidth: 140
                elide: Text.ElideRight
                text: root.tmr?.label ?? ""
                font: Tokens.font.label.large
                color: Colours.palette.m3onSurfaceVariant
            }
            MaterialIcon {
                visible: parent.paused
                text: "pause"
                color: root.timerTint
                fontStyle: Tokens.font.icon.small
            }
            TapHandler { onTapped: Activities.togglePause(root.tmr.id) }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: Activities.cancelTimer(root.tmr.id) }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }

        // ---- calendar countdown: next event within the hour, or under way ----
        RowLayout {
            visible: !!root.ev
            spacing: 6
            StyledRect {
                implicitWidth: 8; implicitHeight: 8; radius: 4
                color: Activities.eventLive ? Colours.palette.m3error : Colours.palette.m3tertiary
            }
            StyledText {
                visible: root.primary === "event"
                Layout.maximumWidth: root.hovered ? 240 : 190
                elide: Text.ElideRight
                text: root.ev?.title ?? ""
                font: Tokens.font.label.large
                color: Colours.palette.m3onSurface
            }
            StyledText {
                visible: root.primary === "event"
                text: Activities.fmtUntil(root.ev)
                font: Tokens.font.label.medium
                color: Activities.eventLive ? Colours.palette.m3error : Colours.palette.m3tertiary
            }
        }

        // ---- downloads in progress ----
        RowLayout {
            visible: root.dls.length > 0
            spacing: 6
            MaterialIcon {
                text: "downloading"
                color: Colours.palette.m3secondary
                fontStyle: Tokens.font.icon.small
                SequentialAnimation on opacity {
                    running: root.dls.length > 0
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.4; duration: 600 }
                    NumberAnimation { to: 1; duration: 600 }
                }
            }
            StyledText {
                visible: root.primary === "download"
                text: root.dls.length > 1 ? `${root.dls.length} downloads` : Activities.fmtBytes(root.dls[0]?.size ?? 0)
                font: Tokens.font.label.large
                color: Colours.palette.m3onSurface
            }
            StyledText {
                visible: root.primary === "download"
                text: `${Activities.fmtBytes(root.dls.reduce((a, d) => a + d.speed, 0))}/s`
                font: Tokens.font.label.medium
                color: Colours.palette.m3secondary
            }
        }

        StyledRect { visible: !root.resting; implicitWidth: 1; implicitHeight: 14; color: Colours.palette.m3outlineVariant }

        StyledText {
            text: Qt.formatTime(clock.date, "h:mm AP")
            font: root.resting ? Tokens.font.title.small : Tokens.font.label.large
            color: root.resting ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
        }
        StyledRect { visible: root.resting; implicitWidth: 4; implicitHeight: 4; radius: 2; color: Colours.palette.m3primary }
        StyledText {
            visible: root.resting
            text: Qt.formatDate(clock.date, "ddd d MMM")
            font: Tokens.font.body.medium
            color: Colours.palette.m3onSurfaceVariant
        }
        MaterialIcon {
            visible: PersistentState.doNotDisturb
            text: "do_not_disturb_on"
            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.small
        }


        // live bars at the other end; become play/pause under the pointer
        Item {
            visible: root.playing
            implicitWidth: 24
            implicitHeight: 22

            Row {
                anchors.centerIn: parent
                spacing: 2
                height: 16
                opacity: barsHover.hovered ? 0 : 1
                Behavior on opacity { Anim {} }
                Repeater {
                    model: 5
                    StyledRect {
                        required property int index
                        readonly property real level: Math.max(0, Math.min(1, root.levels[index * 3 + 2] || 0))
                        y: (16 - height) / 2
                        width: 3
                        height: 3 + level * 13
                        radius: 1.5
                        color: Colours.palette.m3primary
                    }
                }
            }
            MaterialIcon {
                anchors.centerIn: parent
                opacity: barsHover.hovered ? 1 : 0
                Behavior on opacity { Anim {} }
                text: root.player?.isPlaying ? "pause" : "play_arrow"
                color: Colours.palette.m3primary
                fill: 1
                fontStyle: Tokens.font.icon.medium
            }
            HoverHandler { id: barsHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.player?.togglePlaying() }
        }
    }

    // ---------- notice: one row from round end to round end ----------
    RowLayout {
        id: noticeRow

        readonly property var n: root.notice

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 7
        anchors.rightMargin: 16
        spacing: 10
        opacity: root.noticing ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { Anim {} }

        StyledClippingRect {
            implicitWidth: 28
            implicitHeight: 28
            radius: 14
            color: noticeRow.n?.art ? Colours.palette.m3tertiaryContainer : Qt.alpha(noticeRow.n?.tint ?? Colours.palette.m3primary, 0.18)
            MaterialIcon {
                anchors.centerIn: parent
                visible: noticeArt.status !== Image.Ready
                text: noticeRow.n?.icon ?? ""
                color: noticeRow.n?.tint ?? Colours.palette.m3primary
                fill: 1
                fontStyle: Tokens.font.icon.small
            }
            Image { id: noticeArt; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: noticeRow.n?.art ?? "" }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: -2
            StyledText {
                Layout.fillWidth: true
                Layout.maximumWidth: 260
                elide: Text.ElideRight
                text: noticeRow.n?.title ?? ""
                font: Tokens.font.label.large
                color: Colours.palette.m3onSurface
            }
            StyledText {
                Layout.fillWidth: true
                Layout.maximumWidth: 260
                visible: text !== ""
                elide: Text.ElideRight
                text: noticeRow.n?.sub ?? ""
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }

        // meter + value at the far end
        StyledRect {
            visible: (noticeRow.n?.meter ?? -1) >= 0
            implicitWidth: 46
            implicitHeight: 5
            radius: 2.5
            color: Colours.palette.m3surfaceContainerHighest
            StyledRect {
                width: parent.width * Math.max(0, Math.min(1, noticeRow.n?.meter ?? 0))
                height: parent.height
                radius: 2.5
                color: noticeRow.n?.tint ?? Colours.palette.m3primary
            }
        }
        StyledText {
            visible: text !== ""
            text: noticeRow.n?.value ?? ""
            font: Tokens.font.label.large
            color: noticeRow.n?.tint ?? Colours.palette.m3primary
        }
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        enabled: !root.expanded
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.noticing && root.notice?.open) {
                Quickshell.execDetached(["xdg-open", root.notice.open]);
                root.notice = null;
            } else {
                root.screenState.dashboard = true;
            }
        }
    }

    // ---------- opened island (hover) — vorssaint-style pages ----------
    IslandPages {
        id: peekCol

        island: root
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        anchors.topMargin: 10
        opacity: root.peeking ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { Anim {} }
    }

    // ---------- drag files / links / text onto the island → Shelf ----------
    DropArea {
        id: islandDrop
        z: 10
        anchors.fill: parent
        keys: ["text/uri-list", "text/plain"]
        onEntered: {
            dragClose.stop();
            root.peeking = true;
            peekCol.page = "shelf";
            peekCol.externalDrag = true;
        }
        onExited: {
            peekCol.externalDrag = false;
            dragClose.interval = 700;
            dragClose.restart();
        }
        onDropped: d => {
            Activities.addToShelf(d.hasUrls ? d.urls : [], d.hasText ? d.text : "");
            d.acceptProposedAction();
            peekCol.externalDrag = false;
            dragClose.interval = 2200;
            dragClose.restart();
        }
    }
    Timer {
        id: dragClose
        onTriggered: if (!root.hovered) root.peeking = false
    }

    // ---------- notification card ----------
    ColumnLayout {
        id: notifCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 10
        opacity: root.expanded ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            Anim {}
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            StyledClippingRect {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 44
                implicitHeight: 44
                radius: Tokens.rounding.medium
                color: Colours.palette.m3secondaryContainer

                Image {
                    id: nimg
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    source: root.notif?.image ? Qt.resolvedUrl(root.notif.image) : root.notif?.appIcon ? Quickshell.iconPath(root.notif.appIcon, true) : ""
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: nimg.status !== Image.Ready
                    text: "notifications"
                    color: Colours.palette.m3onSecondaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                RowLayout {
                    Layout.fillWidth: true
                    StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.notif?.appName || "Notification"; font: Tokens.font.label.medium; color: Colours.palette.m3primary }
                    StyledText { visible: root.notifs.length > 1; text: "+" + (root.notifs.length - 1); font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant }
                    StyledText { text: root.notif?.timeStr ?? ""; font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant }
                }
                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.notif?.summary ?? ""; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                StyledText {
                    Layout.fillWidth: true
                    visible: !!root.notif?.body
                    text: root.notif?.body ?? ""
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 28
                implicitHeight: 28
                MaterialIcon { anchors.centerIn: parent; text: "close"; color: Colours.palette.m3onSurfaceVariant; fontStyle: Tokens.font.icon.small }
                StateLayer { anchors.fill: parent; radius: 14; onClicked: root.notif?.close() }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: (root.notif?.actions.length ?? 0) > 0
            spacing: 6

            Repeater {
                model: root.notif?.actions ?? []

                StyledRect {
                    id: act
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 17
                    color: Colours.palette.m3secondaryContainer
                    StyledText { anchors.centerIn: parent; text: act.modelData.text; font: Tokens.font.label.large; color: Colours.palette.m3onSecondaryContainer }
                    StateLayer { anchors.fill: parent; radius: parent.radius; onClicked: act.modelData.invoke() }
                }
            }
        }
    }

    // click the card body: default action, else dismiss the popup
    TapHandler {
        enabled: root.expanded
        onTapped: {
            const a = root.notif?.actions ?? [];
            const def = a.find(x => x.identifier === "default") ?? (a.length === 1 ? a[0] : null);
            if (def)
                def.invoke();
            else if (root.notif)
                root.notif.popup = false;
        }
    }
}
