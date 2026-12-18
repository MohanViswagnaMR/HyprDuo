// LOCAL PATCH: Dynamic Island for notifications + now playing.
// Settings: ~/.config/caelestia/island.json (position, margin, idle). Right-click the island to move it.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.services
import HyprDuo.Config

Scope {
    id: root

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/caelestia/island.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: cfg
            // top-left | top-center | top-right | center-left | center-right | bottom-left | bottom-center | bottom-right
            property string position: "top-center"
            property int margin: 8
            // "pill" = always show a small pill, "hidden" = only appear for notifications/music
            property string idle: "pill"
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property ShellScreen modelData
            screen: modelData
            visible: Hyprland.focusedMonitor?.name === modelData.name

            readonly property string pos: cfg.position
            readonly property bool isTop: pos.startsWith("top")
            readonly property bool isBottom: pos.startsWith("bottom")
            readonly property bool isLeft: pos.endsWith("left")
            readonly property bool isRight: pos.endsWith("right")

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hyprduo-island"
            // top-centre = top bar: position from the screen edge (past the frame) and ignore the strip we reserve below
            readonly property bool topBar: pos === "top-center" && cfg.idle === "pill"
            exclusionMode: topBar ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: 0
            anchors {
                top: win.isTop
                bottom: win.isBottom
                left: win.isLeft
                right: win.isRight
            }
            margins { top: (topBar ? GlobalConfig.border.thickness : 0) + cfg.margin; bottom: cfg.margin; left: cfg.margin; right: cfg.margin }

            // reserve a strip so windows start below the top-bar island
            PanelWindow {
                screen: win.modelData
                WlrLayershell.namespace: "hyprduo-island-reserve"
                anchors { top: true; left: true; right: true }
                implicitHeight: 1
                exclusiveZone: win.topBar ? 34 + cfg.margin : 0
                color: "transparent"
                mask: Region {}
            }
            implicitWidth: 460
            implicitHeight: 280
            color: "transparent"
            mask: Region { item: island }

            SystemClock { id: islandClock; precision: SystemClock.Minutes }

            // ---- State ----
            readonly property var notifs: Notifs.popups.filter(n => !n.closed)
            readonly property var notif: notifs.length > 0 ? notifs[notifs.length - 1] : null
            readonly property var player: Players.active
            readonly property bool playing: player?.isPlaying ?? false
            property bool picker: false
            readonly property bool hovered: hover.hovered

            readonly property string mode: picker ? "picker"
                : notif ? "notif"
                : (player && hovered) ? "media"
                : playing ? "mediaIdle"
                : (cfg.idle === "hidden" || !(pos === "top-center" || pos === "bottom-center")) ? "none" : "idle"  // resting pill only makes sense centred

            readonly property size targetSize: {
                switch (mode) {
                case "picker": return Qt.size(300, 176);
                case "notif": return Qt.size(400, (notif?.body ? 96 : 72) + (notif?.actions.length > 0 ? 44 : 0));
                case "media": return Qt.size(380, 112);
                case "mediaIdle": return Qt.size(200, 38);
                case "idle": return Qt.size(clockRow.implicitWidth + 36, 34);
                default: return Qt.size(0, 0);
                }
            }

            onNotifChanged: if (notif) picker = false

            Rectangle {
                id: island
                width: win.targetSize.width
                height: win.targetSize.height
                visible: width > 1
                x: win.isLeft ? 0 : win.isRight ? parent.width - width : (parent.width - width) / 2
                y: win.isTop ? 0 : win.isBottom ? parent.height - height : (parent.height - height) / 2
                radius: Math.min(height / 2, 30)
                clip: true
                color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.78)
                border.width: 1
                border.color: Qt.alpha("#ffffff", Colours.light ? 0.6 : 0.12)

                Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

                HoverHandler { id: hover }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: win.picker = !win.picker
                }

                // ---- Idle pill ----
                Item {
                    anchors.fill: parent
                    opacity: win.mode === "idle" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    // top-bar clock (LOCAL PATCH): time · date; click opens the dashboard
                    Row {
                        id: clockRow
                        anchors.centerIn: parent
                        spacing: 8
                        Text { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(islandClock.date, "h:mm AP"); font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold; color: Colours.palette.m3onSurface }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 4; height: 4; radius: 2; color: Colours.palette.m3primary }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDate(islandClock.date, "ddd d MMM"); font.family: "Inter"; font.pixelSize: 13; color: Colours.palette.m3onSurfaceVariant }
                    }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Quickshell.execDetached(["hyprduo", "shell", "drawers", "toggle", "dashboard"]) }
                }

                // ---- Compact now playing ----
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 14
                    opacity: win.mode === "mediaIdle" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Art { Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14 }
                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: win.player?.trackTitle ?? ""; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold; color: Colours.palette.m3onSurface }
                    Equalizer { Layout.preferredWidth: 20; Layout.preferredHeight: 16 }
                }

                // ---- Expanded media ----
                RowLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 14
                    opacity: win.mode === "media" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                    Art { Layout.preferredWidth: 84; Layout.preferredHeight: 84; radius: 20 }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: win.player?.trackTitle || "Unknown"; font.family: "Inter"; font.pixelSize: 16; font.weight: Font.Bold; color: Colours.palette.m3onSurface }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: win.player?.trackArtist ?? ""; font.family: "Inter"; font.pixelSize: 13; color: Colours.palette.m3onSurfaceVariant }
                        Rectangle {
                            Layout.fillWidth: true; Layout.topMargin: 6; height: 4; radius: 2; color: Qt.alpha(Colours.palette.m3onSurface, 0.12)
                            Rectangle { height: parent.height; radius: 2; color: Colours.palette.m3primary; width: parent.width * Math.max(0, Math.min(1, (win.player?.position ?? 0) / Math.max(1, win.player?.length ?? 1))) }
                        }
                        RowLayout {
                            Layout.topMargin: 4; spacing: 6
                            IconBtn { icon: "skip_previous"; onClicked: win.player?.previous() }
                            IconBtn { icon: win.playing ? "pause" : "play_arrow"; filled: true; onClicked: win.player?.togglePlaying() }
                            IconBtn { icon: "skip_next"; onClicked: win.player?.next() }
                        }
                    }
                    Timer { running: win.mode === "media" && win.playing; interval: 1000; repeat: true; onTriggered: win.player?.positionChanged() }
                }

                // ---- Notification ----
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 8
                    opacity: win.mode === "notif" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 250 } }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 46; Layout.preferredHeight: 46; Layout.alignment: Qt.AlignTop
                            radius: 14; clip: true; color: Colours.palette.m3primaryContainer
                            Image {
                                id: nimg
                                anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                source: win.notif?.image ? Qt.resolvedUrl(win.notif.image) : win.notif?.appIcon ? Quickshell.iconPath(win.notif.appIcon, true) : ""
                            }
                            Text { anchors.centerIn: parent; visible: nimg.status !== Image.Ready; text: "notifications"; font.family: "Material Symbols Rounded"; font.pixelSize: 26; color: Colours.palette.m3onPrimaryContainer }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: win.notif?.appName || "Notification"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.5; color: Colours.palette.m3primary }
                                Text { visible: win.notifs.length > 1; text: "+" + (win.notifs.length - 1); font.family: "Inter"; font.pixelSize: 11; color: Colours.palette.m3onSurfaceVariant }
                                Text { text: win.notif?.timeStr ?? ""; font.family: "Inter"; font.pixelSize: 11; color: Colours.palette.m3onSurfaceVariant }
                            }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: win.notif?.summary ?? ""; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Bold; color: Colours.palette.m3onSurface }
                            Text {
                                Layout.fillWidth: true; visible: !!win.notif?.body
                                maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideRight; textFormat: Text.StyledText
                                text: win.notif?.body ?? ""; font.family: "Inter"; font.pixelSize: 12; color: Colours.palette.m3onSurfaceVariant
                            }
                        }
                        IconBtn { Layout.alignment: Qt.AlignTop; icon: "close"; small: true; onClicked: win.notif?.close() }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        visible: (win.notif?.actions.length ?? 0) > 0
                        Repeater {
                            model: win.notif?.actions ?? []
                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 17
                                color: am.containsMouse ? Colours.palette.m3primaryContainer : Qt.alpha(Colours.palette.m3onSurface, 0.07)
                                Text { anchors.centerIn: parent; text: parent.modelData.text; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold; color: Colours.palette.m3onSurface }
                                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.invoke() }
                            }
                        }
                    }

                    // Pause auto-hide while hovered; click body runs the default action
                    TapHandler {
                        onTapped: {
                            const a = win.notif?.actions ?? [];
                            const def = a.find(x => x.identifier === "default") ?? (a.length === 1 ? a[0] : null);
                            if (def) def.invoke(); else if (win.notif) win.notif.popup = false;
                        }
                    }
                }
                Binding { when: win.mode === "notif" && win.hovered; target: win.notif?.timer ?? null; property: "running"; value: false; restoreMode: Binding.RestoreNone }
                Connections {
                    target: hover
                    function onHoveredChanged() { if (!hover.hovered && win.notif) win.notif.timer.restart(); }
                }

                // ---- Position picker ----
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    opacity: win.mode === "picker" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Text { text: "Island position"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Bold; color: Colours.palette.m3onSurface }
                    GridLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        columns: 3; rowSpacing: 6; columnSpacing: 6
                        Repeater {
                            model: ["top-left", "top-center", "top-right", "center-left", "idle", "center-right", "bottom-left", "bottom-center", "bottom-right"]
                            Rectangle {
                                id: cell
                                required property string modelData
                                readonly property bool isIdle: modelData === "idle"
                                readonly property bool active: isIdle ? cfg.idle === "pill" : cfg.position === modelData
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 12
                                color: active ? Colours.palette.m3primary : pm.containsMouse ? Colours.palette.m3primaryContainer : Qt.alpha(Colours.palette.m3onSurface, 0.07)
                                Text {
                                    anchors.centerIn: parent
                                    text: cell.isIdle ? (cfg.idle === "pill" ? "visibility" : "visibility_off") : "crop_square"
                                    font.family: "Material Symbols Rounded"; font.pixelSize: cell.isIdle ? 20 : 14
                                    color: cell.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                                }
                                MouseArea {
                                    id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (cell.isIdle) cfg.idle = cfg.idle === "pill" ? "hidden" : "pill";
                                        else { cfg.position = cell.modelData; win.picker = false; }
                                    }
                                }
                            }
                        }
                    }
                }
                Timer { running: win.picker && !win.hovered; interval: 2500; onTriggered: win.picker = false }
            }

            // ---- Small components ----
            component Art: Rectangle {
                clip: true
                color: Colours.palette.m3tertiaryContainer
                Text { anchors.centerIn: parent; visible: artImg.status !== Image.Ready; text: "music_note"; font.family: "Material Symbols Rounded"; font.pixelSize: parent.height * 0.5; color: Colours.palette.m3onTertiaryContainer }
                Image { id: artImg; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: win.player?.trackArtUrl ?? "" }
            }

            component Equalizer: Row {
                spacing: 3
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: 3; radius: 1.5; anchors.bottom: parent.bottom
                        color: Colours.palette.m3primary
                        height: 4
                        SequentialAnimation on height {
                            running: win.playing; loops: Animation.Infinite
                            NumberAnimation { to: 6 + ((index * 7) % 10); duration: 260 + index * 70; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 4; duration: 240 + index * 50; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }

            component IconBtn: Rectangle {
                id: ib
                property string icon
                property bool filled: false
                property bool small: false
                signal clicked()
                implicitWidth: small ? 26 : 36; implicitHeight: implicitWidth; radius: implicitWidth / 2
                color: filled ? Colours.palette.m3primary : im.containsMouse ? Qt.alpha(Colours.palette.m3onSurface, 0.1) : "transparent"
                Text { anchors.centerIn: parent; text: ib.icon; font.family: "Material Symbols Rounded"; font.pixelSize: ib.small ? 16 : 22; color: ib.filled ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface }
                MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
            }
        }
    }
}
