pragma Singleton

import QtQuick
import Quickshell
import HyprDuo.Config
import HyprDuo.I18n
import qs.components
import qs.services
import qs.modules.nexus

Singleton {
    id: root

    function create(parent: Item, props: var): void {
        nexusComp.createObject(parent ?? dummy, props);
    }

    QtObject {
        id: dummy
    }

    Component {
        id: nexusComp

        FloatingWindow {
            id: win

            property int initialPage: 0 // LOCAL PATCH
            property int initialSubPage: -1 // LOCAL PATCH

            color: Colours.tPalette.m3surface
            surfaceFormat.opaque: false

            onVisibleChanged: {
                if (!visible)
                    destroy();
            }

            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight

            minimumSize.width: contentItem.Tokens.sizes.nexus.minWidth
            minimumSize.height: contentItem.Tokens.sizes.nexus.minHeight

            contentItem.Config.screen: screen.name
            contentItem.Tokens.screen: screen.name

            title: Tr.tr("Nexus — %1").arg(PageRegistry.pages[nexus.nState.currentPageIdx].label)

            Nexus {
                id: nexus

                anchors.fill: parent
                nState.screen: win.screen
                nState.isWindow: true
                Component.onCompleted: { // LOCAL PATCH
                    nState.currentPageIdx = win.initialPage;
                    if (win.initialSubPage >= 0)
                        subPageTimer.start();
                }

                Timer {
                    id: subPageTimer
                    interval: 400
                    onTriggered: nexus.nState.openSubPage(win.initialSubPage)
                }
                onClose: win.destroy()
            }

            Behavior on color {
                CAnim {}
            }
        }
    }
}
