// LOCAL PATCH: Nava/macOS-style lock screen layout (replaces the dashboard-style grid).
// Date + big clock at the top, status pill top-right, now-playing pill, avatar + password at the bottom.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import HyprDuo.Config
import qs.components
import qs.services
import "center"

Item {
    id: root

    required property var lock

    readonly property real s: Math.max(0.75, Math.min(1.4, height / 1350))
    readonly property color fg: Colours.palette.m3onSurface
    readonly property color fgDim: Qt.alpha(Colours.palette.m3onSurface, 0.75)
    readonly property color glass: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.7)
    readonly property var player: Players.active

    SystemClock { id: clock; precision: SystemClock.Seconds }

    // ---------- date + clock ----------
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 110 * root.s
        spacing: 0

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDate(clock.date, "dddd, d MMMM")
            font.family: "Inter"
            font.pixelSize: 26 * root.s
            font.weight: Font.Medium
            color: root.fgDim
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(clock.date, "h:mm AP").replace(/\s?[AP]M$/i, "")
            font.family: "Inter"
            font.pixelSize: 168 * root.s
            font.weight: Font.DemiBold
            font.letterSpacing: -4 * root.s
            color: root.fg
        }
    }

    // ---------- status pill (top-right) ----------
    StyledRect {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 36 * root.s
        implicitWidth: statusRow.implicitWidth + 36
        implicitHeight: 46
        radius: 23
        color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.75)

        RowLayout {
            id: statusRow

            anchors.centerIn: parent
            spacing: 14

            RowLayout {
                spacing: 4
                MaterialIcon { text: Weather.icon || "partly_cloudy_day"; color: root.fg; fontStyle: Tokens.font.icon.small }
                StyledText { text: Weather.temp || ""; font: Tokens.font.label.large; color: root.fg }
            }
            MaterialIcon { text: Nmcli.active ? "wifi" : "wifi_off"; color: root.fg; fontStyle: Tokens.font.icon.small }
            MaterialIcon {
                visible: Bluetooth.defaultAdapter?.enabled ?? false
                text: (Bluetooth.devices?.values ?? []).some(d => d.connected) ? "bluetooth_connected" : "bluetooth"
                color: root.fg
                fontStyle: Tokens.font.icon.small
            }
            RowLayout {
                visible: UPower.displayDevice.isLaptopBattery
                spacing: 4
                MaterialIcon {
                    text: UPower.displayDevice.state === UPowerDeviceState.Charging ? "battery_charging_full" : "battery_full"
                    color: root.fg
                    fontStyle: Tokens.font.icon.small
                }
                StyledText { text: Math.round(UPower.displayDevice.percentage * 100) + "%"; font: Tokens.font.label.large; color: root.fg }
            }
        }
    }

    // ---------- now playing (only while something has a title) ----------
    StyledRect {
        visible: !!root.player?.trackTitle
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 110 * root.s + 26 * root.s * 1.4 + 168 * root.s * 1.25 + 24 * root.s
        implicitWidth: Math.min(460, mediaRow.implicitWidth + 24)
        implicitHeight: 64
        radius: 32
        color: root.glass

        RowLayout {
            id: mediaRow

            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 12
            spacing: 12

            StyledClippingRect {
                implicitWidth: 44
                implicitHeight: 44
                radius: 22
                color: Colours.palette.m3tertiaryContainer
                Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: root.player?.trackArtUrl ?? "" }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 260
                spacing: 0
                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.player?.trackTitle ?? ""; font: Tokens.font.title.small; color: root.fg }
                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: root.player?.trackArtist || (root.player?.identity ?? ""); font: Tokens.font.body.small; color: root.fgDim }
            }
            Repeater {
                model: [["skip_previous", () => root.player?.previous()], [root.player?.isPlaying ? "pause" : "play_arrow", () => root.player?.togglePlaying()], ["skip_next", () => root.player?.next()]]
                Item {
                    id: mBtn
                    required property var modelData
                    required property int index
                    implicitWidth: 36
                    implicitHeight: 36
                    StyledRect { anchors.fill: parent; radius: 18; color: mBtn.index === 1 ? Colours.palette.m3primary : "transparent" }
                    MaterialIcon { anchors.centerIn: parent; text: mBtn.modelData[0]; color: mBtn.index === 1 ? Colours.palette.m3onPrimary : root.fg }
                    StateLayer { anchors.fill: parent; radius: 18; onClicked: mBtn.modelData[1]() }
                }
            }
        }
    }

    // ---------- user + password (bottom) ----------
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 90 * root.s
        spacing: 14

        ProfilePic {
            Layout.alignment: Qt.AlignHCenter
            centerWidth: 170
        }
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: {
                const u = Quickshell.env("USER") ?? "";
                return u.charAt(0).toUpperCase() + u.slice(1);
            }
            font.family: "Inter"
            font.pixelSize: 20
            font.weight: Font.DemiBold
            color: root.fg
        }
        PasswordInput {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 340
            Layout.topMargin: 6
            centerScale: 1
            centerWidth: 340
            lock: root.lock
        }
        StateMessage {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 420
            pam: root.lock.pam
        }
    }

    // ---------- notification count (bottom-right) ----------
    StyledRect {
        readonly property int count: Notifs.list.filter(n => !n.closed).length
        visible: count > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 36 * root.s
        implicitWidth: nRow.implicitWidth + 28
        implicitHeight: 40
        radius: 20
        color: root.glass

        RowLayout {
            id: nRow
            anchors.centerIn: parent
            spacing: 8
            MaterialIcon { text: "notifications"; color: root.fg; fontStyle: Tokens.font.icon.small }
            StyledText { text: parent.parent.count + (parent.parent.count === 1 ? " notification" : " notifications"); font: Tokens.font.label.large; color: root.fg }
        }
    }
}
