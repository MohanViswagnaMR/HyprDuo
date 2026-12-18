// LOCAL PATCH: Desktop widgets settings (glass add-on).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import HyprDuo.Config
import HyprDuo.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Desktop")

    readonly property list<var> widgetDefs: [
        ["clock", Tr.tr("Clock"), Tr.tr("Big stacked time and date")],
        ["weather", Tr.tr("Weather"), Tr.tr("Temperature, humidity, wind, sunrise")],
        ["media", Tr.tr("Media"), Tr.tr("Now playing with controls")],
        ["resources", Tr.tr("Resources"), Tr.tr("CPU, RAM and battery")],
        ["calendar", Tr.tr("Calendar"), Tr.tr("Month view")],
        ["worldClock", Tr.tr("World clock"), Tr.tr("Local time and other cities")],
        ["user", Tr.tr("User card"), Tr.tr("Photo, uptime, lock and power")],
        ["image", Tr.tr("Photo"), Tr.tr("A round picture of your choice")],
        ["converter", Tr.tr("Image converter"), Tr.tr("Drop images to convert them")]
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: Tr.tr("Layout")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Lock widget positions")
            subtext: Tr.tr("Stop widgets from being dragged")
            checked: GlassSettings.data.locked
            onToggled: GlassSettings.data.locked = checked
        }

        RowButton {
            last: true
            icon: "restart_alt"
            text: Tr.tr("Reset layout")
            subtext: Tr.tr("Put every widget back in its default spot")
            onClicked: GlassSettings.data.positions = ({})
        }

        SectionHeader {
            text: Tr.tr("Widgets")
        }

        Repeater {
            model: root.widgetDefs

            ToggleRow {
                required property var modelData
                required property int index

                first: index === 0
                last: index === root.widgetDefs.length - 1
                text: modelData[1]
                subtext: modelData[2]
                checked: GlassSettings.data.widgets[modelData[0]] !== false
                onToggled: GlassSettings.setWidget(modelData[0], checked)
            }
        }

        SectionHeader {
            text: Tr.tr("Photo")
        }

        RowButton {
            first: true
            last: true
            icon: "image"
            text: Tr.tr("Choose photo")
            subtext: GlassSettings.data.customImage || Tr.tr("Uses ~/.face until you pick one")
            onClicked: photoDialog.open()
        }

        FileDialog {
            id: photoDialog

            title: Tr.tr("Choose a photo")
            nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.gif)"]
            onAccepted: GlassSettings.data.customImage = decodeURIComponent(selectedFile.toString().replace("file://", ""))
        }
    }
}
