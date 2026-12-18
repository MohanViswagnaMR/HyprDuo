pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import HyprDuo.Config
import qs.modules.bar as Bar

Region {
    id: root

    required property Bar.BarWrapper bar
    required property Panels panels
    required property var win

    readonly property real borderThickness: win.contentItem.Config.border.thickness
    readonly property real clampedThickness: win.contentItem.Config.border.clampedThickness

    x: bar.clampedWidth + win.dragMaskPadding
    y: clampedThickness + win.dragMaskPadding
    width: win.width - bar.clampedWidth - clampedThickness - win.dragMaskPadding * 2
    height: win.height - clampedThickness * 2 - win.dragMaskPadding * 2
    intersection: Intersection.Xor

    R {
        panel: root.panels.dashboard
        y: 0
        height: panel.height * (1 - root.panels.dashboard.offsetScale) + root.borderThickness
    }

    R {
        panel: root.panels.launcher
        y: root.win.height - height
        height: panel.height * (1 - root.panels.launcher.offsetScale) + root.borderThickness
    }

    R { // LOCAL PATCH: command bar
        panel: root.panels.commandBar
        y: 0
        height: panel.height * (1 - root.panels.commandBar.offsetScale) + root.borderThickness
    }

    R { // LOCAL PATCH: App Library
        panel: root.panels.appLibrary
        y: root.win.height - height
        height: panel.height * (1 - root.panels.appLibrary.offsetScale) + root.borderThickness
    }

    R { // LOCAL PATCH: control center
        panel: root.panels.controlCenter
        y: 0
        height: panel.height * (1 - root.panels.controlCenter.offsetScale) + root.borderThickness
    }

    R { // LOCAL PATCH: top-bar tab
        panel: root.panels.topBar
        y: 0
        height: panel.height * (1 - root.panels.topBar.offsetScale) + root.borderThickness
    }

    R { // LOCAL PATCH: native dock
        panel: root.panels.dock
        y: root.win.height - height
        height: panel.height * (1 - root.panels.dock.offsetScale) + root.borderThickness
    }

    R {
        id: sessionRegion

        panel: root.panels.sessionWrapper
        x: root.win.width - width
        width: panel.width * (1 - root.panels.session.offsetScale) + root.borderThickness + sidebarRegion.width
    }

    R {
        id: sidebarRegion

        panel: root.panels.sidebar
        x: root.win.width - width
        width: panel.width * (1 - root.panels.sidebar.offsetScale) + root.borderThickness
    }

    R {
        panel: root.panels.osdWrapper
        x: root.win.width - width
        width: panel.width * (1 - root.panels.osd.offsetScale) + root.borderThickness + sessionRegion.width
    }

    R {
        panel: root.panels.notifications
        y: 0
        height: panel.height + root.borderThickness
    }

    R {
        panel: root.panels.utilities
        y: root.win.height - height
        height: panel.height * (1 - root.panels.utilities.offsetScale) + root.borderThickness
    }

    R {
        panel: root.panels.popoutsWrapper
        width: panel.width * (1 - root.panels.popoutsWrapper.offsetScale)
    }

    component R: Region {
        required property Item panel

        x: panel.x + root.bar.implicitWidth
        y: panel.y + root.borderThickness
        width: panel.width
        height: panel.height
        intersection: Intersection.Subtract
    }
}
