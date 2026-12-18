// LOCAL PATCH: native command bar (Spotlight/Raycast style). Drops down from the top edge, centre.
// Open: Super+Space, `hyprduo shell drawers toggle commandBar`, or `hyprduo shell commandbar search <text>`.
// Replaces the old glass add-on CommandBar.qml.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import HyprDuo.Config
import qs.components

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    readonly property bool shouldBeActive: screenState.commandBar
    readonly property real maxHeight: Math.round(screen.height * 0.62)
    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive) {
            // only one big panel at a time
            screenState.dashboard = false;
            screenState.appLibrary = false;
            screenState.launcher = false;
            implicitHeight = Qt.binding(() => content.implicitHeight);
        } else {
            implicitHeight = implicitHeight; // break binding during the close animation
        }
    }

    visible: offsetScale < 1
    anchors.topMargin: (-implicitHeight - 5) * offsetScale
    implicitWidth: 720
    implicitHeight: content.implicitHeight
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right

        active: root.shouldBeActive || root.visible

        sourceComponent: Content {
            screenState: root.screenState
            maxHeight: root.maxHeight
        }
    }
}
