// LOCAL PATCH: App Library category tile — 3 big icons + a mini cluster that opens the category.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import HyprDuo.Config
import qs.components
import qs.services

Item {
    id: root

    required property var lib
    required property var group
    property real size: 200
    readonly property real k: size / 200
    readonly property int count: group.items.length
    // exactly 4 apps: show the 4th as a normal icon instead of a one-icon cluster
    readonly property int bigCount: count === 4 ? 4 : Math.min(3, count)

    implicitWidth: size
    implicitHeight: size + 36

    StyledRect {
        id: box

        implicitWidth: root.size
        implicitHeight: root.size
        radius: 36 * root.k
        color: Colours.layer(Colours.palette.m3surfaceContainer, 2)

        Grid {
            anchors.centerIn: parent
            columns: 2
            spacing: 16 * root.k

            Repeater {
                model: root.bigCount

                Item {
                    id: slot

                    required property int index
                    readonly property var e: root.group.items[index] ?? null

                    implicitWidth: 76 * root.k
                    implicitHeight: 76 * root.k

                    IconImage {
                        anchors.fill: parent
                        asynchronous: true
                        source: root.lib.icon(slot.e)
                        scale: bm.pressed ? 0.9 : bm.containsMouse ? 1.08 : 1

                        Behavior on scale {
                            Anim {}
                        }
                    }

                    MouseArea {
                        id: bm

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: ev => ev.button === Qt.RightButton ? root.lib.showMenu(slot.e, mapToItem(root.lib, ev.x, ev.y)) : root.lib.launch(slot.e)
                    }
                }
            }

            // keep the 2x2 grid shape for categories with fewer than 4 apps
            Repeater {
                model: Math.max(0, 3 - root.count)

                Item {
                    implicitWidth: 76 * root.k
                    implicitHeight: 76 * root.k
                }
            }

            StyledRect {
                visible: root.count > 4
                implicitWidth: 76 * root.k
                implicitHeight: 76 * root.k
                radius: 20 * root.k
                color: cm.containsMouse ? Colours.palette.m3primaryContainer : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

                Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: 6 * root.k

                    Repeater {
                        model: root.group.items.slice(3, 7)

                        IconImage {
                            required property var modelData

                            implicitSize: 28 * root.k
                            asynchronous: true
                            source: root.lib.icon(modelData)
                        }
                    }
                }

                StyledRect {
                    visible: root.count > 7
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: -4
                    implicitWidth: moreT.implicitWidth + 10
                    implicitHeight: 18
                    radius: 9
                    color: Colours.palette.m3primary

                    StyledText {
                        id: moreT

                        anchors.centerIn: parent
                        text: "+" + (root.count - 7)
                        font: Tokens.font.label.builders.small.weight(Font.Bold).build()
                        color: Colours.palette.m3onPrimary
                    }
                }

                MouseArea {
                    id: cm

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.lib.openGroup = root.group.name
                }
            }
        }
    }

    // label (wrapped in an Item: a MouseArea with anchors can't live inside a Row)
    Item {
        anchors.top: box.bottom
        anchors.topMargin: 10
        anchors.horizontalCenter: box.horizontalCenter
        implicitWidth: label.implicitWidth
        implicitHeight: label.implicitHeight

        Row {
            id: label

            spacing: 6

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: root.lib.groupIcon(root.group.name)
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.small
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.group.name
                font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.count
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.lib.openGroup = root.group.name
        }
    }
}
