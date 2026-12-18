import QtQuick
import Quickshell.Widgets

// Round photo widget (set the picture in Glass Settings → Widgets).
ClippingRectangle {
    width: 180; height: 180; radius: 90
    color: Theme.primaryContainer
    border.width: 3; border.color: Theme.stroke
    Image {
        id: img
        anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
        sourceSize: Qt.size(360, 360)
        source: Settings.data.customImage ? "file://" + Settings.data.customImage : "file://" + Settings.home + "/.face"
    }
    Text { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: "add_photo_alternate"; font.family: Theme.icons; font.pixelSize: 48; color: Theme.m3onPrimaryContainer }
}
