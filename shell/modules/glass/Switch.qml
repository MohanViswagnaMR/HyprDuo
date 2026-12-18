import QtQuick

Rectangle {
    property bool on
    width: 38; height: 22; radius: 11
    color: on ? Theme.primary : Theme.track
    border.width: on ? 0 : 1; border.color: Theme.outline
    Behavior on color { ColorAnimation { duration: 150 } }
    Rectangle {
        width: parent.on ? 16 : 12; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: parent.on ? parent.width - width - 3 : 5
        color: parent.on ? Theme.m3onPrimary : Theme.m3onSurfaceVariant
        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    }
}
