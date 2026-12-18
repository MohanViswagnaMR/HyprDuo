import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

GlassCard {
    id: wc
    width: 300; height: 212
    SystemClock { id: clock; precision: SystemClock.Minutes }
    property var times: []

    Process {
        id: proc
        command: ["sh", "-c", Settings.data.worldClocks.map(c => "TZ='" + c[1] + "' date '+%I:%M %p|%a|%z'").join("; ")]
        stdout: StdioCollector { onStreamFinished: wc.times = text.trim().split("\n").map(l => l.split("|")) }
    }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: proc.running = true }
    Connections { target: clock; function onDateChanged() { proc.running = true; } }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 14; spacing: 8
        Row {
            spacing: 6
            Text { text: "location_on"; font.family: Theme.icons; font.pixelSize: 16; color: Theme.primary }
            Text { text: Weather.place || "Local time"; font.family: Theme.font; font.pixelSize: 12; color: Theme.m3onSurfaceVariant }
        }
        Text { text: Qt.formatTime(clock.date, "h:mm AP"); font.family: Theme.font; font.pixelSize: 34; font.weight: Font.Bold; color: Theme.m3onSurface }
        GridLayout {
            Layout.fillWidth: true; columns: 2; rowSpacing: 6; columnSpacing: 10
            Repeater {
                model: Settings.data.worldClocks
                Column {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Text { text: modelData[0] + "  " + (wc.times[index]?.[2] ?? "").replace(/(\d\d)(\d\d)$/, "$1:$2"); font.family: Theme.font; font.pixelSize: 10; color: Theme.m3onSurfaceVariant }
                    Text { text: wc.times[index]?.[0] ?? "--"; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.m3onSurface }
                }
            }
        }
    }
}
