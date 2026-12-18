// LOCAL PATCH (2026-11-26): floating pills in the top gap, separate from the Dynamic Island.
// Left: active application (icon, app name, window title). Right: mic state, CPU, RAM, network down/up.
// Display only (no input region), so clicks pass through to the frame/hover zones.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import HyprDuo.Config
import HyprDuo.Services
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    readonly property real pillHeight: 34
    readonly property real floatTop: 8
    readonly property real sideMargin: 14

    readonly property var win: Hypr.activeToplevel
    readonly property bool winHere: !!win && (Hypr.focusedMonitor?.name ?? "") === screen.name && (win.title ?? "") !== ""
    readonly property var entry: win ? DesktopEntries.heuristicLookup(win.lastIpcObject?.class ?? "") : null

    ServiceRef { service: Cpu }
    ServiceRef { service: Memory }
    ServiceRef { service: NetworkUsage }

    function rate(b: real): string {
        b = b ?? 0;
        if (b >= 1048576) return (b / 1048576).toFixed(b >= 10485760 ? 0 : 1) + "M";
        if (b >= 10240) return Math.round(b / 1024) + "K";
        return (b / 1024).toFixed(1) + "K";
    }

    // ---------------- left: active application ----------------
    Pill {
        id: appPill

        anchors.left: parent.left
        anchors.leftMargin: root.sideMargin
        shown: root.winHere && !root.screenState.dashboard

        RowLayout {
            id: appRow
            anchors.centerIn: parent
            spacing: 8

            Item {
                implicitWidth: 20
                implicitHeight: 20
                IconImage {
                    id: appIcon
                    anchors.fill: parent
                    asynchronous: true
                    source: root.entry?.icon ? Quickshell.iconPath(root.entry.icon, true) : ""
                    visible: status === Image.Ready
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: Icons.getAppCategoryIcon(root.win?.lastIpcObject?.class ?? "", "desktop_windows")
                    color: Colours.palette.m3primary
                    fontStyle: Tokens.font.icon.small
                }
            }
            StyledText {
                text: root.entry?.name || (root.win?.lastIpcObject?.class ?? "")
                font: Tokens.font.label.large
                color: Colours.palette.m3onSurface
            }
            StyledRect {
                visible: titleText.text !== ""
                implicitWidth: 4; implicitHeight: 4; radius: 2
                color: Colours.palette.m3primary
            }
            StyledText {
                id: titleText
                Layout.maximumWidth: 340
                elide: Text.ElideRight
                text: {
                    const t = root.win?.title ?? "";
                    const n = root.entry?.name ?? "";
                    // drop the trailing " - App Name" most apps append
                    return n && t.endsWith(" - " + n) ? t.slice(0, -(n.length + 3)) : (t === n ? "" : t);
                }
                font: Tokens.font.body.medium
                color: Colours.palette.m3onSurfaceVariant
            }
        }
        contentWidth: appRow.implicitWidth
    }

    // ---------------- right: system stats ----------------
    Pill {
        id: statsPill

        anchors.right: parent.right
        anchors.rightMargin: root.sideMargin
        shown: !root.screenState.dashboard && !root.screenState.controlCenter

        RowLayout {
            id: statsRow
            anchors.centerIn: parent
            spacing: 10

            // LOCAL PATCH (2026-12-15): mic on/off indicator
            MaterialIcon {
                text: Audio.sourceMuted ? "mic_off" : "mic"
                color: Audio.sourceMuted ? Colours.palette.m3error : Colours.palette.m3primary
                fontStyle: Tokens.font.icon.small
            }
            StyledRect { implicitWidth: 1; implicitHeight: 14; color: Colours.palette.m3outlineVariant }

            Stat { icon: "memory"; value: `${Math.round(Cpu.percentage * 100)}%`; tint: Colours.palette.m3primary; fixed: 34 }
            Stat { icon: "memory_alt"; value: `${Math.round(Memory.percentage * 100)}%`; tint: Colours.palette.m3tertiary; fixed: 34 }
            StyledRect { implicitWidth: 1; implicitHeight: 14; color: Colours.palette.m3outlineVariant }
            Stat { icon: "arrow_downward"; value: root.rate(NetworkUsage.downloadSpeed); tint: Colours.palette.m3secondary; fixed: 40 }
            Stat { icon: "arrow_upward"; value: root.rate(NetworkUsage.uploadSpeed); tint: Colours.palette.m3secondary; fixed: 40 }
        }
        contentWidth: statsRow.implicitWidth
    }

    component Pill: Item {
        id: pill

        property bool shown: true
        property real contentWidth: 0
        default property alias content: inner.data

        y: shown ? root.floatTop : -root.pillHeight - 10
        implicitWidth: contentWidth + 28
        implicitHeight: root.pillHeight
        opacity: shown ? 1 : 0
        visible: opacity > 0

        Behavior on y { Anim { type: Anim.DefaultSpatial } }
        Behavior on opacity { Anim {} }
        Behavior on implicitWidth { Anim { type: Anim.DefaultSpatial } }

        StyledRect {
            anchors.fill: parent
            radius: height / 2
            color: Colours.tPalette.m3surface
            border.width: 1
            border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.5)

            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.alpha(Colours.palette.m3shadow, 0.45)
                shadowBlur: 0.6
                shadowVerticalOffset: 2
                blurMax: 16
            }
        }

        Item {
            id: inner
            anchors.fill: parent
            clip: true
        }
    }

    component Stat: RowLayout {
        id: stat
        required property string icon
        required property string value
        property color tint
        property real fixed: 0
        spacing: 2
        MaterialIcon {
            text: stat.icon
            color: stat.tint
            fontStyle: Tokens.font.icon.small
        }
        StyledText {
            Layout.preferredWidth: stat.fixed > 0 ? stat.fixed : implicitWidth
            text: stat.value
            font: Tokens.font.label.large
            color: Colours.palette.m3onSurface
        }
    }
}
