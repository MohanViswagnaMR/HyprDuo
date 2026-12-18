pragma ComponentBehavior: Bound

import HyprDuo.State
import QtQuick
import QtQuick.Layouts
import HyprDuo.Config
import qs.components
import qs.services // LOCAL PATCH: Colours for the calendar/notification cards
import qs.modules.bar.popouts as BarPopouts
import qs.modules.sidebar as Sidebar // LOCAL PATCH
import qs.modules.utilities.cards

Item {
    id: root

    required property var props
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property matrix4x4 deformMatrix
    readonly property Sidebar.Props notifProps: Sidebar.Props {} // LOCAL PATCH

    readonly property int enabledCards: 2 + (idleInhibit.active ? 1 : 0) + (record.active ? 1 : 0) + (toggles.active ? 1 : 0) // LOCAL PATCH: +calendar +notifications
    readonly property real nonAnimHeight: calendarCard.implicitHeight + notifCard.implicitHeight + ((idleInhibit.item as IdleInhibit)?.nonAnimHeight ?? 0) + ((record.item as Record)?.nonAnimHeight ?? 0) + ((toggles.item as Toggles)?.implicitHeight ?? 0) + layout.spacing * Math.max(0, enabledCards - 1)

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        anchors.fill: parent
        spacing: Tokens.spacing.medium

        // LOCAL PATCH: notification center = calendar + notifications
        MiniCalendar {
            id: calendarCard

            Layout.fillWidth: true
            implicitWidth: 400
        }

        StyledRect {
            id: notifCard

            readonly property int count: Notifs.list.filter(n => !n.closed).length

            Layout.fillWidth: true
            implicitHeight: count > 0 ? 400 : emptyRow.implicitHeight + 28
            radius: Tokens.rounding.large
            color: Colours.layer(Colours.palette.m3surfaceContainer, 2)
            clip: true

            Behavior on implicitHeight {
                Anim {}
            }

            Sidebar.NotifDock {
                visible: notifCard.count > 0
                props: root.notifProps
                screenState: root.screenState
            }

            // compact empty state (instead of the big illustration)
            RowLayout {
                id: emptyRow

                visible: notifCard.count === 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 12
                spacing: 12

                StyledRect {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: 20
                    color: Colours.palette.m3secondaryContainer
                    MaterialIcon { anchors.centerIn: parent; text: PersistentState.doNotDisturb ? "notifications_off" : "notifications"; color: Colours.palette.m3onSecondaryContainer }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText { text: "You're all caught up"; font: Tokens.font.title.small; color: Colours.palette.m3onSurface }
                    StyledText { text: PersistentState.doNotDisturb ? "Do Not Disturb is on" : "No new notifications"; font: Tokens.font.body.small; color: Colours.palette.m3onSurfaceVariant }
                }
                StyledRect {
                    implicitWidth: dndRow.implicitWidth + 24
                    implicitHeight: 34
                    radius: 17
                    color: PersistentState.doNotDisturb ? Colours.palette.m3primary : Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
                    RowLayout {
                        id: dndRow
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialIcon { text: "do_not_disturb_on"; color: PersistentState.doNotDisturb ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant; fontStyle: Tokens.font.icon.small }
                        StyledText { text: "Focus"; font: Tokens.font.label.large; color: PersistentState.doNotDisturb ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface }
                    }
                    StateLayer { anchors.fill: parent; radius: parent.radius; onClicked: PersistentState.doNotDisturb = !PersistentState.doNotDisturb }
                }
            }
        }

        Loader {
            id: idleInhibit

            Layout.fillWidth: true
            active: Config.utilities.cards.keepAwake
            visible: active

            sourceComponent: IdleInhibit {
                objectName: "utilitiesKeepAwake"
            }
        }

        Loader {
            id: record

            Layout.fillWidth: true
            active: Config.utilities.cards.recorder
            visible: active
            z: 1

            sourceComponent: Record {
                objectName: "utilitiesScreenRecorder"

                props: root.props
                screenState: root.screenState
            }
        }

        Loader {
            id: toggles

            Layout.fillWidth: true
            active: Config.utilities.cards.quickToggles
            visible: active

            sourceComponent: Toggles {
                objectName: "utilitiesQuickToggles"

                screenState: root.screenState
                popouts: root.popouts
            }
        }
    }

    RecordingDeleteModal {
        props: root.props
        deformMatrix: root.deformMatrix
    }
}
