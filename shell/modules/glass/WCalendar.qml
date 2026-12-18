import QtQuick
import QtQuick.Layouts
import Quickshell

GlassCard {
    id: cal
    width: 300; height: 290
    SystemClock { id: clock; precision: SystemClock.Hours }
    property int offset: 0
    readonly property date shown: new Date(clock.date.getFullYear(), clock.date.getMonth() + offset, 1)
    readonly property int firstDow: (shown.getDay() + 6) % 7   // Monday first
    readonly property int days: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 14; spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Rectangle {
                implicitWidth: mlabel.implicitWidth + 20; implicitHeight: 28; radius: 14; color: Theme.primaryContainer
                Text { id: mlabel; anchors.centerIn: parent; text: Qt.formatDate(cal.shown, "MMMM yyyy"); font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.m3onPrimaryContainer }
            }
            Item { Layout.fillWidth: true }
            Repeater {
                model: [["chevron_left", -1], ["chevron_right", 1]]
                Rectangle {
                    required property var modelData
                    width: 28; height: 28; radius: 14; color: nm.containsMouse ? Theme.track : "transparent"
                    Text { anchors.centerIn: parent; text: modelData[0]; font.family: Theme.icons; font.pixelSize: 20; color: Theme.m3onSurface }
                    MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: cal.offset += modelData[1] }
                }
            }
        }
        GridLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            columns: 7; rowSpacing: 2; columnSpacing: 2
            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                Text { required property string modelData; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: modelData; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.tertiary }
            }
            Repeater {
                model: 42
                Rectangle {
                    required property int index
                    readonly property int day: index - cal.firstDow + 1
                    readonly property bool valid: day >= 1 && day <= cal.days
                    readonly property bool today: valid && cal.offset === 0 && day === clock.date.getDate()
                    Layout.fillWidth: true; Layout.fillHeight: true
                    radius: height / 2
                    color: today ? Theme.primary : "transparent"
                    Text { anchors.centerIn: parent; visible: parent.valid; text: parent.day; font.family: Theme.font; font.pixelSize: 12; font.weight: parent.today ? Font.Bold : Font.Normal; color: parent.today ? Theme.m3onPrimary : Theme.m3onSurface }
                }
            }
        }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: w => cal.offset += w.angleDelta.y > 0 ? -1 : 1 }
}
