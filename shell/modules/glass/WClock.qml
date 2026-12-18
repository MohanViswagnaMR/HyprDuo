import QtQuick
import QtQuick.Layouts
import Quickshell

// Big stacked clock + date tile
RowLayout {
    spacing: 14
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Column {
        spacing: -36
        Text { text: Qt.formatTime(clock.date, "hh"); font.family: Theme.font; font.pixelSize: 128; font.weight: Font.Black; color: Theme.primary }
        Text { text: Qt.formatTime(clock.date, "mm"); font.family: Theme.font; font.pixelSize: 128; font.weight: Font.Black; color: Qt.alpha(Theme.primary, 0.72) }
    }
    GlassCard {
        Layout.preferredWidth: 112; Layout.preferredHeight: 132
        Column {
            anchors.centerIn: parent
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 76; height: 26; radius: 13; color: Theme.primaryContainer
                Text { anchors.centerIn: parent; text: Qt.formatDate(clock.date, "MMM ddd").toUpperCase(); font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.m3onPrimaryContainer }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(clock.date, "d"); font.family: Theme.font; font.pixelSize: 58; font.weight: Font.Bold; color: Theme.m3onSurface }
        }
    }
}
