// LOCAL PATCH (2026-11-26): the state IslandPages reads, for hosts other than the island itself
// (the top dashboard). Mirrors what modules/topbar/Wrapper.qml exposes.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import HyprDuo.Config
import HyprDuo.Services
import qs.components
import qs.services

Item {
    id: root

    required property ScreenState screenState
    property bool active: true // poll lyrics/levels only while shown

    readonly property var screen: screenState.modelData
    readonly property var player: Players.active
    readonly property bool playing: player?.isPlaying ?? false

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date clockDate: clock.date

    // battery
    readonly property bool hasBattery: UPower.displayDevice.isLaptopBattery
    readonly property int batPct: Math.round(UPower.displayDevice.percentage * 100)
    readonly property bool charging: [UPowerDeviceState.Charging, UPowerDeviceState.PendingCharge, UPowerDeviceState.FullyCharged].includes(UPower.displayDevice.state)
    readonly property string batTimeText: {
        const t = UPower.displayDevice.timeToEmpty;
        return t > 0 ? `${Math.floor(t / 3600)}h ${Math.floor(t % 3600 / 60)}m left` : "On battery";
    }

    // lyrics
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
        running: root.active && root.player !== null
        interval: 350
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // visualiser
    ServiceRef { service: Audio.cava }
    property var levels: []
    Timer {
        running: root.active && root.playing
        interval: 40
        repeat: true
        onTriggered: root.levels = Array.from(Audio.cava.values)
        onRunningChanged: if (!running) root.levels = []
    }

    // which page to open on
    readonly property var tmr: Activities.timer
    readonly property var ev: Activities.eventSoon ? Activities.nextEvent : null
    readonly property var agent: Activities.agents.length ? Activities.agents[0] : null
    readonly property string primary: tmr ? "timer"
        : ev && (Activities.eventLive || ev.start - Activities.now <= 10 * 60000) ? "event"
        : playing ? "music"
        : agent ? "agent"
        : ev ? "event"
        : Activities.downloads.length ? "download" : ""
}
