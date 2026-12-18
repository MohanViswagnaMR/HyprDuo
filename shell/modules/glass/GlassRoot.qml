import QtQuick
import Quickshell
import Quickshell.Io

// HyprDuo's "glass" modules (formerly the separate `qs -c glass` add-on):
// desktop widgets, workspace overview, key HUD, Asus Duo key display and the Duo Controls app.
Scope {
    Variants { model: Quickshell.screens; Desktop {} }
    Overview {}
    Hud {}          // macOS-style key HUD (volume, brightness, mic, keyboard light, touchpad, project)
    KeyShow {}      // Asus Duo Controls: top-right key display
    DuoControls {}  // Asus Duo Controls app (Super+Shift+D)

    IpcHandler {
        target: "glass"
        function settings(): void { Glass.openSettings(Glass.settingsPage); }
        function toggleSettings(): void { Glass.openSettings("quick"); }
        function page(name: string): void { Glass.openSettings(name); }
        function command(): void { Quickshell.execDetached(["hyprduo", "shell", "commandbar", "toggle"]); }
        function overview(): void { Glass.overviewOpen = !Glass.overviewOpen; }
        function closeOverview(): void { Glass.overviewOpen = false; }
        function launcher(): void { Quickshell.execDetached(["hyprduo", "shell", "drawers", "toggle", "appLibrary"]); }
        function closeLauncher(): void { Quickshell.execDetached(["sh", "-c", "[ \"$(hyprduo shell drawers isOpen appLibrary)\" = 1 ] && hyprduo shell drawers toggle appLibrary"]); }
        function openLauncher(): void { Quickshell.execDetached(["sh", "-c", "[ \"$(hyprduo shell drawers isOpen appLibrary)\" = 1 ] || hyprduo shell drawers toggle appLibrary"]); }
        function closeCommand(): void { Quickshell.execDetached(["hyprduo", "shell", "commandbar", "close"]); }
        function search(text: string): void { Quickshell.execDetached(["hyprduo", "shell", "commandbar", "search", text]); }
    }
}
