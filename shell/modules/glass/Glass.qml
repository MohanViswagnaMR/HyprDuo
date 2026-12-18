pragma Singleton
import QtQuick
import Quickshell

Singleton {
    property bool settingsOpen: false
    property string settingsPage: "quick"
    property bool commandOpen: false
    property bool launcherOpen: false
    property bool overviewOpen: false
    property string commandPreset: ""
    // Settings now live natively in caelestia's Nexus (LOCAL PATCH pages: Desktop, Dock, Presets, Colours)
    function openSettings(page) {
        const map = { quick: "Wallpaper & style", colours: "Colours", wallpapers: "Wallpaper & style", widgets: "Desktop", dock: "Dock", presets: "Presets", system: "Network", about: "About" };
        Quickshell.execDetached(["hyprduo", "shell", "nexus", "openPage", map[page] ?? "Wallpaper & style"]);
    }
    function setWallpaper(path) { Quickshell.execDetached(["caelestia", "wallpaper", "-f", path]); }
    function setMode(mode) { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/glass-theme", mode]); }
}
