import QtQuick
import QtQuick.Layouts
import Quickshell

GlassCard {
    width: 340; height: 112
    SystemClock { id: clock; precision: SystemClock.Hours }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 14; spacing: 6
        RowLayout {
            spacing: 14
            Rectangle {
                Layout.preferredWidth: 52; Layout.preferredHeight: 52; radius: 18; color: Theme.primaryContainer
                Text { anchors.centerIn: parent; text: Weather.icon(Weather.cond, clock.hours >= 19 || clock.hours < 6); font.family: Theme.icons; font.pixelSize: 30; color: Theme.m3onPrimaryContainer }
            }
            Column {
                Layout.fillWidth: true
                Row {
                    spacing: 8
                    Text { text: Weather.temp; font.family: Theme.font; font.pixelSize: 26; font.weight: Font.Bold; color: Theme.m3onSurface }
                    Text { anchors.baseline: parent.children[0].baseline; text: Weather.cond; font.family: Theme.font; font.pixelSize: 13; color: Theme.m3onSurfaceVariant }
                }
                Text { text: Weather.place + (Weather.feels ? " · feels " + Weather.feels : ""); font.family: Theme.font; font.pixelSize: 12; color: Theme.m3onSurfaceVariant }
            }
        }
        Row {
            spacing: 14
            Repeater {
                model: [["humidity_percentage", Weather.humidity], ["air", Weather.wind], ["wb_twilight", Weather.sunrise], ["bedtime", Weather.sunset]]
                Row {
                    required property var modelData
                    spacing: 3
                    Text { text: modelData[0]; font.family: Theme.icons; font.pixelSize: 14; color: Theme.primary }
                    Text { text: modelData[1]; font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant }
                }
            }
        }
    }
}
