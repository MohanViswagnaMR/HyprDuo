import QtQuick
import Quickshell.Services.UPower

Row {
    spacing: 12
    Repeater {
        model: [
            { icon: "speed", label: "CPU", v: () => SysStats.cpu, a: Theme.primary },
            { icon: "memory", label: "RAM", v: () => SysStats.mem, a: Theme.tertiary },
            { icon: UPower.displayDevice.state === UPowerDeviceState.Charging ? "battery_charging_full" : "battery_full", label: "Battery", v: () => UPower.displayDevice.percentage, a: Theme.primary }
        ]
        GlassCard {
            required property var modelData
            width: 105; height: 105
            Ring { anchors.fill: parent; anchors.margins: 10; icon: modelData.icon; value: modelData.v(); accent: modelData.a }
            Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; font.family: Theme.font; font.pixelSize: 9; color: Theme.m3onSurfaceVariant; visible: false }
        }
    }
}
