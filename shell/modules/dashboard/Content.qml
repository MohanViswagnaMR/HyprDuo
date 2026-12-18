// LOCAL PATCH (2026-11-26): the top dashboard uses the same vorssaint-style pages as the opened
// Dynamic Island (modules/topbar/IslandPages.qml): coloured section buttons, one page at a time.
// Previous "Live Activity" layout: ~/.local/share/rice-backups/2026-11-26-island-vorssaint/dashboard-Content.liveactivity.qml
pragma ComponentBehavior: Bound

import QtQuick
import HyprDuo.Config
import qs.components
import qs.components.filedialog
import qs.modules.topbar as TopBar

Item {
    id: root

    required property ScreenState screenState
    required property FileDialog facePicker // kept for the Wrapper's interface

    readonly property real padding: 18
    readonly property real nonAnimWidth: 760
    readonly property real nonAnimHeight: pages.implicitHeight + padding * 2 - 4

    implicitWidth: nonAnimWidth
    implicitHeight: nonAnimHeight

    TopBar.IslandState {
        id: state
        screenState: root.screenState
        active: root.screenState.dashboard
    }

    TopBar.IslandPages {
        id: pages

        island: state
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.padding
        anchors.topMargin: root.padding - 6
    }

    Connections {
        target: root.screenState
        function onDashboardChanged(): void {
            if (root.screenState.dashboard)
                pages.openDefault();
        }
    }
    Component.onCompleted: pages.openDefault()
}
