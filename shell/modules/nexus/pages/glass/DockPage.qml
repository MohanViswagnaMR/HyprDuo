// LOCAL PATCH: Dock settings (native dock reads these from the glass settings file).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import HyprDuo.Config
import HyprDuo.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Dock")

    property string query: ""

    function entry(id: string): var {
        return DesktopEntries.applications.values.find(e => e.id === id) ?? null;
    }
    function move(i: int, d: int): void {
        const p = GlassSettings.data.pinned.slice();
        const j = i + d;
        if (j < 0 || j >= p.length) return;
        [p[i], p[j]] = [p[j], p[i]];
        GlassSettings.data.pinned = p;
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: Tr.tr("Behaviour")
        }

        ToggleRow {
            first: true
            last: true
            text: Tr.tr("Auto-hide")
            subtext: Tr.tr("Hide when apps are open; hover the bottom edge to show")
            checked: GlassSettings.data.dockAutohide
            onToggled: GlassSettings.data.dockAutohide = checked
        }

        SectionHeader {
            text: Tr.tr("Pinned apps")
        }

        Repeater {
            model: GlassSettings.data.pinned

            ConnectedRect {
                id: pin

                required property string modelData
                required property int index
                readonly property var app: root.entry(modelData)

                Layout.fillWidth: true
                implicitHeight: pinRow.implicitHeight + Tokens.padding.medium * 2
                first: index === 0
                last: index === GlassSettings.data.pinned.length - 1

                RowLayout {
                    id: pinRow

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.medium

                    IconImage {
                        implicitSize: 32
                        source: Quickshell.iconPath(pin.app?.icon ?? "", "application-x-executable")
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: pin.app?.name ?? pin.modelData; font: Tokens.font.body.small }
                        StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: pin.modelData; font: Tokens.font.label.small; color: Colours.palette.m3outline }
                    }
                    IconButton { icon: "arrow_upward"; type: IconButton.Text; disabled: pin.index === 0; onClicked: root.move(pin.index, -1) }
                    IconButton { icon: "arrow_downward"; type: IconButton.Text; disabled: pin.index === GlassSettings.data.pinned.length - 1; onClicked: root.move(pin.index, 1) }
                    IconButton { icon: "close"; type: IconButton.Text; onClicked: GlassSettings.data.pinned = GlassSettings.data.pinned.filter((_, i) => i !== pin.index) }
                }
            }
        }

        SectionHeader {
            text: Tr.tr("Add apps")
        }

        StyledTextField {
            Layout.fillWidth: true
            leadingIcon: "search"
            placeholderText: Tr.tr("Search apps to pin")
            onTextChanged: root.query = text
        }

        Repeater {
            model: root.query.length > 1 ? DesktopEntries.applications.values.filter(e => !e.noDisplay && e.name.toLowerCase().includes(root.query.toLowerCase()) && !GlassSettings.data.pinned.includes(e.id)).slice(0, 6) : []

            ConnectedRect {
                id: res

                required property var modelData
                required property int index

                Layout.fillWidth: true
                Layout.topMargin: index === 0 ? Tokens.spacing.small : 0
                implicitHeight: resRow.implicitHeight + Tokens.padding.medium * 2
                first: index === 0

                RowLayout {
                    id: resRow

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.medium

                    IconImage { implicitSize: 32; source: Quickshell.iconPath(res.modelData.icon ?? "", "application-x-executable") }
                    StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: res.modelData.name; font: Tokens.font.body.small }
                    IconButton { icon: "add"; type: IconButton.Tonal; onClicked: GlassSettings.data.pinned = GlassSettings.data.pinned.concat([res.modelData.id]) }
                }
            }
        }
    }
}
