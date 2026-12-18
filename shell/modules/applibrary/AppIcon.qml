// LOCAL PATCH: App Library icon + label.
import QtQuick
import Quickshell.Widgets
import HyprDuo.Config
import qs.components
import qs.services

Item {
    id: root

    required property var lib
    property var entry
    property int size: 60
    property bool highlight: false

    implicitWidth: size + 54
    implicitHeight: size + 50

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.large
        color: root.highlight ? Colours.palette.m3primaryContainer : mouse.containsMouse ? Qt.alpha(Colours.palette.m3onSurface, 0.08) : "transparent"
    }

    IconImage {
        id: img

        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        implicitSize: root.size
        asynchronous: true
        source: root.lib.icon(root.entry)
        scale: mouse.pressed ? 0.9 : mouse.containsMouse ? 1.08 : 1

        Behavior on scale {
            Anim {}
        }
    }

    StyledText {
        anchors.top: img.bottom
        anchors.topMargin: 7
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 8
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.entry?.name ?? ""
        font: Tokens.font.label.medium
        color: root.highlight ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: ev => ev.button === Qt.RightButton ? root.lib.showMenu(root.entry, mapToItem(root.lib, ev.x, ev.y)) : root.lib.launch(root.entry)
    }
}
