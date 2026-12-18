import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The desktop layer: draggable end-4-style widgets + right-click menu. Sits under windows.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "glass-widgets"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    // Widgets only show on an empty workspace, so they never smudge through translucent windows.
    readonly property bool empty: (Hyprland.monitorFor(modelData)?.activeWorkspace?.toplevels.values.length ?? 0) === 0
    readonly property string sname: modelData.name
    readonly property real ww: width
    readonly property real hh: height

    Item {
        id: desk
        anchors.fill: parent
        opacity: win.empty ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 250 } }

        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: ev => { menu.x = Math.min(ev.position.x, win.ww - menu.width - 260); menu.y = Math.min(ev.position.y, win.hh - menu.height - 10); menu.open = true; }
        }
        TapHandler { acceptedButtons: Qt.LeftButton; onTapped: menu.open = false }

        Movable { wid: "image"; screenName: win.sname; defaultPos: Qt.point(360, 480); WImage {} }
        Movable { wid: "user"; screenName: win.sname; defaultPos: Qt.point(28, 28); WUser {} }
        Movable { wid: "worldClock"; screenName: win.sname; defaultPos: Qt.point(28, 176); WWorldClock {} }
        Movable { wid: "calendar"; screenName: win.sname; defaultPos: Qt.point(344, 176); WCalendar {} }
        Movable { wid: "converter"; screenName: win.sname; defaultPos: Qt.point(28, 404); WConverter {} }
        Movable { wid: "clock"; screenName: win.sname; defaultPos: Qt.point(win.ww - 330, 28); WClock {} }
        Movable { wid: "media"; screenName: win.sname; defaultPos: Qt.point(win.ww - 368, 318); WMedia {} }
        Movable { wid: "weather"; screenName: win.sname; defaultPos: Qt.point(win.ww - 368, 430); WWeather {} }
        Movable { wid: "resources"; screenName: win.sname; defaultPos: Qt.point(win.ww - 368, 556); WResources {} }

        // ---- Right-click menu ----
        Item {
            id: menu
            property bool open: false
            property bool widgetsOpen: false
            width: 250; height: menuCol.implicitHeight
            visible: open
            opacity: open ? 1 : 0
            scale: open ? 1 : 0.95
            transformOrigin: Item.TopLeft
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            onOpenChanged: if (!open) widgetsOpen = false

            ColumnLayout {
                id: menuCol
                width: parent.width
                spacing: 6

                // wallpaper strip
                GlassCard {
                    Layout.fillWidth: true; Layout.preferredHeight: 86; color: Theme.glassStrong
                    Row {
                        anchors.centerIn: parent; spacing: 6
                        Repeater {
                            model: FolderListModel {
                                folder: "file://" + Settings.home + "/Pictures/Wallpapers"
                                nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
                                showDirs: false
                                sortField: FolderListModel.Time
                            }
                            delegate: Rectangle {
                                required property string filePath
                                required property int index
                                visible: index < 4
                                width: 54; height: 70; radius: 12; clip: true; color: Theme.track
                                border.width: wm.containsMouse ? 2 : 0; border.color: Theme.primary
                                Image { anchors.fill: parent; anchors.margins: parent.border.width; fillMode: Image.PreserveAspectCrop; source: "file://" + parent.filePath; sourceSize: Qt.size(120, 150); asynchronous: true }
                                MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Glass.setWallpaper(parent.filePath); menu.open = false; } }
                            }
                        }
                    }
                }

                GlassCard {
                    Layout.fillWidth: true; Layout.preferredHeight: items.implicitHeight + 12; color: Theme.glassStrong
                    Column {
                        id: items
                        anchors.fill: parent; anchors.margins: 6
                        MenuItem { icon: "palette"; label: "Wallpaper & style"; onClicked: { Glass.openSettings("quick"); menu.open = false; } }
                        MenuItem { icon: Theme.light ? "dark_mode" : "light_mode"; label: Theme.light ? "Dark mode" : "Light mode"; onClicked: { Glass.setMode(Theme.light ? "dark" : "light"); menu.open = false; } }
                        MenuItem { icon: "widgets"; label: "Widgets"; arrow: true; active: menu.widgetsOpen; onClicked: menu.widgetsOpen = !menu.widgetsOpen }
                        MenuItem { icon: "settings"; label: "Settings"; onClicked: { Glass.openSettings("quick"); menu.open = false; } }
                    }
                }
            }

            // widgets submenu
            GlassCard {
                x: menu.width + 6; y: 92
                width: 230; height: sub.implicitHeight + 12
                color: Theme.glassStrong
                visible: menu.widgetsOpen
                Column {
                    id: sub
                    anchors.fill: parent; anchors.margins: 6
                    ToggleItem { label: "Lock widget positions"; icon: "lock"; checked: Settings.data.locked; onToggled: Settings.data.locked = !Settings.data.locked }
                    Rectangle { width: parent.width; height: 1; color: Theme.outline; opacity: 0.4 }
                    Repeater {
                        model: [["clock", "Clock", "schedule"], ["weather", "Weather", "partly_cloudy_day"], ["media", "Media", "music_note"], ["resources", "Resources", "monitoring"], ["calendar", "Calendar", "calendar_month"], ["worldClock", "World Clock", "public"], ["user", "User Card", "person"], ["image", "Custom Image", "image"], ["converter", "Image Converter", "transform"]]
                        ToggleItem {
                            required property var modelData
                            label: modelData[1]; icon: modelData[2]
                            checked: Settings.data.widgets[modelData[0]] !== false
                            onToggled: Settings.setWidget(modelData[0], !checked)
                        }
                    }
                    MenuItem { icon: "restart_alt"; label: "Reset layout"; onClicked: Settings.resetLayout() }
                }
            }
        }
    }

    component MenuItem: Rectangle {
        id: mi
        property string icon; property string label; property bool arrow: false; property bool active: false
        signal clicked()
        width: parent?.width ?? 200; height: 38; radius: 12
        color: mim.containsMouse || active ? Qt.alpha(Theme.primaryContainer, 0.8) : "transparent"
        Row { anchors.verticalCenter: parent.verticalCenter; x: 10; spacing: 10
            Text { text: mi.icon; font.family: Theme.icons; font.pixelSize: 18; color: Theme.primary }
            Text { text: mi.label; font.family: Theme.font; font.pixelSize: 13; color: Theme.m3onSurface }
        }
        Text { visible: mi.arrow; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: "chevron_right"; font.family: Theme.icons; font.pixelSize: 18; color: Theme.m3onSurfaceVariant }
        MouseArea { id: mim; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mi.clicked() }
    }

    component ToggleItem: Rectangle {
        id: ti
        property string icon; property string label; property bool checked
        signal toggled()
        width: parent?.width ?? 200; height: 34; radius: 10
        color: tim.containsMouse ? Qt.alpha(Theme.primaryContainer, 0.6) : "transparent"
        Row { anchors.verticalCenter: parent.verticalCenter; x: 8; spacing: 8
            Text { text: ti.icon; font.family: Theme.icons; font.pixelSize: 16; color: Theme.m3onSurfaceVariant }
            Text { text: ti.label; font.family: Theme.font; font.pixelSize: 12; color: Theme.m3onSurface }
        }
        Switch { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; on: ti.checked }
        MouseArea { id: tim; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ti.toggled() }
    }
}
