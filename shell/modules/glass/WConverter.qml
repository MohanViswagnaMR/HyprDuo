import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Drop images here to convert them (saved next to the original).
GlassCard {
    id: cv
    width: 300; height: 170
    property string status: ""
    readonly property var formats: ["webp", "png", "jpg", "avif"]

    Process {
        id: proc
        stdout: StdioCollector { onStreamFinished: cv.status = text.trim() || "Done" }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) cv.status = "Failed: " + text.trim().split("\n")[0] }
    }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 12; spacing: 8
        Text { text: "PNG · JPG · WEBP · AVIF · GIF · BMP"; font.family: Theme.font; font.pixelSize: 9; font.letterSpacing: 1; color: Theme.m3onSurfaceVariant }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: 18
            color: drop.containsDrag ? Qt.alpha(Theme.primaryContainer, 0.7) : "transparent"
            border.width: 2; border.color: drop.containsDrag ? Theme.primary : Theme.outline
            Column {
                anchors.centerIn: parent; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "image"; font.family: Theme.icons; font.pixelSize: 24; color: Theme.primary }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: cv.status || "Drop image(s) here to convert to ." + Settings.data.convertFormat.toUpperCase(); font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant; width: 240; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter }
            }
            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: ev => {
                    const files = ev.urls.map(u => decodeURIComponent(u.toString().replace("file://", "")));
                    const fmt = Settings.data.convertFormat;
                    const script = 'n=0; for f in "$@"; do o="${f%.*}.' + fmt + '"; [ "$o" = "$f" ] && o="${f%.*}-converted.' + fmt + '"; magick "$f" "$o" && n=$((n+1)); done; echo "Converted $n file(s) to .' + fmt.toUpperCase() + '"';
                    cv.status = "Converting…";
                    proc.command = ["sh", "-c", script, "sh"].concat(files);
                    proc.running = true;
                    ev.accept();
                }
            }
        }
        RowLayout {
            Text { text: "Convert to:"; font.family: Theme.font; font.pixelSize: 11; color: Theme.m3onSurfaceVariant }
            Repeater {
                model: cv.formats
                Rectangle {
                    required property string modelData
                    implicitWidth: ft.implicitWidth + 14; implicitHeight: 22; radius: 11
                    color: Settings.data.convertFormat === modelData ? Theme.primary : "transparent"
                    Text { id: ft; anchors.centerIn: parent; text: modelData.toUpperCase(); font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold; color: Settings.data.convertFormat === parent.modelData ? Theme.m3onPrimary : Theme.m3onSurface }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.data.convertFormat = parent.modelData }
                }
            }
        }
    }
}
