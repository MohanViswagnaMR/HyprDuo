// LOCAL PATCH (2026-11-26): the opened Dynamic Island, after vorssaint's notch island.
// No page titles: a top row of coloured section buttons (left) and the page's own controls (right),
// then the page. Pages: Home (clock, weather, volume/brightness levels, battery), Music (haloed cover,
// lyrics, scrubber, controls), Calendar (week strip + agenda), Timer (big clock, presets), AI (Claude
// sessions), Downloads (active + recent files). Opens on the page of the island's primary activity.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import HyprDuo.Config
import HyprDuo.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property var island // topbar Wrapper: player, playing, lyricIndex, levels, tints, battery…

    property string page: "home"
    property bool externalDrag: false // the island's own drop area is over us (shelf highlight)
    readonly property real pageHeight: page === "music" ? 360 : 184

    readonly property var player: island.player
    readonly property bool hasTrack: !!player && (player.trackTitle ?? "") !== ""

    readonly property var sections: [
        { id: "home", icon: "home", tint: Colours.palette.m3primary, show: true },
        { id: "music", icon: "music_note", tint: "#FF5C8A", show: hasTrack || Activities.history.length > 0 },
        { id: "calendar", icon: "calendar_month", tint: "#FF6B5E", show: true },
        { id: "weather", icon: "partly_cloudy_day", tint: "#5AC8FA", show: true },
        { id: "timer", icon: "timer", tint: "#FF9F0A", show: true },
        { id: "ai", icon: "auto_awesome", tint: "#D97757", show: true },
        { id: "system", icon: "monitor_heart", tint: "#34C759", show: true },
        { id: "shelf", icon: "inventory_2", tint: "#7D7AFF", show: true },
        { id: "clipboard", icon: "content_paste", tint: "#FFD60A", show: true },
        { id: "downloads", icon: "download", tint: "#4C9AFF", show: true }
    ].filter(x => x.show)
    readonly property var current: sections.find(x => x.id === page) ?? sections[0]

    function openDefault(): void {
        const map = { timer: "timer", event: "calendar", music: "music", agent: "ai", download: "downloads" };
        page = map[island.primary] ?? "home";
    }

    implicitHeight: 34 + 10 + pageHeight
    Behavior on implicitHeight { Anim { type: Anim.DefaultSpatial } }

    // ===================== top row =====================
    RowLayout {
        id: topRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 34
        spacing: 4

        Repeater {
            model: root.sections
            Item {
                id: sec
                required property var modelData
                readonly property bool on: root.page === modelData.id
                implicitWidth: 34
                implicitHeight: 34
                StyledRect {
                    anchors.fill: parent
                    radius: 17
                    color: sec.on ? Qt.alpha(sec.modelData.tint, 0.2) : "transparent"
                    Behavior on color { CAnim {} }
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    text: sec.modelData.icon
                    fill: sec.on ? 1 : 0
                    color: sec.on ? sec.modelData.tint : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.medium
                }
                StateLayer { anchors.fill: parent; radius: 17; onClicked: root.page = sec.modelData.id }
            }
        }

        Item { Layout.fillWidth: true }

        // the page's own controls
        Loader {
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: ({ home: homeCtl, music: musicCtl, shelf: shelfCtl, clipboard: clipCtl, calendar: calCtl, weather: weatherCtl, timer: timerCtl, ai: aiCtl, system: systemCtl, downloads: dlCtl })[root.page] ?? null
        }
    }

    Component {
        id: homeCtl
        Hint { text: Qt.formatDate(island.clockDate, "dddd") }
    }
    Component {
        id: musicCtl
        Hint { text: root.player?.identity ?? "" }
    }
    Component {
        id: calCtl
        RowLayout {
            spacing: 2
            Hint { text: Activities.allEvents.length ? `${Activities.allEvents.length} upcoming` : "" }
            RoundButton { icon: "sync"; act: () => Activities.refreshCalendar() }
            RoundButton { icon: "add"; act: () => { island.screenState.commandBar = true; Qt.callLater(() => Quickshell.execDetached(["hyprduo", "shell", "commandbar", "search", "event "])); } }
        }
    }
    Component {
        id: timerCtl
        RowLayout {
            spacing: 2
            Hint { text: Activities.timers.length > 1 ? `${Activities.timers.length} timers` : "" }
            RoundButton { visible: Activities.timers.length > 0; icon: "delete_sweep"; act: () => { for (const t of Activities.timers) Activities.cancelTimer(t.id); } }
        }
    }
    Component {
        id: aiCtl
        Hint { text: `Today · ${Activities.fmtTokens(Activities.agentTodayOut)} tokens written` }
    }
    Component {
        id: weatherCtl
        RowLayout {
            spacing: 2
            Hint { text: Weather.sunrise !== "--:--" ? `☀ ${Weather.sunrise}  ·  ☾ ${Weather.sunset}` : "" }
            RoundButton { icon: "refresh"; act: () => Weather.reload() }
        }
    }
    Component {
        id: systemCtl
        Hint { text: Cpu.name ?? "" }
    }
    Component {
        id: shelfCtl
        RowLayout {
            spacing: 2
            Hint { text: Activities.shelf.length ? `${Activities.shelf.length} on shelf` : "" }
            RoundButton { icon: "content_paste_go"; act: () => Activities.shelfFromClipboard() }
            RoundButton { visible: Activities.shelf.length > 0; icon: "delete_sweep"; act: () => Activities.clearShelf() }
        }
    }
    Component {
        id: clipCtl
        RowLayout {
            spacing: 2
            Hint { text: Activities.clips.length ? `${Activities.clips.length} recent` : "" }
            RoundButton { icon: "refresh"; act: () => Activities.loadClips() }
        }
    }
    Component {
        id: dlCtl
        RoundButton { icon: "folder_open"; act: () => Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/Downloads"]) }
    }

    // ===================== page =====================
    Item {
        id: pageArea

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: topRow.bottom
        anchors.topMargin: 10
        height: root.pageHeight

        Loader {
            id: pageLoader
            anchors.fill: parent
            sourceComponent: ({ home: homePage, music: musicPage, shelf: shelfPage, clipboard: clipboardPage, calendar: calendarPage, weather: weatherPage, timer: timerPage, ai: aiPage, system: systemPage, downloads: downloadsPage })[root.page] ?? homePage
            onSourceComponentChanged: fadeIn.restart()
            NumberAnimation { id: fadeIn; target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    // ----------------------------------------------------------- HOME
    Component {
        id: homePage
        RowLayout {
            spacing: 12

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 300
                ColumnLayout {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 22
                    spacing: 0
                    RowLayout {
                        spacing: 6
                        StyledText {
                            text: Qt.formatTime(island.clockDate, "h:mm AP").split(" ")[0]
                            font: Tokens.font.headline.builders.large.scale(1.55).weight(Font.Light).build()
                            color: Colours.palette.m3onSurface
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignBaseline
                            text: Qt.formatTime(island.clockDate, "AP")
                            font: Tokens.font.title.medium
                            color: Colours.palette.m3primary
                        }
                    }
                    StyledText { text: Qt.formatDate(island.clockDate, "d MMMM yyyy"); font: Tokens.font.body.large; color: Colours.palette.m3onSurfaceVariant }
                    RowLayout {
                        Layout.topMargin: 10
                        spacing: 6
                        MaterialIcon { text: Weather.icon; color: Colours.palette.m3secondary; fontStyle: Tokens.font.icon.medium }
                        StyledText { text: `${Weather.temp} · ${Weather.description}`; font: Tokens.font.body.medium; color: Colours.palette.m3onSurface }
                        StyledText { text: `feels ${Weather.feelsLike}`; font: Tokens.font.body.small; color: Colours.palette.m3onSurfaceVariant }
                    }
                }
            }

            ColumnLayout {
                Layout.preferredWidth: 270
                Layout.maximumWidth: 270
                Layout.fillWidth: false
                Layout.fillHeight: true
                spacing: 8

                Level {
                    icon: Audio.muted ? "volume_off" : Audio.volume < 0.35 ? "volume_down" : "volume_up"
                    value: Audio.volume
                    tint: Colours.palette.m3primary
                    onMoved: v => Audio.setVolume(v)
                    onIconClicked: { const a = Audio.sink?.audio; if (a) a.muted = !a.muted; }
                }
                Level {
                    readonly property var mon: Brightness.getMonitorForScreen(island.screen)
                    visible: !!mon
                    icon: "brightness_6"
                    value: mon?.brightness ?? 0
                    tint: Colours.palette.m3tertiary
                    onMoved: v => mon?.setBrightness(v)
                }
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: island.hasBattery
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10
                        CircularProgress {
                            implicitSize: 26; strokeWidth: 4; spacing: 0
                            fgColour: island.charging ? Colours.palette.m3primary : island.batPct <= 20 ? Colours.palette.m3error : Colours.palette.m3onSurface
                            bgColour: Qt.alpha(Colours.palette.m3onSurface, 0.1)
                            value: island.batPct / 100
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: -2
                            StyledText { text: `${island.batPct}%`; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                            StyledText {
                                text: island.charging ? "Charging" : island.batTimeText
                                font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant
                            }
                        }
                        MaterialIcon { visible: island.charging; text: "bolt"; fill: 1; color: Colours.palette.m3primary }
                    }
                }
            }
        }
    }

    // ----------------------------------------------------------- MUSIC (player + lyrics + recently played)
    Component {
        id: musicPage
        ColumnLayout {
            id: mp
            spacing: 12
            readonly property real coverSize: 136

            // ---- player ----
            Item {
                Layout.fillWidth: true
                implicitHeight: mp.coverSize

                // halo: the cover, blurred, behind it
                Item {
                    x: 10; y: 12
                    width: mp.coverSize - 20; height: mp.coverSize - 20
                    opacity: 0.75
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.6; autoPaddingEnabled: true }
                    Image { anchors.fill: parent; source: root.player?.trackArtUrl ?? ""; sourceSize.width: 64; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }
                ClippingRectangle {
                    id: cover
                    width: mp.coverSize; height: mp.coverSize
                    radius: mp.coverSize * 0.19
                    color: Colours.palette.m3tertiaryContainer
                    MaterialIcon { anchors.centerIn: parent; text: "music_note"; visible: art.status !== Image.Ready; color: Colours.palette.m3onTertiaryContainer; fontStyle: Tokens.font.icon.extraLarge }
                    Image { id: art; anchors.fill: parent; source: root.player?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }

                ColumnLayout {
                    anchors.left: cover.right
                    anchors.leftMargin: 20
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            StyledText { text: root.hasTrack ? (root.island.playing ? "NOW PLAYING" : "PAUSED") : "NOTHING PLAYING"; font: Tokens.font.label.small; color: "#FF5C8A" }
                            StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.player?.trackTitle || "—"; font: Tokens.font.title.large; color: Colours.palette.m3onSurface }
                            StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: [root.player?.trackArtist, root.player?.trackAlbum].filter(x => x).join(" · "); font: Tokens.font.body.medium; color: Colours.palette.m3onSurfaceVariant }
                        }
                        Row {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 3
                            height: 26
                            Repeater {
                                model: 6
                                Rectangle {
                                    required property int index
                                    readonly property real lv: Math.max(0, Math.min(1, island.levels[index * 4 + 3] || 0))
                                    width: 4; radius: 2
                                    height: 4 + lv * 22
                                    y: (26 - height) / 2
                                    color: "#FF5C8A"
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Item {
                        id: scrub
                        Layout.fillWidth: true
                        implicitHeight: 14
                        readonly property real len: root.player?.length ?? 0
                        readonly property real frac: len > 0 ? Math.min(1, (root.player?.position ?? 0) / len) : 0
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.alpha(Colours.palette.m3onSurface, 0.12) }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * scrub.frac; height: 4; radius: 2; color: Colours.palette.m3onSurface }
                        MouseArea {
                            anchors.fill: parent
                            enabled: (root.player?.canSeek ?? false) && scrub.len > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: e => root.player.position = Math.max(0, Math.min(1, e.x / width)) * scrub.len
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        StyledText { text: Activities.fmtClock((root.player?.position ?? 0) * 1000); font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant }
                        Item { Layout.fillWidth: true }
                        RoundButton { icon: "skip_previous"; size: 36; act: () => root.player?.previous() }
                        RoundButton { icon: root.island.playing ? "pause" : "play_arrow"; size: 42; filled: true; tint: Colours.palette.m3onSurface; act: () => root.player?.togglePlaying() }
                        RoundButton { icon: "skip_next"; size: 36; act: () => root.player?.next() }
                        Item { Layout.fillWidth: true }
                        StyledText { text: Activities.fmtClock(scrub.len * 1000); font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant }
                    }
                }
            }

            // ---- lyrics + recently played ----
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12

                // synced lyrics: current line centred, click a line to jump there
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    StyledText {
                        anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 12
                        text: "LYRICS"; font: Tokens.font.label.small; color: "#FF5C8A"
                    }

                    ListView {
                        id: lyricsView
                        anchors.fill: parent
                        anchors.topMargin: 30
                        anchors.bottomMargin: 8
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        clip: true
                        interactive: false
                        model: Lyrics.hasLyrics ? Lyrics.lyrics : []
                        currentIndex: Math.max(0, island.lyricIndex)
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        preferredHighlightBegin: height / 2 - 14
                        preferredHighlightEnd: height / 2 + 14
                        highlightMoveDuration: 350
                        spacing: 4
                        delegate: StyledText {
                            id: ly
                            required property string modelData
                            required property int index
                            readonly property bool now: index === island.lyricIndex
                            width: ListView.view.width
                            text: modelData.trim() || "♪"
                            wrapMode: Text.WordWrap
                            font: now ? Tokens.font.title.small : Tokens.font.body.medium
                            color: now ? Colours.palette.m3onSurface : Qt.alpha(Colours.palette.m3onSurface, index < island.lyricIndex ? 0.28 : 0.45)
                            Behavior on color { CAnim {} }
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.player?.canSeek ?? false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.player.position = Lyrics.timeForIndex(ly.index)
                            }
                        }
                    }
                    Empty {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 8
                        visible: !Lyrics.hasLyrics
                        icon: "lyrics"
                        text: root.hasTrack ? "No synced lyrics for this song" : "Play a song to see its lyrics"
                    }
                }

                // recently played (Chrome shares no "up next", so the island keeps its own history)
                Card {
                    Layout.preferredWidth: 260
                    Layout.maximumWidth: 260
                    Layout.fillHeight: true
                    clip: true

                    StyledText {
                        anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 12
                        text: "RECENTLY PLAYED"; font: Tokens.font.label.small; color: "#FF5C8A"
                    }
                    ListView {
                        id: histView
                        anchors.fill: parent
                        anchors.topMargin: 30
                        anchors.margins: 6
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: Activities.history.filter(h => !(root.hasTrack && h.title === root.player.trackTitle && h.artist === (root.player.trackArtist ?? "")))
                        delegate: Item {
                            id: hi
                            required property var modelData
                            width: ListView.view.width
                            implicitHeight: 42
                            StyledRect { anchors.fill: parent; radius: 10; color: hiHover.hovered ? Qt.alpha(Colours.palette.m3onSurface, 0.06) : "transparent" }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8
                                ClippingRectangle {
                                    implicitWidth: 32; implicitHeight: 32; radius: 8
                                    color: Qt.alpha("#FF5C8A", 0.2)
                                    MaterialIcon { anchors.centerIn: parent; text: "music_note"; color: "#FF5C8A"; visible: hiArt.status !== Image.Ready }
                                    Image { id: hiArt; anchors.fill: parent; source: hi.modelData.art; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: -2
                                    StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: hi.modelData.title; font: Tokens.font.label.large; color: Colours.palette.m3onSurface }
                                    StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: `${hi.modelData.artist} · ${Activities.fmtAgo(hi.modelData.at)}`; font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant }
                                }
                                MaterialIcon { text: "play_circle"; fill: 1; color: "#FF5C8A"; opacity: hiHover.hovered ? 1 : 0; fontStyle: Tokens.font.icon.medium }
                            }
                            HoverHandler { id: hiHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: Activities.playAgain(hi.modelData) }
                        }
                        Empty {
                            anchors.centerIn: parent
                            visible: parent.count === 0
                            icon: "history"
                            text: "Songs you play show up here"
                        }
                    }
                }
            }
        }
    }

    // ----------------------------------------------------------- CALENDAR
    Component {
        id: calendarPage
        ColumnLayout {
            id: cal
            spacing: 10
            property int sel: 0 // days from today
            readonly property date day0: { const d = new Date(Activities.now); return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
            function dayStart(i: int): real { return new Date(day0.getFullYear(), day0.getMonth(), day0.getDate() + i).getTime(); }
            function eventsOn(i: int): var {
                const a = dayStart(i), b = dayStart(i + 1);
                return Activities.allEvents.filter(e => e.start < b && e.end > a);
            }

            // week strip
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: 7
                    Item {
                        id: dcell
                        required property int index
                        readonly property date d: new Date(cal.dayStart(index))
                        readonly property bool on: cal.sel === index
                        readonly property int n: cal.eventsOn(index).length
                        Layout.fillWidth: true
                        implicitHeight: 56
                        StyledRect {
                            anchors.fill: parent
                            radius: 16
                            color: dcell.on ? "#FF6B5E" : Qt.alpha(Colours.palette.m3onSurface, 0.05)
                        }
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: -1
                            StyledText { Layout.alignment: Qt.AlignHCenter; text: dcell.index === 0 ? "Today" : Qt.formatDate(dcell.d, "ddd"); font: Tokens.font.label.small; color: dcell.on ? "white" : Colours.palette.m3onSurfaceVariant }
                            StyledText { Layout.alignment: Qt.AlignHCenter; text: Qt.formatDate(dcell.d, "d"); font: Tokens.font.title.medium; color: dcell.on ? "white" : Colours.palette.m3onSurface }
                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 2
                                height: 5
                                Repeater {
                                    model: Math.min(3, dcell.n)
                                    Rectangle { width: 4; height: 4; radius: 2; color: dcell.on ? "white" : "#FF6B5E" }
                                }
                            }
                        }
                        StateLayer { anchors.fill: parent; radius: 16; onClicked: cal.sel = dcell.index }
                    }
                }
            }

            // agenda for the chosen day
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: cal.eventsOn(cal.sel)
                boundsBehavior: Flickable.StopAtBounds
                delegate: Card {
                    id: evRow
                    required property var modelData
                    readonly property bool live: modelData.start <= Activities.now && modelData.end > Activities.now
                    width: ListView.view.width
                    implicitHeight: 48
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 14
                        spacing: 10
                        Rectangle { implicitWidth: 4; Layout.fillHeight: true; Layout.topMargin: 9; Layout.bottomMargin: 9; radius: 2; color: evRow.modelData.source === "local" ? Colours.palette.m3tertiary : "#FF6B5E" }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: -1
                            StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: evRow.modelData.title; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                            StyledText {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: [`${Qt.formatDateTime(new Date(evRow.modelData.start), "h:mm AP")} – ${Qt.formatDateTime(new Date(evRow.modelData.end), "h:mm AP")}`, evRow.modelData.location].filter(x => x).join(" · ")
                                font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant
                            }
                        }
                        StyledText {
                            text: evRow.modelData.end < Activities.now ? "done" : Activities.fmtUntil(evRow.modelData)
                            font: Tokens.font.label.large
                            color: evRow.live ? Colours.palette.m3error : "#FF6B5E"
                        }
                    }
                }
                Empty {
                    anchors.centerIn: parent
                    visible: parent.count === 0
                    icon: "event_available"
                    text: Activities.hasCalendar ? "Nothing on this day" : "No calendar yet · paste your Google iCal link, or type “event 5pm Call” in the command bar"
                }
            }
        }
    }


    // ----------------------------------------------------------- WEATHER
    Component {
        id: weatherPage
        RowLayout {
            spacing: 12
            Component.onCompleted: Weather.reload()

            Card {
                Layout.preferredWidth: 250
                Layout.maximumWidth: 250
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 0
                    StyledText { text: (Weather.city || "Weather").toUpperCase(); font: Tokens.font.label.medium; color: "#5AC8FA" }
                    RowLayout {
                        spacing: 8
                        MaterialIcon { text: Weather.icon; color: "#5AC8FA"; fontStyle: Tokens.font.icon.builders.extraLarge.scale(1.3).build() }
                        StyledText { text: Weather.temp; font: Tokens.font.headline.builders.large.scale(1.2).weight(Font.Light).build(); color: Colours.palette.m3onSurface }
                    }
                    StyledText { text: Weather.description; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                    StyledText {
                        visible: Weather.forecast.length > 0
                        text: Weather.forecast.length ? `H ${Weather.formatTemp(Weather.forecast[0].maxTempC, true)}  ·  L ${Weather.formatTemp(Weather.forecast[0].minTempC, true)}` : ""
                        font: Tokens.font.label.large; color: Colours.palette.m3onSurfaceVariant
                    }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        spacing: 12
                        Stat { icon: "thermostat"; text: Weather.feelsLike }
                        Stat { icon: "humidity_percentage"; text: `${Weather.humidity}%` }
                        Stat { icon: "air"; text: `${Math.round(Weather.windSpeed)} km/h` }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                // next hours
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 0
                        Repeater {
                            model: Weather.hourlyForecast.slice(0, 8)
                            ColumnLayout {
                                id: hr
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                spacing: 0
                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: hr.index === 0 ? "Now" : Qt.formatTime(new Date(2000, 0, 1, hr.modelData.hour), "h AP").replace(":00", "")
                                    font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant
                                }
                                MaterialIcon { Layout.alignment: Qt.AlignHCenter; text: hr.modelData.icon; color: "#5AC8FA"; fontStyle: Tokens.font.icon.medium }
                                StyledText { Layout.alignment: Qt.AlignHCenter; text: Weather.formatTemp(hr.modelData.tempC, true); font: Tokens.font.label.large; color: Colours.palette.m3onSurface }
                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: hr.modelData.precipChance > 0 ? `${hr.modelData.precipChance}%` : " "
                                    font: Tokens.font.label.small; color: "#5AC8FA"
                                }
                            }
                        }
                    }
                }

                // next days
                Card {
                    Layout.fillWidth: true
                    implicitHeight: 62
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 0
                        Repeater {
                            model: Weather.forecast.slice(1, 6)
                            RowLayout {
                                id: dy
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 6
                                MaterialIcon { text: dy.modelData.icon; color: "#5AC8FA"; fontStyle: Tokens.font.icon.medium }
                                ColumnLayout {
                                    spacing: -2
                                    StyledText { text: new Date(dy.modelData.date).toLocaleDateString(Qt.locale(), "ddd"); font: Tokens.font.label.large; color: Colours.palette.m3onSurface }
                                    StyledText { text: `${Weather.formatTemp(dy.modelData.maxTempC, true)} ${Weather.formatTemp(dy.modelData.minTempC, true)}`; font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ----------------------------------------------------------- SYSTEM
    Component {
        id: systemPage
        ColumnLayout {
            spacing: 8

            ServiceRef { service: Cpu }
            ServiceRef { service: Gpu }
            ServiceRef { service: Memory }
            ServiceRef { service: Storage }
            ServiceRef { service: NetworkUsage }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8
                Gauge {
                    title: "CPU"
                    value: Cpu.percentage
                    detail: Cpu.temperature > 0 ? `${Math.round(Cpu.temperature)}°C` : ""
                }
                Gauge {
                    visible: Gpu.type !== GpuType.None
                    title: "GPU"
                    value: Gpu.percentage
                    detail: Gpu.temperature > 0 ? `${Math.round(Gpu.temperature)}°C` : ""
                }
                Gauge {
                    title: "Memory"
                    value: Memory.percentage
                    detail: `${Activities.fmtBytes(Memory.used * 1024)} / ${Activities.fmtBytes(Memory.total * 1024)}`
                }
                Gauge {
                    title: "Disk"
                    value: Storage.primaryDisk ? Storage.primaryDisk.used / Math.max(1, Storage.primaryDisk.total) : 0
                    detail: Storage.primaryDisk ? `${Activities.fmtBytes(Storage.primaryDisk.used * 1024)} / ${Activities.fmtBytes(Storage.primaryDisk.total * 1024)}` : ""
                }
            }

            Card {
                Layout.fillWidth: true
                implicitHeight: 50
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 18
                    MaterialIcon { text: "wifi"; color: "#34C759"; fontStyle: Tokens.font.icon.medium }
                    RowLayout {
                        spacing: 4
                        MaterialIcon { text: "arrow_downward"; color: "#34C759"; fontStyle: Tokens.font.icon.small }
                        StyledText { text: `${Activities.fmtBytes(NetworkUsage.downloadSpeed ?? 0)}/s`; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                    }
                    RowLayout {
                        spacing: 4
                        MaterialIcon { text: "arrow_upward"; color: "#34C759"; fontStyle: Tokens.font.icon.small }
                        StyledText { text: `${Activities.fmtBytes(NetworkUsage.uploadSpeed ?? 0)}/s`; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                    }
                    Item { Layout.fillWidth: true }
                    StyledText {
                        text: `Session ↓ ${Activities.fmtBytes(NetworkUsage.downloadTotal ?? 0)}  ↑ ${Activities.fmtBytes(NetworkUsage.uploadTotal ?? 0)}`
                        font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }
    }


    // ----------------------------------------------------------- SHELF (vorssaint-style file shelf)
    Component {
        id: shelfPage
        DropArea {
            id: shelfDrop
            keys: ["text/uri-list", "text/plain"]
            onDropped: d => {
                Activities.addToShelf(d.hasUrls ? d.urls : [], d.hasText ? d.text : "");
                d.acceptProposedAction();
            }

            StyledRect {
                anchors.fill: parent
                radius: 18
                color: shelfDrop.containsDrag || root.externalDrag ? Qt.alpha("#7D7AFF", 0.14) : "transparent"
                border.width: shelfDrop.containsDrag || root.externalDrag || sg.count === 0 ? 2 : 0
                border.color: Qt.alpha("#7D7AFF", shelfDrop.containsDrag || root.externalDrag ? 0.9 : 0.35)
                Behavior on color { CAnim {} }
            }

            GridView {
                id: sg
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                cellWidth: width / 4
                cellHeight: 92
                model: Activities.shelf
                delegate: Item {
                    id: si
                    required property var modelData
                    readonly property string ext: (modelData.name.split(".").pop() || "").toLowerCase()
                    readonly property bool isImage: modelData.kind === "file" && ["png", "jpg", "jpeg", "webp", "gif", "svg", "bmp"].includes(ext)
                    width: sg.cellWidth
                    height: sg.cellHeight

                    // what dragging this tile out carries
                    Item {
                        id: dragProxy
                        anchors.fill: parent
                        Drag.active: tileMouse.drag.active
                        Drag.dragType: Drag.Automatic
                        Drag.supportedActions: Qt.CopyAction
                        Drag.mimeData: si.modelData.kind === "file" ? { "text/uri-list": si.modelData.uri + "\r\n", "text/plain": si.modelData.path }
                            : si.modelData.kind === "link" ? { "text/uri-list": si.modelData.uri + "\r\n", "text/plain": si.modelData.uri }
                            : { "text/plain": si.modelData.text }
                    }

                    StyledRect {
                        id: stile
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: 14
                        color: tileMouse.containsMouse ? Qt.alpha("#7D7AFF", 0.14) : Qt.alpha(Colours.palette.m3onSurface, 0.05)
                        clip: true

                        Image {
                            anchors.fill: parent
                            visible: si.isImage
                            source: si.isImage ? si.modelData.uri : ""
                            sourceSize.width: 320
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: shelfMask }
                        }
                        Rectangle { id: shelfMask; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true }
                        Rectangle {
                            visible: si.isImage
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            height: 26
                            gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.alpha("black", 0.6) } }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 1
                            MaterialIcon {
                                visible: !si.isImage
                                color: "#7D7AFF"
                                fontStyle: Tokens.font.icon.medium
                                text: si.modelData.kind === "link" ? "link"
                                    : si.modelData.kind === "text" ? "notes"
                                    : ["mp4", "mkv", "webm", "mov"].includes(si.ext) ? "movie"
                                    : ["mp3", "flac", "wav", "ogg", "m4a"].includes(si.ext) ? "music_note"
                                    : ["zip", "tar", "gz", "xz", "7z", "rar", "zst"].includes(si.ext) ? "folder_zip"
                                    : si.ext === "pdf" ? "picture_as_pdf"
                                    : ["doc", "docx", "odt", "txt", "md"].includes(si.ext) ? "description"
                                    : !si.modelData.name.includes(".") ? "folder"
                                    : "draft"
                            }
                            Item { Layout.fillHeight: true }
                            StyledText {
                                Layout.fillWidth: true
                                elide: si.modelData.kind === "file" ? Text.ElideMiddle : Text.ElideRight
                                text: si.modelData.kind === "text" ? si.modelData.text.replace(/\s+/g, " ") : si.modelData.name
                                maximumLineCount: si.modelData.kind === "text" ? 2 : 1
                                wrapMode: si.modelData.kind === "text" ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap
                                font: Tokens.font.label.large
                                color: si.isImage ? "white" : Colours.palette.m3onSurface
                            }
                            StyledText {
                                Layout.fillWidth: true
                                visible: !si.isImage && si.modelData.kind !== "text"
                                elide: Text.ElideMiddle
                                text: si.modelData.kind === "file" ? si.modelData.path.substring(0, si.modelData.path.lastIndexOf("/")).replace(Quickshell.env("HOME"), "~") : si.modelData.uri
                                font: Tokens.font.label.small
                                color: Colours.palette.m3onSurfaceVariant
                            }
                        }

                        // remove, on hover
                        Item {
                            z: 2
                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
                            width: 26; height: 26
                            opacity: tileMouse.containsMouse || removeHover.hovered ? 1 : 0
                            StyledRect { anchors.fill: parent; radius: 13; color: Qt.alpha(Colours.palette.m3surface, 0.85) }
                            MaterialIcon { anchors.centerIn: parent; text: "close"; color: Colours.palette.m3onSurface; fontStyle: Tokens.font.icon.small }
                            HoverHandler { id: removeHover }
                            TapHandler { onTapped: Activities.removeFromShelf(si.modelData.id) }
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        drag.target: dragProxy
                        drag.threshold: 8
                        onReleased: dragProxy.x = dragProxy.y = 0
                        onClicked: e => {
                            const m = si.modelData;
                            if (e.button === Qt.RightButton) {
                                // right-click: show in folder (files) / copy (links, text)
                                if (m.kind === "file")
                                    Quickshell.execDetached(["xdg-open", m.path.substring(0, m.path.lastIndexOf("/"))]);
                                else
                                    Quickshell.execDetached(["wl-copy", m.text || m.uri]);
                            } else if (m.kind === "text") {
                                Quickshell.execDetached(["wl-copy", m.text]);
                            } else {
                                Quickshell.execDetached(["xdg-open", m.kind === "file" ? m.path : m.uri]);
                            }
                        }
                    }
                }
            }

            Empty {
                anchors.centerIn: parent
                visible: sg.count === 0
                icon: "inventory_2"
                text: shelfDrop.containsDrag || root.externalDrag ? "Drop to keep it here" : "Drag files, links or text onto the island to park them here, then drag them out to any app"
            }
        }
    }

    // ----------------------------------------------------------- CLIPBOARD
    Component {
        id: clipboardPage
        GridView {
            id: cg
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / 3
            cellHeight: 92
            model: Activities.clips
            Component.onCompleted: Activities.loadClips()
            delegate: Item {
                id: ci
                required property var modelData
                width: cg.cellWidth
                height: cg.cellHeight
                StyledRect {
                    id: tile
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 14
                    color: ciHover.hovered ? Qt.alpha("#FFD60A", 0.12) : Qt.alpha(Colours.palette.m3onSurface, 0.05)
                    clip: true

                    // image clip: thumbnail fills the tile
                    Image {
                        anchors.fill: parent
                        visible: ci.modelData.kind === "image"
                        source: ci.modelData.image ? "file://" + ci.modelData.image : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 320
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: tileMask }
                    }
                    Rectangle { id: tileMask; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true }

                    // text / link clip
                    ColumnLayout {
                        visible: ci.modelData.kind !== "image"
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 2
                        MaterialIcon { text: ci.modelData.kind === "link" ? "link" : "notes"; color: "#FFD60A"; fontStyle: Tokens.font.icon.small }
                        StyledText {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            text: ci.modelData.text
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            font: Tokens.font.label.medium
                            color: Colours.palette.m3onSurface
                        }
                    }

                    // delete, on hover
                    Item {
                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
                        width: 26; height: 26
                        opacity: ciHover.hovered ? 1 : 0
                        StyledRect { anchors.fill: parent; radius: 13; color: Qt.alpha(Colours.palette.m3surface, 0.85) }
                        MaterialIcon { anchors.centerIn: parent; text: "close"; color: Colours.palette.m3onSurface; fontStyle: Tokens.font.icon.small }
                        TapHandler { onTapped: Activities.deleteClip(ci.modelData.id) }
                        z: 2
                    }
                }
                HoverHandler { id: ciHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        Activities.copyClip(ci.modelData.id);
                        copied.restart();
                    }
                }
                StyledRect {
                    anchors.centerIn: parent
                    width: 74; height: 26; radius: 13
                    color: "#FFD60A"
                    opacity: copied.running ? 1 : 0
                    Behavior on opacity { Anim {} }
                    StyledText { anchors.centerIn: parent; text: "Copied"; font: Tokens.font.label.medium; color: "black" }
                    Timer { id: copied; interval: 900 }
                }
            }
            Empty {
                anchors.centerIn: parent
                visible: cg.count === 0
                icon: "content_paste"
                text: "Clipboard history is empty"
            }
        }
    }

    // ----------------------------------------------------------- TIMER
    Component {
        id: timerPage
        ColumnLayout {
            id: tp
            spacing: 10
            readonly property var t: Activities.timer
            readonly property real leftMs: t ? Activities.left(t) : 0
            readonly property bool paused: (t?.pausedLeft ?? -1) >= 0

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        text: tp.t ? Activities.fmtClock(tp.leftMs) : "0:00"
                        font: Tokens.font.headline.builders.large.scale(1.7).weight(Font.Light).build()
                        color: tp.t ? "#FF9F0A" : Qt.alpha(Colours.palette.m3onSurface, 0.3)
                        opacity: tp.paused ? 0.55 : 1
                    }
                    StyledText {
                        text: tp.t ? [tp.t.label, `${Activities.fmtDur(tp.t.dur)} timer`, tp.paused ? "paused" : `ends ${Qt.formatTime(new Date(Activities.now + tp.leftMs), "h:mm AP")}`].filter(x => x).join(" · ") : "Pick a length below"
                        font: Tokens.font.body.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
                RoundButton { visible: !!tp.t; icon: "more_time"; size: 42; act: () => Activities.addMinute(tp.t.id) }
                RoundButton { visible: !!tp.t; icon: tp.paused ? "play_arrow" : "pause"; size: 52; filled: true; tint: "#FF9F0A"; act: () => Activities.togglePause(tp.t.id) }
                RoundButton { visible: !!tp.t; icon: "close"; size: 42; act: () => Activities.cancelTimer(tp.t.id) }
            }

            // ruler-like progress
            Item {
                Layout.fillWidth: true
                implicitHeight: 10
                Row {
                    anchors.fill: parent
                    spacing: 3
                    Repeater {
                        model: 60
                        Rectangle {
                            required property int index
                            width: (parent.width - 59 * 3) / 60
                            height: index % 5 === 0 ? 10 : 6
                            y: 10 - height
                            radius: 1
                            color: tp.t && index < Math.round(60 * tp.leftMs / tp.t.dur) ? "#FF9F0A" : Qt.alpha(Colours.palette.m3onSurface, 0.12)
                        }
                    }
                }
            }

            // presets
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["1m", "5m", "10m", "15m", "25m", "45m", "1h"]
                    StyledRect {
                        id: chip
                        required property string modelData
                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: 17
                        color: Qt.alpha("#FF9F0A", 0.14)
                        StyledText { anchors.centerIn: parent; text: chip.modelData; font: Tokens.font.label.large; color: "#FF9F0A" }
                        StateLayer { anchors.fill: parent; radius: 17; onClicked: Activities.startTimer(chip.modelData) }
                    }
                }
            }
        }
    }

    // ----------------------------------------------------------- AI
    Component {
        id: aiPage
        GridLayout {
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            Repeater {
                model: Activities.agents.slice(0, 4)
                Card {
                    id: ac
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.maximumHeight: Activities.agents.length > 2 ? 88 : 184
                    Layout.columnSpan: Activities.agents.length === 1 ? 1 : 1
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 2
                        RowLayout {
                            MaterialIcon {
                                text: "auto_awesome"; fill: 1; color: "#D97757"; fontStyle: Tokens.font.icon.medium
                                SequentialAnimation on opacity { loops: Animation.Infinite; running: true; NumberAnimation { to: 0.35; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
                            }
                            StyledText { text: "Claude Code · working"; font: Tokens.font.label.medium; color: "#D97757" }
                            Item { Layout.fillWidth: true }
                            StyledText { text: Activities.fmtDur(Activities.now - ac.modelData.since); font: Tokens.font.title.small; color: "#D97757" }
                        }
                        StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: ac.modelData.title; font: Tokens.font.title.medium; color: Colours.palette.m3onSurface }
                        StyledText {
                            Layout.fillWidth: true; elide: Text.ElideRight
                            text: [ac.modelData.project, ac.modelData.model, `${Activities.fmtTokens(ac.modelData.turnOut)} tokens this turn`].filter(x => x).join(" · ")
                            font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // today, beside a single session
            Card {
                visible: Activities.agents.length === 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.maximumWidth: 230
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 2
                    StyledText { text: "TODAY"; font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant }
                    StyledText { text: Activities.fmtTokens(Activities.agentTodayOut); font: Tokens.font.headline.builders.medium.weight(Font.Light).build(); color: Colours.palette.m3onSurface }
                    StyledText { text: "tokens written by Claude"; font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant }
                    Item { Layout.fillHeight: true }
                    StyledText {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        visible: !!Activities.lastAgentFinished
                        text: Activities.lastAgentFinished ? `Last done: ${Activities.lastAgentFinished.title}` : ""
                        font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }

            Card {
                visible: Activities.agents.length === 0
                Layout.columnSpan: 2
                Layout.fillWidth: true
                Layout.fillHeight: true
                Empty {
                    anchors.centerIn: parent
                    icon: "auto_awesome"
                    text: Activities.lastAgentFinished
                        ? `No agent working · last: “${Activities.lastAgentFinished.title}” finished ${Activities.fmtDur(Activities.now - Activities.lastAgentFinished.at)} ago`
                        : "No agent working right now"
                }
            }
        }
    }

    // ----------------------------------------------------------- DOWNLOADS
    Component {
        id: downloadsPage
        ListView {
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: Activities.downloads.map(d => Object.assign({ active: true }, d)).concat(Activities.recentDownloads.map(d => Object.assign({ active: false }, d))).slice(0, 8)
            delegate: Card {
                id: dr
                required property var modelData
                width: ListView.view.width
                implicitHeight: 52
                readonly property string ext: (modelData.name.split(".").pop() || "").toLowerCase()
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 12
                    StyledRect {
                        implicitWidth: 34; implicitHeight: 34; radius: 10
                        color: Qt.alpha("#4C9AFF", 0.16)
                        MaterialIcon {
                            anchors.centerIn: parent
                            color: "#4C9AFF"
                            text: dr.modelData.active ? "downloading"
                                : ["png", "jpg", "jpeg", "webp", "gif", "svg"].includes(dr.ext) ? "image"
                                : ["mp4", "mkv", "webm", "mov"].includes(dr.ext) ? "movie"
                                : ["mp3", "flac", "wav", "ogg", "m4a"].includes(dr.ext) ? "music_note"
                                : ["zip", "tar", "gz", "xz", "7z", "rar", "zst"].includes(dr.ext) ? "folder_zip"
                                : dr.ext === "pdf" ? "picture_as_pdf"
                                : ["appimage", "deb", "rpm", "iso"].includes(dr.ext) ? "deployed_code"
                                : "draft"
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: -1
                        StyledText { Layout.fillWidth: true; elide: Text.ElideMiddle; text: dr.modelData.name; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                        StyledText {
                            text: dr.modelData.active
                                ? `${Activities.fmtBytes(dr.modelData.size)} · ${Activities.fmtBytes(dr.modelData.speed)}/s`
                                : `${Activities.fmtBytes(dr.modelData.size)} · ${Activities.fmtAgo(dr.modelData.mtime)}`
                            font: Tokens.font.label.medium
                            color: dr.modelData.active ? "#4C9AFF" : Colours.palette.m3onSurfaceVariant
                        }
                    }
                    RoundButton { visible: !dr.modelData.active; icon: "open_in_new"; act: () => Quickshell.execDetached(["xdg-open", dr.modelData.path]) }
                    RoundButton { visible: !dr.modelData.active; icon: "folder_open"; act: () => Quickshell.execDetached(["xdg-open", dr.modelData.path.substring(0, dr.modelData.path.lastIndexOf("/"))]) }
                }
            }
            Empty {
                anchors.centerIn: parent
                visible: parent.count === 0
                icon: "download"
                text: "Nothing in Downloads yet"
            }
        }
    }

    // ===================== building blocks =====================

    component Stat: RowLayout {
        id: st
        property string icon
        property string text
        spacing: 3
        MaterialIcon { text: st.icon; color: Colours.palette.m3onSurfaceVariant; fontStyle: Tokens.font.icon.small }
        StyledText { text: st.text; font: Tokens.font.label.medium; color: Colours.palette.m3onSurface }
    }

    // a ring tile for the System page
    component Gauge: StyledRect {
        id: g
        property string title
        property real value
        property string detail
        readonly property real v: Math.max(0, Math.min(1, value))
        readonly property color tone: v > 0.85 ? Colours.palette.m3error : v > 0.6 ? "#FF9F0A" : "#34C759"
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 18
        color: Qt.alpha(Colours.palette.m3onSurface, 0.05)
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 64; implicitHeight: 64
                CircularProgress {
                    anchors.fill: parent
                    implicitSize: 64; strokeWidth: 6; spacing: 0
                    fgColour: g.tone
                    bgColour: Qt.alpha(Colours.palette.m3onSurface, 0.08)
                    value: g.v
                    Behavior on value { Anim {} }
                }
                StyledText { anchors.centerIn: parent; text: `${Math.round(g.v * 100)}%`; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
            }
            StyledText { Layout.alignment: Qt.AlignHCenter; text: g.title; font: Tokens.font.label.large; color: Colours.palette.m3onSurface }
            StyledText { Layout.alignment: Qt.AlignHCenter; visible: text !== ""; text: g.detail; font: Tokens.font.label.small; color: Colours.palette.m3onSurfaceVariant }
        }
    }

    component Card: StyledRect {
        radius: 18
        color: Qt.alpha(Colours.palette.m3onSurface, 0.05)
    }

    component Hint: StyledText {
        font: Tokens.font.label.large
        color: Colours.palette.m3onSurfaceVariant
        rightPadding: 6
    }

    component RoundButton: Item {
        id: rb
        required property string icon
        property var act
        property bool filled: false
        property color tint: Colours.palette.m3primary
        property real size: 34
        implicitWidth: size
        implicitHeight: size
        StyledRect { anchors.fill: parent; radius: rb.size / 2; color: rb.filled ? rb.tint : "transparent" }
        MaterialIcon {
            anchors.centerIn: parent
            text: rb.icon
            fill: 1
            color: rb.filled ? Colours.palette.m3surface : Colours.palette.m3onSurface
            fontStyle: rb.size >= 44 ? Tokens.font.icon.large : Tokens.font.icon.medium
        }
        StateLayer { anchors.fill: parent; radius: rb.size / 2; onClicked: rb.act?.() }
    }

    component Empty: ColumnLayout {
        id: em
        property string icon
        property string text
        spacing: 6
        readonly property real room: (parent?.width ?? root.width) - 32
        width: Math.min(implicitWidth, room)
        MaterialIcon { Layout.alignment: Qt.AlignHCenter; text: em.icon; color: Qt.alpha(Colours.palette.m3onSurface, 0.35); fontStyle: Tokens.font.icon.extraLarge }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: em.room
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: em.text
            font: Tokens.font.body.medium
            color: Colours.palette.m3onSurfaceVariant
        }
    }

    // a level you can drag, icon inside the track (vorssaint / macOS style)
    component Level: Item {
        id: lv
        property string icon
        property real value
        property color tint
        signal moved(real v)
        signal iconClicked
        Layout.fillWidth: true
        implicitHeight: 40
        readonly property real shown: Math.max(0, Math.min(1, value))
        StyledRect { anchors.fill: parent; radius: 14; color: Qt.alpha(Colours.palette.m3onSurface, 0.07) }
        ClippingRectangle {
            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
            width: Math.max(40, parent.width * lv.shown)
            radius: 14
            color: "transparent"
            Rectangle { anchors.fill: parent; color: lv.tint; opacity: 0.85 }
        }
        MaterialIcon {
            anchors.left: parent.left; anchors.leftMargin: 11; anchors.verticalCenter: parent.verticalCenter
            text: lv.icon; fill: 1; color: Colours.palette.m3surface; fontStyle: Tokens.font.icon.medium
            MouseArea { anchors.fill: parent; anchors.margins: -6; z: 2; onClicked: lv.iconClicked() }
        }
        StyledText {
            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
            text: `${Math.round(lv.shown * 100)}%`; font: Tokens.font.label.large
            color: lv.shown > 0.88 ? Colours.palette.m3surface : Colours.palette.m3onSurfaceVariant
        }
        MouseArea {
            anchors.fill: parent
            anchors.leftMargin: 34
            cursorShape: Qt.PointingHandCursor
            function set(x: real): void { lv.moved(Math.max(0, Math.min(1, (x + 34) / lv.width))); }
            onPressed: e => set(e.x)
            onPositionChanged: e => { if (pressed) set(e.x); }
            onWheel: e => lv.moved(Math.max(0, Math.min(1, lv.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }
}
