// LOCAL PATCH: clean calendar card for the notification center (bottom-right panel).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import HyprDuo.Config
import qs.components
import qs.services

StyledRect {
    id: root

    property int offset: 0
    readonly property date now: clock.date
    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + offset, 1)
    readonly property int firstDow: shown.getDay()          // Sunday first
    readonly property int days: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
    readonly property int prevDays: new Date(shown.getFullYear(), shown.getMonth(), 0).getDate()
    readonly property int weeks: Math.ceil((firstDow + days) / 7)

    implicitHeight: col.implicitHeight + 28
    radius: Tokens.rounding.large
    color: Colours.layer(Colours.palette.m3surfaceContainer, 2)

    SystemClock { id: clock; precision: SystemClock.Hours }

    ColumnLayout {
        id: col

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            spacing: 4

            StyledText {
                Layout.fillWidth: true
                text: Qt.formatDate(root.shown, "MMMM yyyy")
                font: Tokens.font.title.medium
                color: Colours.palette.m3onSurface
            }
            StyledRect {
                visible: root.offset !== 0
                implicitWidth: todayLbl.implicitWidth + 20
                implicitHeight: 30
                radius: 15
                color: Colours.palette.m3secondaryContainer
                StyledText { id: todayLbl; anchors.centerIn: parent; text: "Today"; font: Tokens.font.label.large; color: Colours.palette.m3onSecondaryContainer }
                StateLayer { anchors.fill: parent; radius: parent.radius; onClicked: root.offset = 0 }
            }
            Repeater {
                model: [["chevron_left", -1], ["chevron_right", 1]]
                Item {
                    id: nav
                    required property var modelData
                    implicitWidth: 32
                    implicitHeight: 32
                    MaterialIcon { anchors.centerIn: parent; text: nav.modelData[0]; color: Colours.palette.m3onSurfaceVariant }
                    StateLayer { anchors.fill: parent; radius: 16; onClicked: root.offset += nav.modelData[1] }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: 4
            columnSpacing: 0
            uniformCellWidths: true

            Repeater {
                model: ["S", "M", "T", "W", "T", "F", "S"]
                StyledText {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 24
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modelData
                    font: Tokens.font.label.large
                    color: index === 0 || index === 6 ? Colours.palette.m3tertiary : Colours.palette.m3onSurfaceVariant
                }
            }

            Repeater {
                model: root.weeks * 7
                Item {
                    id: cell
                    required property int index
                    readonly property int dayNum: index - root.firstDow + 1
                    readonly property bool inMonth: dayNum >= 1 && dayNum <= root.days
                    readonly property int label: inMonth ? dayNum : dayNum < 1 ? root.prevDays + dayNum : dayNum - root.days
                    readonly property bool isToday: inMonth && root.offset === 0 && dayNum === root.now.getDate()
                    readonly property bool weekend: index % 7 === 0 || index % 7 === 6

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38

                    StyledRect {
                        anchors.centerIn: parent
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: cell.isToday ? Colours.palette.m3primary : "transparent"
                    }
                    StyledText {
                        anchors.centerIn: parent
                        text: cell.label
                        font: Tokens.font.body.medium
                        color: cell.isToday ? Colours.palette.m3onPrimary
                             : !cell.inMonth ? Colours.palette.m3outline
                             : cell.weekend ? Colours.palette.m3tertiary
                             : Colours.palette.m3onSurface
                        opacity: cell.inMonth ? 1 : 0.55
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: w => root.offset += w.angleDelta.y > 0 ? -1 : 1
    }
}
