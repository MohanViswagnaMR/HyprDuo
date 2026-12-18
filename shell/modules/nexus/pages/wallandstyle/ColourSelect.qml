// LOCAL PATCH: Colours page (was "under construction"): mode, colour style, schemes with previews, glass.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import HyprDuo.Config
import HyprDuo.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Colours")
    isSubPage: true

    property var schemes: ({})
    property var current: ({})

    function run(cmd: string): void {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }




    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Process {
            running: true
            command: ["caelestia", "scheme", "list"]
            stdout: StdioCollector { onStreamFinished: { try { root.schemes = JSON.parse(text); } catch (e) {} } }
        }
        FileView {
            path: Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
            watchChanges: true
            onFileChanged: reload()
            onLoaded: { try { const j = JSON.parse(text()); root.current = { name: j.name, flavour: j.flavour, variant: j.variant, mode: j.mode }; } catch (e) {} }
        }

        // ---- Mode ----
        SectionHeader {
            first: true
            text: Tr.tr("Mode")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: [["light", "light_mode", Tr.tr("Light")], ["dark", "dark_mode", Tr.tr("Dark")]]

                ConnectedRect {
                    id: modeCard

                    required property var modelData
                    required property int index
                    readonly property bool active: root.current.mode === modelData[0]

                    Layout.fillWidth: true
                    implicitHeight: 96
                    first: index === 0
                    last: index === 1
                    color: active ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: Tokens.spacing.extraSmall

                        MaterialIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: modeCard.modelData[1]
                            fontStyle: Tokens.font.icon.large
                            color: modeCard.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: modeCard.modelData[2]
                            font: Tokens.font.title.small
                            color: modeCard.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                        }
                    }

                    StateLayer {
                        onClicked: root.run(Quickshell.env("HOME") + "/.local/bin/glass-theme " + modeCard.modelData[0])
                    }
                }
            }
        }

        // ---- Colour style (dynamic) ----
        SectionHeader {
            text: Tr.tr("Colour style")
        }

        ConnectedRect {
            Layout.fillWidth: true
            implicitHeight: styleFlow.implicitHeight + Tokens.padding.large * 2
            first: true
            last: true

            Flow {
                id: styleFlow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.small

                Repeater {
                    model: [["tonalspot", "Tonal spot"], ["vibrant", "Vibrant"], ["expressive", "Expressive"], ["fidelity", "Fidelity"], ["content", "Content"], ["fruitsalad", "Fruit salad"], ["rainbow", "Rainbow"], ["neutral", "Neutral"], ["monochrome", "Monochrome"]]

                    StyledRect {
                        id: chip

                        required property var modelData
                        readonly property bool active: root.current.name === "dynamic" && root.current.variant === modelData[0]

                        implicitWidth: chipText.implicitWidth + Tokens.padding.large * 2
                        implicitHeight: chipText.implicitHeight + Tokens.padding.small * 2
                        radius: Tokens.rounding.full
                        color: active ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer

                        StyledText {
                            id: chipText

                            anchors.centerIn: parent
                            text: chip.modelData[1]
                            font: Tokens.font.label.large
                            color: chip.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
                        }

                        StateLayer {
                            onClicked: root.run("caelestia scheme set -n dynamic -v " + chip.modelData[0])
                        }
                    }
                }
            }
        }

        // ---- Schemes ----
        SectionHeader {
            text: Tr.tr("Schemes")
        }

        ConnectedRect {
            Layout.fillWidth: true
            implicitHeight: schemeGrid.implicitHeight + Tokens.padding.large * 2
            first: true
            last: true

            GridLayout {
                id: schemeGrid

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.large
                columns: Math.max(2, Math.floor(width / 170))
                rowSpacing: Tokens.spacing.small
                columnSpacing: Tokens.spacing.small
                uniformCellWidths: true

                Repeater {
                    model: Object.keys(root.schemes).sort((a, b) => a === "dynamic" ? -1 : b === "dynamic" ? 1 : a.localeCompare(b)).reduce((acc, n) => acc.concat(Object.keys(root.schemes[n]).map(f => [n, f])), [])

                    StyledRect {
                        id: sw

                        required property var modelData
                        readonly property var col: root.schemes[modelData[0]]?.[modelData[1]] ?? {}
                        readonly property bool active: root.current.name === modelData[0] && root.current.flavour === modelData[1]

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 92
                        radius: Tokens.rounding.medium
                        color: "#" + (col.surfaceContainer ?? col.surface ?? "888888")
                        border.width: active ? 3 : 0
                        border.color: Colours.palette.m3primary

                        Row {
                            x: Tokens.padding.medium
                            y: Tokens.padding.medium
                            spacing: 4

                            Repeater {
                                model: ["primary", "secondary", "tertiary"]

                                Rectangle {
                                    required property string modelData

                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: "#" + (sw.col[modelData] ?? "888888")
                                }
                            }
                        }

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: Tokens.padding.medium

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sw.modelData[0] === "dynamic" ? "Wallpaper" : sw.modelData[0].charAt(0).toUpperCase() + sw.modelData[0].slice(1)
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: "#" + (sw.col.onSurface ?? "000000")
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: sw.modelData[1]
                                font.family: "Inter"
                                font.pixelSize: 11
                                color: "#" + (sw.col.onSurfaceVariant ?? "444444")
                            }
                        }

                        StateLayer {
                            radius: parent.radius
                            onClicked: root.run("caelestia scheme set -n " + sw.modelData[0] + " -f " + sw.modelData[1])
                        }
                    }
                }
            }
        }

        // ---- Glass ----
        SectionHeader {
            text: Tr.tr("Glass")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Transparency")
            subtext: Tr.tr("See-through panels with blur")
            checked: GlobalConfig.appearance.transparency.enabled
            onToggled: GlobalConfig.appearance.transparency.enabled = checked
        }

        SliderRow {
            icon: "opacity"
            label: Tr.tr("Panel opacity")
            valueLabel: Math.round(GlobalConfig.appearance.transparency.base * 100) + "%"
            value: (GlobalConfig.appearance.transparency.base - 0.3) / 0.7
            onMoved: v => GlobalConfig.appearance.transparency.base = Math.round((0.3 + 0.7 * v) * 100) / 100
        }

        SliderRow {
            last: true
            icon: "rounded_corner"
            label: Tr.tr("Corner rounding")
            valueLabel: GlobalConfig.appearance.rounding.scale.toFixed(2) + "×"
            value: (GlobalConfig.appearance.rounding.scale - 0.5) / 1.5
            onMoved: v => GlobalConfig.appearance.rounding.scale = Math.round((0.5 + 1.5 * v) * 100) / 100
        }
    }
}
