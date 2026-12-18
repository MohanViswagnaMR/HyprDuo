// LOCAL PATCH: Nava/macOS-style pull-down Control Center (top edge, right side).
// Open: hover the top edge at the right, or Super+O (`hyprduo shell drawers toggle controlCenter`).
pragma ComponentBehavior: Bound

import HyprDuo.State
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import HyprDuo.Config
import qs.components
import qs.services
import qs.components.misc
import qs.utils

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    readonly property bool shouldBeActive: screenState.controlCenter
    property real offsetScale: shouldBeActive ? 0 : 1

    visible: offsetScale < 1
    anchors.topMargin: (-implicitHeight - 5) * offsetScale
    implicitWidth: 400 + Tokens.padding.large * 2
    implicitHeight: content.implicitHeight + Tokens.padding.large * 2
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    onShouldBeActiveChanged: if (!shouldBeActive) outputsOpen = false

    readonly property var monitor: Brightness.getMonitorForScreen(screen)
    readonly property var player: Players.active

    property bool outputsOpen: false

    function shortSink(n: var): string {
        const d = n?.description || n?.name || "";
        const bracket = d.match(/\[(.+?)\]/);
        if (bracket) return bracket[1];
        let t = d.replace(/^.*?(Audio Controller|Audio)\s+/i, "").replace(/\s*\((Stereo|Mono)\)$/i, "").replace(/\s*Output$/i, "");
        t = t.replace(/HDMI \/ DisplayPort/i, "HDMI");
        return t || d;
    }

    Ref {
        service: Recorder
    }
    readonly property var btConnected: (Bluetooth.devices?.values ?? []).filter(d => d.connected)
    readonly property color tileColour: Colours.layer(Colours.palette.m3surfaceContainer, 2)

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        // ---- connectivity block + two big toggles ----
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            StyledRect {
                Layout.fillWidth: true
                Layout.preferredWidth: 220
                Layout.preferredHeight: 196
                radius: Tokens.rounding.large
                color: root.tileColour

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    spacing: 0

                    ConnRow {
                        icon: Nmcli.wifiEnabled ? "wifi" : "wifi_off"
                        title: "Wi-Fi"
                        sub: !Nmcli.wifiEnabled ? "Off" : (Nmcli.active?.ssid ?? "Not connected")
                        on: Nmcli.wifiEnabled
                        onToggled: Nmcli.toggleWifi()
                    }
                    ConnRow {
                        icon: (Bluetooth.defaultAdapter?.enabled ?? false) ? "bluetooth" : "bluetooth_disabled"
                        title: "Bluetooth"
                        sub: !(Bluetooth.defaultAdapter?.enabled ?? false) ? "Off" : root.btConnected.length ? root.btConnected.map(d => d.name).join(", ") : "On"
                        on: Bluetooth.defaultAdapter?.enabled ?? false
                        onToggled: { const a = Bluetooth.defaultAdapter; if (a) a.enabled = !a.enabled; }
                    }
                    ConnRow {
                        icon: PersistentState.doNotDisturb ? "do_not_disturb_on" : "do_not_disturb_off"
                        title: "Focus"
                        sub: PersistentState.doNotDisturb ? "Do Not Disturb" : "Off"
                        on: PersistentState.doNotDisturb
                        onToggled: PersistentState.doNotDisturb = !PersistentState.doNotDisturb
                    }
                }
            }

            ColumnLayout {
                Layout.preferredWidth: 132
                Layout.maximumWidth: 132
                Layout.fillWidth: false
                spacing: Tokens.spacing.medium

                BigTile {
                    icon: Colours.light ? "light_mode" : "dark_mode"
                    title: Colours.light ? "Light" : "Dark"
                    sub: "Appearance"
                    on: !Colours.light
                    onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/glass-theme", "toggle"])
                }
                BigTile {
                    icon: "coffee"
                    title: "Awake"
                    sub: RuntimeState.inhibitIdle ? "On" : "Off"
                    on: RuntimeState.inhibitIdle
                    onClicked: RuntimeState.inhibitIdle = !RuntimeState.inhibitIdle
                }
            }
        }

        // ---- small round toggles ----
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            RoundTile { icon: Audio.sourceMuted ? "mic_off" : "mic"; on: !Audio.sourceMuted; onClicked: { const a = Audio.source?.audio; if (a) a.muted = !a.muted; } }
            RoundTile { icon: "sports_esports"; on: RuntimeState.gameMode; onClicked: RuntimeState.gameMode = !RuntimeState.gameMode }
            RoundTile { icon: "screenshot_region"; onClicked: { root.screenState.controlCenter = false; Quickshell.execDetached(["sh", "-c", "sleep 0.4; hyprduo shell picker open"]); } }
            RoundTile { icon: "notifications"; onClicked: { root.screenState.controlCenter = false; root.screenState.utilities = true; } }
            RoundTile { icon: "settings"; onClicked: { root.screenState.controlCenter = false; Quickshell.execDetached(["qs", "ipc", "-c", "glass", "call", "glass", "page", "quick"]); } }
        }

        // ---- sliders ----
        SliderTile {
            visible: root.monitor !== undefined && root.monitor !== null
            title: "Display"
            subtitle: root.screen?.name === "DP-2" ? "External monitor" : "Built-in display"
            icon: "brightness_6"
            value: root.monitor?.brightness ?? 0
            onMoved: v => root.monitor?.setBrightness(v)
        }
        SliderTile {
            expandable: true
            expanded: root.outputsOpen
            onTitleClicked: root.outputsOpen = !root.outputsOpen
            title: "Sound"
            subtitle: root.shortSink(Audio.sink)
            icon: Audio.muted ? "volume_off" : Audio.volume < 0.35 ? "volume_down" : "volume_up"
            value: Audio.volume
            onMoved: v => Audio.setVolume(v)
            onIconClicked: { const a = Audio.sink?.audio; if (a) a.muted = !a.muted; }
        }

        // ---- audio outputs ----
        StyledRect {
            visible: root.outputsOpen
            Layout.fillWidth: true
            implicitHeight: outCol.implicitHeight + 16
            radius: Tokens.rounding.large
            color: root.tileColour

            ColumnLayout {
                id: outCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 8
                spacing: 2

                StyledText { Layout.leftMargin: 8; Layout.topMargin: 4; Layout.bottomMargin: 2; text: "Output"; font: Tokens.font.label.medium; color: Colours.palette.m3onSurfaceVariant }
                Repeater {
                    model: Audio.sinks
                    Item {
                        id: sinkRow
                        required property var modelData
                        readonly property bool current: Audio.sink === modelData
                        Layout.fillWidth: true
                        implicitHeight: 40

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                            MaterialIcon {
                                text: /headphone|headset|bluez|bluetooth/i.test((sinkRow.modelData.description || "") + (sinkRow.modelData.name || "")) ? "headphones" : /hdmi|displayport/i.test((sinkRow.modelData.description || "") + (sinkRow.modelData.name || "")) ? "tv" : "speaker"
                                color: sinkRow.current ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }
                            StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.shortSink(sinkRow.modelData); font: Tokens.font.body.medium; color: Colours.palette.m3onSurface }
                            MaterialIcon { visible: sinkRow.current; text: "check"; color: Colours.palette.m3primary }
                        }
                        StateLayer { anchors.fill: parent; radius: Tokens.rounding.medium; onClicked: { Audio.setAudioSink(sinkRow.modelData); root.outputsOpen = false; } }
                    }
                }
            }
        }

        // ---- screen recording ----
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: recCol.implicitHeight + 24
            radius: Tokens.rounding.large
            color: root.tileColour

            ColumnLayout {
                id: recCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 12
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    StyledRect {
                        implicitWidth: 38; implicitHeight: 38; radius: 19
                        color: Recorder.running ? Colours.palette.m3error : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
                        MaterialIcon { anchors.centerIn: parent; text: Recorder.running ? (Recorder.paused ? "pause" : "fiber_manual_record") : "screen_record"; color: Recorder.running ? Colours.palette.m3onError : Colours.palette.m3onSurfaceVariant }
                    }
                    ColumnLayout {
                        spacing: 0
                        StyledText { text: "Screen recording"; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                        StyledText {
                            text: {
                                if (!Recorder.running) return "Choose what to record";
                                const t = Math.floor(Recorder.elapsed);
                                return (Recorder.paused ? "Paused · " : "Recording · ") + Math.floor(t / 60) + ":" + String(t % 60).padStart(2, "0");
                            }
                            font: Tokens.font.body.small
                            color: Recorder.running ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                        }
                    }
                    Item { Layout.fillWidth: true }
                    RoundTile { visible: Recorder.running; small: true; icon: Recorder.paused ? "play_arrow" : "pause"; onClicked: Recorder.togglePause() }
                    RoundTile { visible: Recorder.running; small: true; on: true; icon: "stop"; onClicked: Recorder.stop() }
                    RoundTile { visible: !Recorder.running; small: true; icon: "folder_open"; onClicked: { root.screenState.controlCenter = false; Quickshell.execDetached(["xdg-open", Paths.recsdir]); } }
                }

                GridLayout {
                    visible: !Recorder.running
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 8
                    uniformCellWidths: true

                    Repeater {
                        model: [["fullscreen", "Screen", []], ["screenshot_region", "Region", ["-r"]], ["mic", "With sound", ["-s"]]]
                        StyledRect {
                            id: modeBtn
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 62
                            radius: Tokens.rounding.medium
                            color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3
                                MaterialIcon { Layout.alignment: Qt.AlignHCenter; text: modeBtn.modelData[0]; color: Colours.palette.m3primary }
                                StyledText { Layout.alignment: Qt.AlignHCenter; text: modeBtn.modelData[1]; font: Tokens.font.label.medium; color: Colours.palette.m3onSurface }
                            }
                            StateLayer { anchors.fill: parent; radius: parent.radius; onClicked: { root.screenState.controlCenter = false; Recorder.start(modeBtn.modelData[2]); } }
                        }
                    }
                }
            }
        }

        // ---- now playing ----
        StyledRect {
            visible: root.player !== null
            Layout.fillWidth: true
            Layout.preferredHeight: 76
            radius: Tokens.rounding.large
            color: root.tileColour

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                StyledClippingRect {
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 56
                    radius: Tokens.rounding.medium
                    color: Colours.palette.m3tertiaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: artImg.status !== Image.Ready
                        text: "music_note"
                        color: Colours.palette.m3onTertiaryContainer
                        fontStyle: Tokens.font.icon.large
                    }
                    Image {
                        id: artImg
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        source: root.player?.trackArtUrl ?? ""
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.player?.trackTitle || "Not playing"; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                    StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.player?.trackArtist || (root.player?.identity ?? ""); font: Tokens.font.body.small; color: Colours.palette.m3onSurfaceVariant }
                }
                RoundTile { small: true; icon: "skip_previous"; onClicked: root.player?.previous() }
                RoundTile { small: true; icon: root.player?.isPlaying ? "pause" : "play_arrow"; on: true; onClicked: root.player?.togglePlaying() }
                RoundTile { small: true; icon: "skip_next"; onClicked: root.player?.next() }
            }
        }

    }

    // ---------- components ----------
    component ConnRow: Item {
        id: cr
        property string icon
        property string title
        property string sub
        property bool on
        signal toggled

        Layout.fillWidth: true
        Layout.fillHeight: true

        RowLayout {
            anchors.fill: parent
            spacing: 12

            StyledRect {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                radius: 19
                color: cr.on ? Colours.palette.m3primary : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
                MaterialIcon { anchors.centerIn: parent; text: cr.icon; color: cr.on ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant }
                Behavior on color { CAnim {} }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText { text: cr.title; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: cr.sub; font: Tokens.font.body.small; color: Colours.palette.m3onSurfaceVariant }
            }
        }
        StateLayer { anchors.fill: parent; radius: Tokens.rounding.medium; onClicked: { cr.toggled(); } }
    }

    component BigTile: StyledRect {
        id: bt
        property string icon
        property string title
        property string sub
        property bool on
        signal clicked

        Layout.fillWidth: true
        Layout.preferredHeight: 92
        radius: Tokens.rounding.large
        color: on ? Colours.palette.m3primaryContainer : root.tileColour
        Behavior on color { CAnim {} }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 2
            MaterialIcon { text: bt.icon; color: bt.on ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary; fontStyle: Tokens.font.icon.medium }
            Item { Layout.fillHeight: true }
            StyledText { text: bt.title; font: Tokens.font.title.small; color: bt.on ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface }
            StyledText { text: bt.sub; font: Tokens.font.body.small; color: bt.on ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant }
        }
        StateLayer { anchors.fill: parent; radius: parent.radius; onClicked: { bt.clicked(); } }
    }

    component RoundTile: StyledRect {
        id: rt
        property string icon
        property bool on
        property bool small
        signal clicked

        Layout.fillWidth: !small
        Layout.preferredHeight: small ? 36 : 54
        Layout.preferredWidth: small ? 36 : -1
        radius: small ? 18 : Tokens.rounding.large
        color: on ? Colours.palette.m3primary : root.tileColour
        Behavior on color { CAnim {} }

        MaterialIcon { anchors.centerIn: parent; text: rt.icon; color: rt.on ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface }
        StateLayer { anchors.fill: parent; radius: parent.radius; onClicked: { rt.clicked(); } }
    }

    component SliderTile: StyledRect {
        id: st
        property string title
        property string subtitle
        property string icon
        property real value
        property bool expandable
        property bool expanded
        signal moved(real v)
        signal iconClicked
        signal titleClicked

        Layout.fillWidth: true
        implicitHeight: stCol.implicitHeight + 24
        radius: Tokens.rounding.large
        color: root.tileColour

        ColumnLayout {
            id: stCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText { text: st.title; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                    RowLayout {
                        visible: st.subtitle !== ""
                        Layout.fillWidth: true
                        spacing: 2
                        StyledText {
                            Layout.maximumWidth: 260; elide: Text.ElideRight; text: st.subtitle; font: Tokens.font.body.small
                            color: st.expandable ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            MouseArea { anchors.fill: parent; enabled: st.expandable; cursorShape: Qt.PointingHandCursor; onClicked: st.titleClicked() }
                        }
                        MaterialIcon {
                            visible: st.expandable; text: st.expanded ? "expand_less" : "expand_more"; color: Colours.palette.m3primary; fontStyle: Tokens.font.icon.small
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: st.titleClicked() }
                        }
                        Item { Layout.fillWidth: true }
                    }
                }
                StyledText { Layout.alignment: Qt.AlignTop; text: Math.round(Math.max(0, Math.min(1, st.value)) * 100) + "%"; font: Tokens.font.label.large; color: Colours.palette.m3onSurfaceVariant }
            }

            Item {
                id: track
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                property real shown: Math.max(0, Math.min(1, st.value))

                StyledRect {
                    anchors.fill: parent
                    radius: height / 2
                    color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
                }
                StyledRect {
                    width: Math.max(height, parent.width * track.shown)
                    height: parent.height
                    radius: height / 2
                    color: Colours.palette.m3primary
                    Behavior on width { enabled: !drag.pressed; Anim {} }
                }
                MaterialIcon {
                    x: 7
                    anchors.verticalCenter: parent.verticalCenter
                    text: st.icon
                    color: Colours.palette.m3onPrimary
                    fontStyle: Tokens.font.icon.small
                }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function upd(mx: real): void { st.moved(Math.max(0, Math.min(1, mx / width))); }
                    onPressed: m => { if (m.x < 30) st.iconClicked(); else upd(m.x); }
                    onPositionChanged: m => { if (pressed && m.x >= 30) upd(m.x); }
                }
            }
        }
    }
}
