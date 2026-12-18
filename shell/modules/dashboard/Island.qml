// LOCAL PATCH (2026-11-26): Dynamic-Island "Live Activity" home page for the dashboard.
// Hero = now playing (art, title, live bars, seekable progress, controls) or, when idle,
// greeting + big clock + weather. Below: glance chips (time/calendar, weather, system, battery).
// Chips open the other dashboard pages via root.openPage(iconName); the time chip toggles a calendar.
pragma ComponentBehavior: Bound

import "dash"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import HyprDuo.Config
import HyprDuo.Services
import qs.components
import qs.components.controls
import qs.components.images
import qs.services
import qs.utils

Item {
    id: root

    required property ScreenState screenState
    required property var openPage // function(iconName)

    readonly property var player: Players.active
    readonly property bool hasMedia: !!player && (player.trackTitle ?? "") !== ""
    readonly property bool playing: player?.isPlaying ?? false
    property bool calendarOpen: false

    readonly property real pageWidth: 880

    implicitWidth: pageWidth
    implicitHeight: col.implicitHeight

    ServiceRef { service: Cpu }
    ServiceRef { service: Memory }
    ServiceRef { service: Audio.cava }

    SystemClock { id: clock; precision: SystemClock.Seconds }

    Component.onCompleted: Weather.reload()

    Timer {
        running: root.playing
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.player?.positionChanged()
    }

    function fmt(s: real): string {
        if (!isFinite(s) || s < 0)
            s = 0;
        const m = Math.floor(s / 60);
        const sec = Math.floor(s % 60);
        return `${m}:${sec < 10 ? "0" : ""}${sec}`;
    }

    function greeting(): string {
        const h = clock.date.getHours();
        if (h < 5) return "Good night";
        if (h < 12) return "Good morning";
        if (h < 17) return "Good afternoon";
        return "Good evening";
    }

    ColumnLayout {
        id: col

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium

        // ================= HERO: live activity =================
        StyledClippingRect {
            Layout.fillWidth: true
            implicitHeight: root.hasMedia ? mediaHero.implicitHeight + 32 : idleHero.implicitHeight + 32
            radius: Tokens.rounding.extraLarge * 1.4
            color: Colours.tPalette.m3surfaceContainer

            Behavior on implicitHeight { Anim { type: Anim.DefaultSpatial } }

            // soft album-art glow behind the media hero
            Image {
                anchors.fill: parent
                visible: root.hasMedia
                source: root.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: 0.16
                layer.enabled: true
                layer.smooth: true
                sourceSize.width: 48 // tiny decode = cheap built-in blur when scaled up
                smooth: true
            }

            // ---------- media hero ----------
            RowLayout {
                id: mediaHero

                anchors.fill: parent
                anchors.margins: 16
                spacing: 18
                opacity: root.hasMedia ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { Anim {} }

                StyledClippingRect {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 112
                    implicitHeight: 112
                    radius: Tokens.rounding.extraLarge
                    color: Colours.palette.m3tertiaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "music_note"
                        color: Colours.palette.m3onTertiaryContainer
                        fontStyle: Tokens.font.icon.extraLarge
                        visible: art.status !== Image.Ready
                    }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        StyledText {
                            text: (root.player?.identity ?? "Media").toUpperCase()
                            font: Tokens.font.label.small
                            color: Colours.palette.m3primary
                        }
                        StyledRect { implicitWidth: 3; implicitHeight: 3; radius: 1.5; color: Colours.palette.m3outline }
                        StyledText {
                            text: root.playing ? "Now playing" : "Paused"
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                        Item { Layout.fillWidth: true }

                        // live equalizer (cava)
                        Row {
                            Layout.alignment: Qt.AlignBottom
                            spacing: 3
                            height: 22
                            Repeater {
                                model: 10
                                StyledRect {
                                    required property int index
                                    anchors.bottom: parent.bottom
                                    implicitWidth: 4
                                    radius: 2
                                    color: Colours.palette.m3primary
                                    opacity: 0.85
                                    implicitHeight: root.playing ? 4 + Math.max(0, Math.min(1, Audio.cava.values[index * 2] || 0)) * 18 : 4
                                    Behavior on implicitHeight { NumberAnimation { duration: 90 } }
                                }
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        animate: true
                        text: root.player?.trackTitle || "Unknown title"
                        font: Tokens.font.title.large
                        color: Colours.palette.m3onSurface
                    }
                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        animate: true
                        text: root.player?.trackArtist || root.player?.trackAlbum || ""
                        font: Tokens.font.body.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    // progress
                    Item {
                        id: prog
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        implicitHeight: 14

                        readonly property real len: root.player?.length ?? 0
                        readonly property real frac: len > 0 ? Math.min(1, (root.player?.position ?? 0) / len) : 0

                        StyledRect {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            implicitHeight: 5
                            radius: 2.5
                            color: Colours.palette.m3surfaceContainerHighest
                        }
                        StyledRect {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * prog.frac
                            implicitHeight: 5
                            radius: 2.5
                            color: Colours.palette.m3primary
                            Behavior on width { Anim {} }
                        }
                        StyledRect {
                            x: parent.width * prog.frac - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: seekArea.containsMouse ? 14 : 10
                            implicitHeight: implicitWidth
                            radius: implicitWidth / 2
                            color: Colours.palette.m3primary
                            Behavior on x { Anim {} }
                            Behavior on implicitWidth { Anim {} }
                        }
                        MouseArea {
                            id: seekArea
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            enabled: (root.player?.canSeek ?? false) && prog.len > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: e => root.player.position = Math.max(0, Math.min(1, e.x / width)) * prog.len
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        StyledText {
                            text: root.fmt(root.player?.position ?? 0)
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                        Item { Layout.fillWidth: true }
                        StyledText {
                            text: root.fmt(prog.len)
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8

                    IconButton {
                        Layout.alignment: Qt.AlignHCenter
                        icon: root.playing ? "pause" : "play_arrow"
                        isRound: true
                        shapeMorph: true
                        checked: root.playing
                        disabled: !root.player?.canTogglePlaying
                        onClicked: root.player?.togglePlaying()
                    }
                    RowLayout {
                        spacing: 4
                        IconButton {
                            type: IconButton.Tonal
                            icon: "skip_previous"
                            isRound: true
                            disabled: !root.player?.canGoPrevious
                            onClicked: root.player?.previous()
                        }
                        IconButton {
                            type: IconButton.Tonal
                            icon: "skip_next"
                            isRound: true
                            disabled: !root.player?.canGoNext
                            onClicked: root.player?.next()
                        }
                    }
                }
            }

            // ---------- idle hero ----------
            RowLayout {
                id: idleHero

                anchors.fill: parent
                anchors.margins: 16
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                spacing: 18
                opacity: root.hasMedia ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { Anim {} }

                StyledClippingRect {
                    implicitWidth: 64
                    implicitHeight: 64
                    radius: 32
                    color: Colours.palette.m3secondaryContainer
                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: face.status !== Image.Ready
                        text: "person"
                        color: Colours.palette.m3onSecondaryContainer
                        fontStyle: Tokens.font.icon.large
                    }
                    CachingImage {
                        id: face
                        anchors.fill: parent
                        path: `${Paths.home}/.face`
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        text: `${root.greeting()}, ${Quickshell.env("USER")}`
                        font: Tokens.font.body.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                    RowLayout {
                        spacing: 8
                        StyledText {
                            text: Qt.formatTime(clock.date, "h:mm AP").split(" ")[0]
                            font: Tokens.font.headline.builders.medium.scale(1.5).weight(Font.DemiBold).build()
                            color: Colours.palette.m3onSurface
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignBaseline
                            text: Qt.formatTime(clock.date, "AP")
                            font: Tokens.font.title.medium
                            color: Colours.palette.m3primary
                        }
                    }
                    StyledText {
                        text: Qt.formatDate(clock.date, "dddd, d MMMM")
                        font: Tokens.font.body.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 0
                    MaterialIcon {
                        Layout.alignment: Qt.AlignRight
                        text: Weather.icon
                        color: Colours.palette.m3secondary
                        fontStyle: Tokens.font.icon.builders.extraLarge.scale(1.3).build()
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignRight
                        text: Weather.temp
                        font: Tokens.font.title.large
                        color: Colours.palette.m3onSurface
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignRight
                        text: Weather.description
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        // ================= glance chips =================
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Chip {
                icon: "calendar_month"
                title: root.hasMedia ? Qt.formatTime(clock.date, "h:mm AP") : "Calendar"
                subtitle: Qt.formatDate(clock.date, "ddd, d MMM")
                active: root.calendarOpen
                onClicked: root.calendarOpen = !root.calendarOpen
            }
            Chip {
                icon: Weather.icon || "cloud"
                title: Weather.temp
                subtitle: Weather.city || Weather.description
                onClicked: root.openPage("cloud")
            }
            Chip {
                icon: "speed"
                title: `CPU ${Math.round(Cpu.percentage * 100)}%`
                subtitle: `RAM ${Math.round(Memory.percentage * 100)}%`
                onClicked: root.openPage("speed")
            }
            Chip {
                visible: UPower.displayDevice.isLaptopBattery
                readonly property bool charging: UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged
                readonly property int pct: Math.round(UPower.displayDevice.percentage * 100)
                icon: charging ? "battery_charging_full" : pct > 80 ? "battery_full" : pct > 50 ? "battery_5_bar" : pct > 20 ? "battery_3_bar" : "battery_alert"
                title: `${pct}%`
                subtitle: charging ? "Charging" : UPower.displayDevice.timeToEmpty > 0 ? `${Math.floor(UPower.displayDevice.timeToEmpty / 3600)}h ${Math.floor(UPower.displayDevice.timeToEmpty % 3600 / 60)}m left` : "On battery"
            }
            Chip {
                visible: root.hasMedia
                icon: "queue_music"
                title: "Media"
                subtitle: "Player"
                onClicked: root.openPage("queue_music")
            }
        }

        // ================= inline calendar =================
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: root.calendarOpen ? cal.implicitHeight : 0
            radius: Tokens.rounding.extraLarge
            color: Colours.tPalette.m3surfaceContainer
            clip: true
            visible: implicitHeight > 0.5
            opacity: root.calendarOpen ? 1 : 0

            Behavior on implicitHeight { Anim { type: Anim.DefaultSpatial } }
            Behavior on opacity { Anim {} }

            Calendar {
                id: cal
                screenState: root.screenState
            }
        }
    }

    component Chip: StyledRect {
        id: chip

        required property string icon
        property string title
        property string subtitle
        property bool active: false
        signal clicked

        Layout.fillWidth: true
        Layout.preferredWidth: chipRow.implicitWidth + 18
        implicitHeight: 58
        radius: implicitHeight / 2
        color: active ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

        RowLayout {
            id: chipRow
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 10
            spacing: 8

            StyledRect {
                implicitWidth: 40
                implicitHeight: 40
                radius: 20
                color: chip.active ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer
                MaterialIcon {
                    anchors.centerIn: parent
                    text: chip.icon
                    color: chip.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
                    fontStyle: Tokens.font.icon.medium
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: chip.title
                    font: Tokens.font.body.builders.large.weight(Font.DemiBold).build()
                    color: chip.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: chip.subtitle
                    font: Tokens.font.label.small
                    color: chip.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                }
            }
        }

        StateLayer {
            anchors.fill: parent
            radius: parent.radius
            onClicked: chip.clicked()
        }
    }
}
