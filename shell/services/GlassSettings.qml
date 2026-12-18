// LOCAL PATCH: read/write the glass add-on settings (~/.config/hyprduo/settings.json) from Nexus.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property alias data: adapter
    readonly property string home: Quickshell.env("HOME")

    function setWidget(id: string, on: bool): void {
        const w = Object.assign({}, adapter.widgets);
        w[id] = on;
        adapter.widgets = w;
    }

    FileView {
        path: root.home + "/.config/hyprduo/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: adapter

            property var widgets: ({})
            property bool locked: false
            property var positions: ({})
            property bool dockAutohide: true
            property var pinned: []
            property var worldClocks: []
            property string customImage: ""
            property string convertFormat: "webp"
            property var presets: []
            property string launcherView: "grid"
            property var usage: ({})
        }
    }
}
