import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris

GlassCard {
    id: card
    width: 340; height: 100
    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    RowLayout {
        anchors.fill: parent; anchors.margins: 14; spacing: 14
        Rectangle {
            Layout.preferredWidth: 72; Layout.preferredHeight: 72; radius: 18; clip: true; color: Theme.tertiaryContainer
            Text { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "music_note"; font.family: Theme.icons; font.pixelSize: 32; color: Theme.m3onTertiaryContainer }
            Image { id: art; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; source: card.player?.trackArtUrl ?? ""; asynchronous: true }
        }
        Column {
            Layout.fillWidth: true; spacing: 2
            Text { width: parent.width; elide: Text.ElideRight; text: card.player?.trackTitle || "Nothing playing"; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: Theme.m3onSurface }
            Text { width: parent.width; elide: Text.ElideRight; text: card.player?.trackArtist || "Play something"; font.family: Theme.font; font.pixelSize: 12; color: Theme.m3onSurfaceVariant }
            Row {
                spacing: 6; topPadding: 4
                Repeater {
                    model: [["skip_previous", () => card.player?.previous()], [card.player?.isPlaying ? "pause" : "play_arrow", () => card.player?.togglePlaying()], ["skip_next", () => card.player?.next()]]
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: 32; height: 32; radius: 16
                        color: index === 1 ? Theme.primary : (ma.containsMouse ? Theme.track : "transparent")
                        Text { anchors.centerIn: parent; text: modelData[0]; font.family: Theme.icons; font.pixelSize: 20; color: index === 1 ? Theme.m3onPrimary : Theme.m3onSurface }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData[1]() }
                    }
                }
            }
        }
    }
}
