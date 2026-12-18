pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Follows caelestia's current colour scheme, so the widgets and dock recolour with the wallpaper.
Singleton {
    id: root

    property var c: ({})
    property string mode: "light"
    property string schemeName: "dynamic"
    property string variant: "tonalspot"
    property string flavour: "default"
    readonly property bool light: mode === "light"

    function col(name, fallback) { return c && c[name] ? "#" + c[name] : fallback }

    readonly property color surface: col("surface", "#fbf8fe")
    readonly property color m3onSurface: col("onSurface", "#31323b")
    readonly property color m3onSurfaceVariant: col("onSurfaceVariant", "#5e5e68")
    readonly property color primary: col("primary", "#545c8c")
    readonly property color m3onPrimary: col("onPrimary", "#ffffff")
    readonly property color primaryContainer: col("primaryContainer", "#bec6fd")
    readonly property color m3onPrimaryContainer: col("onPrimaryContainer", "#373f6d")
    readonly property color secondaryContainer: col("secondaryContainer", "#dfe1f9")
    readonly property color tertiary: col("tertiary", "#70557c")
    readonly property color tertiaryContainer: col("tertiaryContainer", "#f1cefc")
    readonly property color m3onTertiaryContainer: col("onTertiaryContainer", "#5d4369")
    readonly property color outline: col("outlineVariant", "#b2b1bc")

    // Liquid-glass surfaces
    readonly property color glass: Qt.alpha(surface, light ? 0.45 : 0.40)
    readonly property color glassStrong: Qt.alpha(surface, light ? 0.65 : 0.60)
    readonly property color stroke: Qt.alpha("#ffffff", light ? 0.65 : 0.14)
    readonly property color track: Qt.alpha(m3onSurface, 0.10)

    // Same colour as caelestia's screen frame/drawers (surface at the shell's transparency)
    property real trBase: 0.85
    property bool trEnabled: true
    readonly property color frame: trEnabled ? Qt.alpha(surface, Math.max(0, Math.min(1, trBase - (light ? 0.1 : 0)))) : surface
    FileView {
        path: Quickshell.env("HOME") + "/.config/caelestia/shell.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const t = JSON.parse(text()).appearance?.transparency ?? {};
                root.trBase = t.base ?? 0.85;
                root.trEnabled = t.enabled ?? true;
            } catch (e) {}
        }
    }

    readonly property string font: "Inter"
    readonly property string icons: "Material Symbols Rounded"
    readonly property int radius: 26

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text());
                root.c = j.colours;
                root.mode = j.mode;
                root.schemeName = j.name;
                root.variant = j.variant;
                root.flavour = j.flavour;
            } catch (e) {}
        }
    }
}
