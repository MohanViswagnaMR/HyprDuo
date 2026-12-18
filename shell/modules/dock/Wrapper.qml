// LOCAL PATCH: native dock drawer. Grows out of the bottom frame like the launcher.
// Pinned apps / auto-hide come from the glass add-on settings (~/.config/hyprduo/settings.json).
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import HyprDuo.Config
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    property var pinned: []
    property bool autohide: true

    FileView {
        path: Quickshell.env("HOME") + "/.config/hyprduo/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text());
                root.pinned = j.pinned ?? [];
                root.autohide = j.dockAutohide ?? true;
            } catch (e) {}
        }
    }

    readonly property bool wsEmpty: (Hypr.monitorFor(screen)?.activeWorkspace?.toplevels.values.length ?? 0) === 0
    readonly property bool shouldBeActive: !screenState.launcher && !screenState.appLibrary && (screenState.dock || !autohide || wsEmpty)

    property real offsetScale: shouldBeActive ? 0 : 1

    visible: offsetScale < 1
    anchors.bottomMargin: (-implicitHeight - 5) * offsetScale
    implicitWidth: row.implicitWidth + Tokens.padding.large * 2
    implicitHeight: row.implicitHeight + Tokens.padding.large * 2
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    function entryFor(id: string): var {
        const apps = DesktopEntries.applications.values;
        return apps.find(e => e.id === id) ?? apps.find(e => e.id.toLowerCase() === id.toLowerCase()) ?? null;
    }
    function windowsFor(entry: var, id: string): var {
        const keys = [id, entry?.id, entry?.startupClass].filter(k => k).map(k => k.toLowerCase());
        return ToplevelManager.toplevels.values.filter(t => keys.includes((t.appId || "").toLowerCase()));
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        DockItem {
            iconName: "apps"
            onActivated: root.screenState.appLibrary = !root.screenState.appLibrary
        }

        DockItem {
            iconName: "view_carousel"
            onActivated: Quickshell.execDetached(["qs", "ipc", "-c", "glass", "call", "glass", "overview"])
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 1
            implicitHeight: 32
            color: Colours.palette.m3outlineVariant
        }

        Repeater {
            model: root.pinned

            DockItem {
                required property string modelData
                readonly property var entry: root.entryFor(modelData)
                readonly property var wins: root.windowsFor(entry, modelData)

                visible: entry !== null
                iconSource: entry ? Quickshell.iconPath(entry.icon, "application-x-executable") : ""
                running: wins.length > 0
                onActivated: wins.length > 0 ? wins[0].activate() : entry.execute()
            }
        }
    }

    component DockItem: Item {
        id: item

        property string iconSource
        property string iconName
        property bool running
        signal activated

        implicitWidth: 52
        implicitHeight: 56

        StyledRect {
            anchors.centerIn: parent
            implicitWidth: 48
            implicitHeight: 48
            radius: Tokens.rounding.large
            color: Colours.palette.m3onSurface
            opacity: mouse.pressed ? 0.12 : mouse.containsMouse ? 0.08 : 0

            Behavior on opacity {
                Anim {}
            }
        }

        IconImage {
            visible: item.iconSource !== ""
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -2
            implicitSize: 38
            source: item.iconSource
            scale: mouse.pressed ? 0.9 : mouse.containsMouse ? 1.08 : 1

            Behavior on scale {
                Anim {}
            }
        }

        MaterialIcon {
            visible: item.iconName !== ""
            anchors.centerIn: parent
            text: item.iconName
            color: Colours.palette.m3primary
            fontStyle: Tokens.font.icon.large
        }

        StyledRect {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            implicitWidth: item.running ? 14 : 0
            implicitHeight: 4
            radius: 2
            color: Colours.palette.m3primary

            Behavior on implicitWidth {
                Anim {}
            }
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: item.activated()
        }
    }
}
