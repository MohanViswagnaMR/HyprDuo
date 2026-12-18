// LOCAL PATCH: native App Library (iOS App Library style) — grows out of the bottom frame like the launcher.
// Open: tap Super, Super+A, dock ⋮⋮ button, or `hyprduo shell drawers toggle appLibrary`.
// Replaces the old glass add-on AppLauncher.qml. Pins/usage/view live in glass settings.json (GlassSettings).
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import HyprDuo.Config
import qs.components

Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    readonly property bool shouldBeActive: screenState.appLibrary
    // whole screen minus the frame, the top-bar tab exclusion and some air
    readonly property real maxHeight: screen.height - Config.border.thickness * 2 - 36 - Tokens.padding.extraLarge * 2
    readonly property real maxWidth: screen.width - Config.border.thickness * 2 - 120
    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: {
        if (shouldBeActive) {
            screenState.launcher = false;
            screenState.commandBar = false;
            screenState.dashboard = false;
            implicitHeight = Qt.binding(() => content.implicitHeight);
        } else {
            implicitHeight = implicitHeight; // break binding during the close animation
        }
    }

    visible: offsetScale < 1
    anchors.bottomMargin: (-implicitHeight - 5) * offsetScale
    implicitWidth: Math.min(1000, maxWidth)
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
