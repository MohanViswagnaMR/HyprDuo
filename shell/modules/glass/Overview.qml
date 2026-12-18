import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Nava-style workspace overview: live desk previews for the current screen.
// Click a desk to switch · click a window to focus it · drag a window onto another desk to move it.
PanelWindow {
    id: ov
    visible: Glass.overviewOpen || fade.running
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glass-overview"
    WlrLayershell.keyboardFocus: Glass.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    property real shown: Glass.overviewOpen ? 1 : 0
    Behavior on shown { NumberAnimation { id: fade; duration: 220; easing.type: Easing.InOutQuad } }

    readonly property var hmon: Hyprland.monitorFor(screen)
    readonly property int activeId: hmon?.activeWorkspace?.id ?? 1
    readonly property int base: Math.floor((activeId - 1) / 10) * 10
    readonly property real monX: hmon?.lastIpcObject?.x ?? 0
    readonly property real monY: hmon?.lastIpcObject?.y ?? 0
    readonly property real monW: screen?.width ?? 1920
    readonly property real monH: screen?.height ?? 1080

    readonly property var desks: {
        const ws = Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === screen?.name).sort((a, b) => a.id - b.id);
        const out = ws.map(w => ({ id: w.id, ws: w }));
        if (!out.some(d => d.id === activeId)) out.push({ id: activeId, ws: null });
        out.sort((a, b) => a.id - b.id);
        // a "new desk" slot: first free number in this screen's block
        for (let i = 1; i <= 9; i++) if (!out.some(d => d.id === base + i)) { out.push({ id: base + i, ws: null, isNew: true }); break; }
        return out;
    }
    property int selected: 0
    property var dragWin: null        // HyprlandToplevel being dragged
    property point dragPos

    function close() { Glass.overviewOpen = false; }
    function hypr(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]); }
    function goTo(id) { hypr('hl.dispatch(hl.dsp.focus({ workspace = "' + id + '" }))'); close(); }
    function focusWin(t) { hypr('hl.dispatch(hl.dsp.focus({ window = "address:' + t.lastIpcObject.address + '" }))'); close(); }
    function moveWin(t, id) { hypr('hl.dispatch(hl.dsp.window.move({ workspace = "' + id + '", window = "address:' + t.lastIpcObject.address + '", follow = false }))'); Qt.callLater(() => Hyprland.refreshToplevels()); }

    // current wallpaper for the desk backgrounds
    property string wallpaper: ""
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/caelestia/wallpaper/path.txt"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: ov.wallpaper = text().trim()
    }

    Connections {
        target: Glass
        function onOverviewOpenChanged() {
            if (Glass.overviewOpen) {
                Hyprland.refreshMonitors(); Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels();
                ov.selected = Math.max(0, ov.desks.findIndex(d => d.id === ov.activeId));
                keys.forceActiveFocus();
            }
        }
    }

    // ---- backdrop ----
    Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.surface, Theme.light ? 0.45 : 0.5); opacity: ov.shown }
    MouseArea { anchors.fill: parent; onClicked: ov.close() }

    Item {
        id: keys
        focus: true
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Escape) { ov.close(); ev.accepted = true; }
            else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) { ov.selected = (ov.selected + 1) % ov.desks.length; ev.accepted = true; }
            else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) { ov.selected = (ov.selected - 1 + ov.desks.length) % ov.desks.length; ev.accepted = true; }
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { ov.goTo(ov.desks[ov.selected].id); ev.accepted = true; }
            else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) { ov.goTo(ov.base + (ev.key - Qt.Key_0)); ev.accepted = true; }
        }
    }

    // ---- content ----
    Column {
        anchors.centerIn: parent
        spacing: 26
        opacity: ov.shown

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Workspaces"
            font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Bold; font.letterSpacing: 2
            color: Theme.m3onSurfaceVariant
        }

        Row {
            id: deskRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 28
            readonly property real cardW: Math.min(560, (ov.width - 160 - spacing * (ov.desks.length - 1)) / Math.max(1, ov.desks.length))
            readonly property real cardH: cardW * ov.monH / ov.monW

            Repeater {
                id: deskRep
                model: ov.desks

                Column {
                    id: desk
                    required property var modelData
                    required property int index
                    readonly property bool active: modelData.id === ov.activeId
                    readonly property bool sel: index === ov.selected
                    readonly property var wins: (modelData.ws?.toplevels.values ?? []).filter(t => t.lastIpcObject?.at)
                    property bool dropHover: false
                    spacing: 12

                    Rectangle {
                        id: card
                        width: deskRow.cardW; height: deskRow.cardH
                        radius: 18
                        color: Theme.track
                        border.width: desk.active ? 3 : desk.sel || cm.containsMouse || desk.dropHover ? 2 : 1
                        border.color: desk.active ? Theme.primary : desk.sel || cm.containsMouse || desk.dropHover ? Qt.alpha(Theme.primary, 0.6) : Theme.stroke
                        scale: desk.dropHover ? 1.04 : cm.containsMouse ? 1.02 : 1
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        // glow under the current desk
                        Rectangle {
                            visible: desk.active
                            anchors.fill: parent; anchors.margins: -8; radius: parent.radius + 8; z: -1
                            color: Qt.alpha(Theme.primary, 0.18)
                        }

                        ClipBox {
                            anchors.fill: parent; anchors.margins: card.border.width
                            radius: card.radius - card.border.width

                            Image {
                                anchors.fill: parent
                                visible: !desk.modelData.isNew
                                source: ov.wallpaper ? "file://" + ov.wallpaper : ""
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(640, 400); asynchronous: true
                                opacity: 0.9
                            }

                            // windows, scaled into the card
                            Repeater {
                                model: desk.wins
                                Item {
                                    id: wv
                                    required property var modelData
                                    readonly property var ipc: modelData.lastIpcObject
                                    readonly property real s: card.width / ov.monW
                                    x: (ipc.at[0] - ov.monX) * s; y: (ipc.at[1] - ov.monY) * s
                                    width: ipc.size[0] * s; height: ipc.size[1] * s
                                    opacity: ov.dragWin === modelData ? 0.3 : 1

                                    Rectangle { anchors.fill: parent; radius: 6; color: Theme.surface; border.width: wm.containsMouse ? 2 : 0; border.color: Theme.primary }
                                    ScreencopyView {
                                        anchors.fill: parent; anchors.margins: 1
                                        captureSource: Glass.overviewOpen ? wv.modelData.wayland : null
                                        live: false
                                    }
                                    Image {
                                        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: Math.min(10, parent.height * 0.08)
                                        width: Math.min(34, parent.width * 0.4); height: width; sourceSize: Qt.size(68, 68); asynchronous: true
                                        source: Quickshell.iconPath(DesktopEntries.heuristicLookup(wv.ipc.class)?.icon ?? (wv.ipc.class ?? "").toLowerCase(), "application-x-executable")
                                    }
                                    MouseArea {
                                        id: wm
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                        property point start
                                        onPressed: m => start = Qt.point(m.x, m.y)
                                        onPositionChanged: m => {
                                            if (!pressed) return;
                                            if (!ov.dragWin && Math.hypot(m.x - start.x, m.y - start.y) > 8) ov.dragWin = wv.modelData;
                                            if (ov.dragWin) {
                                                ov.dragPos = mapToItem(ov.contentItem, m.x, m.y);
                                                for (let i = 0; i < deskRep.count; i++) {
                                                    const d = deskRep.itemAt(i);
                                                    const p = d.mapFromItem(ov.contentItem, ov.dragPos.x, ov.dragPos.y);
                                                    d.dropHover = p.x >= 0 && p.y >= 0 && p.x <= d.width && p.y <= deskRow.cardH && d !== desk;
                                                }
                                            }
                                        }
                                        onReleased: {
                                            if (ov.dragWin) {
                                                for (let i = 0; i < deskRep.count; i++) {
                                                    const d = deskRep.itemAt(i);
                                                    if (d.dropHover) ov.moveWin(ov.dragWin, d.modelData.id);
                                                    d.dropHover = false;
                                                }
                                                ov.dragWin = null;
                                            }
                                        }
                                        onClicked: if (!ov.dragWin) ov.focusWin(wv.modelData)
                                    }
                                }
                            }

                            // new desk
                            Column {
                                visible: !!desk.modelData.isNew
                                anchors.centerIn: parent; spacing: 6
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "add"; font.family: Theme.icons; font.pixelSize: 40; color: Theme.primary }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "New desk"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.m3onSurface }
                            }
                            Text {
                                visible: !desk.modelData.isNew && desk.wins.length === 0
                                anchors.centerIn: parent
                                text: "Empty"; font.family: Theme.font; font.pixelSize: 13; color: "white"; style: Text.Raised; styleColor: "#55000000"
                            }
                        }

                        MouseArea { id: cm; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ov.goTo(desk.modelData.id) }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8
                        Rectangle {
                            visible: desk.active
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8; height: 8; radius: 4; color: Theme.primary
                        }
                        Text {
                            text: desk.modelData.isNew ? "NEW" : "DESK " + (((desk.modelData.id - 1) % 10) + 1)
                            font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Bold; font.letterSpacing: 2
                            color: desk.active ? Theme.primary : Theme.m3onSurfaceVariant
                        }
                        Text {
                            visible: desk.wins.length > 0
                            text: desk.wins.length + (desk.wins.length === 1 ? " window" : " windows")
                            font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant
                        }
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Click a desk to switch · drag a window onto a desk to move it · ←/→ Enter · Esc"
            font.family: Theme.font; font.pixelSize: 12; color: Theme.m3onSurfaceVariant
        }
    }

    // drag ghost
    Rectangle {
        visible: ov.dragWin !== null
        x: ov.dragPos.x - 30; y: ov.dragPos.y - 30
        width: 60; height: 60; radius: 16
        color: Qt.alpha(Theme.surface, 0.9); border.width: 2; border.color: Theme.primary
        Image {
            anchors.centerIn: parent; width: 36; height: 36; sourceSize: Qt.size(72, 72)
            source: ov.dragWin ? Quickshell.iconPath(DesktopEntries.heuristicLookup(ov.dragWin.lastIpcObject?.class ?? "")?.icon ?? "", "application-x-executable") : ""
        }
    }

    component ClipBox: Item {
        property real radius
        clip: true
    }
}
