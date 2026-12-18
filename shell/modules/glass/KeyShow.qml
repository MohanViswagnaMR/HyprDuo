import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Asus Duo Controls — key display: shows shortcuts in the top-right corner, e.g.  [Ctrl] + [C]  Copy
// Fed by ~/.config/caelestia/duo-controls.lua →  qs -c hyprduo ipc call keyshow push "Ctrl + C" "Copy"
// Newest on top, up to 3, each fades out after 1.8 s. Click-through.
PanelWindow {
    id: ks

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: list.count > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glass-keyshow"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins { top: 56; right: 16 }   // just under the stats pill
    implicitWidth: 360
    implicitHeight: 3 * 58
    color: "transparent"
    mask: Region {}

    ListModel { id: list }
    property int serial: 0

    IpcHandler {
        target: "keyshow"
        function push(combo: string, desc: string): void {
            // same combo again (held / repeated) → just refresh it
            if (list.count > 0 && list.get(0).combo === combo) {
                list.setProperty(0, "serial", ++ks.serial);
                return;
            }
            list.insert(0, { combo: combo, desc: desc, serial: ++ks.serial });
            while (list.count > 3) list.remove(list.count - 1);
        }
    }

    Column {
        anchors.right: parent.right
        spacing: 8

        Repeater {
            model: list

            Rectangle {
                id: chip
                required property int index
                required property string combo
                required property string desc
                required property int serial

                anchors.right: parent.right
                width: row.implicitWidth + 24
                height: 50
                radius: 16
                color: Theme.glassStrong
                border.width: 1
                border.color: Theme.stroke
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 160 } }

                onSerialChanged: { opacity = 1; life.restart(); }
                Timer {
                    id: life
                    interval: 1800; running: true
                    onTriggered: chip.opacity = 0
                }
                // remove once faded
                onOpacityChanged: if (opacity === 0 && !life.running) Qt.callLater(() => { if (chip.index >= 0 && chip.index < list.count) list.remove(chip.index); })

                RowLayout {
                    id: row
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: chip.combo.split(" + ")
                        RowLayout {
                            required property string modelData
                            required property int index
                            spacing: 6
                            Text {
                                visible: index > 0
                                text: "+"
                                font.family: Theme.font; font.pixelSize: 14
                                color: Theme.m3onSurfaceVariant
                            }
                            // key cap
                            Rectangle {
                                implicitWidth: Math.max(30, cap.implicitWidth + 16)
                                implicitHeight: 30
                                radius: 8
                                color: Qt.alpha(Theme.m3onSurface, 0.08)
                                border.width: 1
                                border.color: Qt.alpha(Theme.m3onSurface, 0.18)
                                Text {
                                    id: cap
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold
                                    color: Theme.m3onSurface
                                }
                            }
                        }
                    }

                    Text {
                        visible: chip.desc !== ""
                        Layout.leftMargin: 6
                        text: "— " + chip.desc
                        font.family: Theme.font; font.pixelSize: 14; font.weight: Font.Medium
                        color: Theme.primary
                    }
                }
            }
        }
    }
}
