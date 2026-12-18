import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

GlassCard {
    id: u
    width: 340; height: 128
    property string uptime: ""
    readonly property string user: Quickshell.env("USER")
    property string host: ""

    Process { running: true; command: ["cat", "/etc/hostname"]; stdout: StdioCollector { onStreamFinished: u.host = text.trim() } }
    Process { id: up; command: ["uptime", "-p"]; stdout: StdioCollector { onStreamFinished: u.uptime = text.trim().replace("up ", "").replace(/ minutes?/, " min").replace(/ hours?/, " h").replace(/ days?/, " d") } }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: up.running = true }

    RowLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 16

        ClippingRectangle {
            Layout.preferredWidth: 92; Layout.preferredHeight: 92; radius: 46
            color: Theme.primaryContainer
            border.width: 2; border.color: Theme.stroke
            Image {
                id: av
                anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(184, 184)
                source: Settings.data.customImage ? "file://" + Settings.data.customImage : "file://" + Settings.home + "/.face"
            }
            Text { anchors.centerIn: parent; visible: av.status !== Image.Ready; text: u.user.charAt(0).toUpperCase(); font.family: Theme.font; font.pixelSize: 36; font.weight: Font.Bold; color: Theme.m3onPrimaryContainer }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: u.user.charAt(0).toUpperCase() + u.user.slice(1); font.family: Theme.font; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.m3onSurface }
            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: u.host; font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant }
            Row {
                Layout.topMargin: 2; spacing: 10
                Row { spacing: 3
                    Text { text: "schedule"; font.family: Theme.icons; font.pixelSize: 13; color: Theme.primary }
                    Text { text: u.uptime; font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant }
                }
                Row { spacing: 3
                    Text { text: Weather.icon(Weather.cond, false); font.family: Theme.icons; font.pixelSize: 13; color: Theme.primary }
                    Text { text: Weather.temp; font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant }
                }
            }
            RowLayout {
                Layout.topMargin: 6; spacing: 6
                Repeater {
                    model: [
                        ["lock", "Lock", () => Quickshell.execDetached(["hyprduo", "shell", "lock", "lock"])],
                        ["settings", "", () => Glass.openSettings("quick")],
                        ["power_settings_new", "", () => Quickshell.execDetached(["hyprduo", "shell", "drawers", "toggle", "session"])]
                    ]
                    Rectangle {
                        required property var modelData
                        required property int index
                        implicitWidth: modelData[1] ? brow.implicitWidth + 22 : 32
                        implicitHeight: 32; radius: 16
                        color: index === 0 ? (bm.containsMouse ? Theme.primary : Theme.primaryContainer) : (bm.containsMouse ? Theme.primaryContainer : Theme.track)
                        Row {
                            id: brow; anchors.centerIn: parent; spacing: 4
                            Text { text: modelData[0]; font.family: Theme.icons; font.pixelSize: 16; color: index === 0 ? (bm.containsMouse ? Theme.m3onPrimary : Theme.m3onPrimaryContainer) : Theme.m3onSurface }
                            Text { visible: modelData[1] !== ""; text: modelData[1]; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold; color: index === 0 ? (bm.containsMouse ? Theme.m3onPrimary : Theme.m3onPrimaryContainer) : Theme.m3onSurface }
                        }
                        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData[2]() }
                    }
                }
            }
        }
    }
}
