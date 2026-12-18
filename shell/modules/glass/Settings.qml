pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Persistent settings for the glass add-on: ~/.config/hyprduo/settings.json
Singleton {
    id: root
    property alias data: adapter
    readonly property string home: Quickshell.env("HOME")

    function setWidget(id, on) { const w = Object.assign({}, adapter.widgets); w[id] = on; adapter.widgets = w; }
    function savePos(screen, id, x, y) {
        const p = Object.assign({}, adapter.positions);
        p[screen] = Object.assign({}, p[screen] || {});
        p[screen][id] = { x: Math.round(x), y: Math.round(y) };
        adapter.positions = p;
    }
    function resetLayout() { adapter.positions = ({}); }

    FileView {
        path: root.home + "/.config/hyprduo/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: adapter
            property var widgets: ({ clock: true, weather: true, media: true, resources: true, calendar: true, worldClock: true, user: true, image: false, converter: true })
            property bool locked: false
            property var positions: ({})
            property bool dockAutohide: true
            property var pinned: ["google-chrome", "org.gnome.Nautilus", "foot", "codium", "github-desktop", "org.gnome.Papers"]
            property var worldClocks: [["Dubai", "Asia/Dubai"], ["London", "Europe/London"], ["New York", "America/New_York"], ["Tokyo", "Asia/Tokyo"]]
            property string customImage: ""
            property string convertFormat: "webp"
            property var presets: []
            property string launcherView: "grid"
            property var usage: ({})
        }
    }
}
