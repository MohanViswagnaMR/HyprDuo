// LOCAL PATCH: theme presets (wallpaper + colour scheme).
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

    title: Tr.tr("Presets")

    property var current: ({})
    property string wallpaper: ""

    function q(s: string): string { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }




    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        FileView {
            path: Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
            watchChanges: true
            onFileChanged: reload()
            onLoaded: { try { const j = JSON.parse(text()); root.current = { scheme: j.name, flavour: j.flavour, variant: j.variant, mode: j.mode }; } catch (e) {} }
        }
        FileView {
            path: Quickshell.env("HOME") + "/.local/state/caelestia/wallpaper/path.txt"
            watchChanges: true
            onFileChanged: reload()
            onLoaded: root.wallpaper = text().trim()
        }

        SectionHeader {
            first: true
            text: Tr.tr("Save current look")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledTextField {
                id: nameField

                Layout.fillWidth: true
                leadingIcon: "bookmark_add"
                placeholderText: Tr.tr("Preset name")
            }
            IconTextButton {
                icon: "add"
                text: Tr.tr("Save")
                type: IconTextButton.Filled
                isRound: true
                onClicked: {
                    const n = nameField.text.trim() || (Tr.tr("Preset") + " " + (GlassSettings.data.presets.length + 1));
                    GlassSettings.data.presets = GlassSettings.data.presets.concat([Object.assign({ name: n, wallpaper: root.wallpaper }, root.current)]);
                    nameField.text = "";
                }
            }
        }

        SectionHeader {
            text: Tr.tr("Presets")
        }

        StyledText {
            visible: GlassSettings.data.presets.length === 0
            text: Tr.tr("No presets yet")
            color: Colours.palette.m3outline
            font: Tokens.font.body.small
        }

        GridLayout {
            Layout.fillWidth: true
            columns: Math.max(1, Math.floor(width / 260))
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small
            uniformCellWidths: true

            Repeater {
                model: GlassSettings.data.presets

                ConnectedRect {
                    id: card

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: cardCol.implicitHeight + Tokens.padding.medium * 2
                    first: true
                    last: true

                    ColumnLayout {
                        id: cardCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Tokens.padding.medium
                        spacing: Tokens.spacing.small

                        StyledClippingRect {
                            Layout.fillWidth: true
                            implicitHeight: width * 9 / 16
                            radius: Tokens.rounding.medium
                            color: Colours.palette.m3surfaceContainerHighest

                            Image {
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize: Qt.size(480, 270)
                                source: card.modelData.wallpaper ? "file://" + card.modelData.wallpaper : ""
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: card.modelData.name; font: Tokens.font.title.small }
                                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: card.modelData.scheme + " · " + card.modelData.mode + " · " + card.modelData.variant; font: Tokens.font.label.small; color: Colours.palette.m3outline }
                            }
                            IconButton { icon: "delete"; type: IconButton.Text; onClicked: GlassSettings.data.presets = GlassSettings.data.presets.filter((_, i) => i !== card.index) }
                            IconButton {
                                icon: "check"
                                type: IconButton.Filled
                                onClicked: Quickshell.execDetached(["sh", "-c", (card.modelData.wallpaper ? "caelestia wallpaper -f " + root.q(card.modelData.wallpaper) + "; " : "") + "caelestia scheme set -n " + card.modelData.scheme + " -f " + (card.modelData.flavour || "default") + " -m " + card.modelData.mode + " -v " + card.modelData.variant])
                            }
                        }
                    }
                }
            }
        }
    }
}
