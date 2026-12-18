import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Pipewire

// macOS-style key HUD: rounded glass square, big icon, 16-segment level bar.
// Shows itself for volume / mic mute (PipeWire), screen brightness (sysfs) and keyboard light (duo-kbd state).
// Other tools call:  qs -c hyprduo ipc call hud message <material-icon> <text>
//                    qs -c hyprduo ipc call hud level <material-icon> <0..1>
PanelWindow {
    id: hud

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: shown > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "glass-hud"
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    margins.bottom: Math.round((screen?.height ?? 1080) * 0.12)
    implicitWidth: 200
    implicitHeight: 200
    color: "transparent"
    mask: Region {}   // click-through

    property string icon: "volume_up"
    property string text: ""
    property real level: -1          // < 0 → no bar, show text instead
    property int steps: 16            // 16 thin segments (Mac style); keyboard light uses 3 wide bars
    property real shown: 0
    property bool ready: false        // ignore the first values read at startup
    Behavior on shown { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    function pop(i, l, t, n) {
        if (!ready) return;
        icon = i; level = l; text = t ?? ""; steps = n ?? 16;
        shown = 1;
        hideTimer.restart();
    }
    Timer { id: hideTimer; interval: 1500; onTriggered: hud.shown = 0 }
    Timer { interval: 1500; running: true; onTriggered: hud.ready = true }

    // ---------- volume + mic (PipeWire) ----------
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [hud.sink, hud.source] }
    function showVolume() {
        const a = sink?.audio; if (!a) return;
        const v = a.muted ? 0 : a.volume;
        pop(a.muted || v === 0 ? "volume_off" : v < 0.34 ? "volume_mute" : v < 0.67 ? "volume_down" : "volume_up", v);
    }
    Connections { target: hud.sink?.audio ?? null; function onVolumeChanged() { hud.showVolume() } function onMutedChanged() { hud.showVolume() } }
    Connections {
        target: hud.source?.audio ?? null
        function onMutedChanged() { hud.pop(hud.source.audio.muted ? "mic_off" : "mic", -1, hud.source.audio.muted ? "Mic off" : "Mic on") }
    }

    // ---------- screen brightness (sysfs has no change events: poll lightly) ----------
    property real bright: -1
    FileView { id: bNow; path: "/sys/class/backlight/intel_backlight/brightness"; blockLoading: true }
    FileView { id: bMax; path: "/sys/class/backlight/intel_backlight/max_brightness"; blockLoading: true }
    Timer {
        interval: 150; running: true; repeat: true
        onTriggered: {
            bNow.reload();
            const v = parseInt(bNow.text()) / Math.max(1, parseInt(bMax.text()));
            if (isNaN(v)) return;
            if (hud.bright >= 0 && Math.abs(v - hud.bright) > 0.001)
                hud.pop(v < 0.5 ? "brightness_low" : "brightness_high", v);
            hud.bright = v;
        }
    }

    // ---------- keyboard light (written by ~/.local/bin/duo-kbd) ----------
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/duo-kbd-light"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const n = parseInt(text());
            if (!isNaN(n)) hud.pop(n === 0 ? "keyboard_off" : "keyboard", n / 3, ["Off", "Low", "Medium", "High"][n] ?? "", 3);
        }
    }

    IpcHandler {
        target: "hud"
        function message(icon: string, text: string): void { hud.pop(icon, -1, text); }
        function level(icon: string, value: real): void { hud.pop(icon, value); }
    }

    // ---------- look ----------
    Rectangle {
        anchors.fill: parent
        radius: 36
        color: Theme.glassStrong
        border.width: 1
        border.color: Theme.stroke
        opacity: hud.shown
        scale: 0.92 + 0.08 * hud.shown

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 18

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: hud.icon
                font.family: Theme.icons
                font.pixelSize: 88
                font.variableAxes: ({ "FILL": 0, "wght": 300, "opsz": 48 })
                color: Theme.m3onSurface
            }

            // 16 segments, like macOS
            Row {
                Layout.alignment: Qt.AlignHCenter
                visible: hud.level >= 0
                spacing: hud.steps <= 3 ? 8 : 2
                Repeater {
                    model: hud.steps
                    Rectangle {
                        required property int index
                        readonly property bool on: index < Math.round(hud.level * hud.steps)
                        width: hud.steps <= 3 ? 36 : 7
                        height: hud.steps <= 3 ? 10 : 8
                        radius: hud.steps <= 3 ? 5 : 1.5
                        color: on ? (hud.steps <= 3 ? Theme.primary : Theme.m3onSurface) : Theme.track
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }
                }
            }

            // level name under the 3 bars (keyboard light)
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: -8
                visible: hud.level >= 0 && hud.steps <= 3 && hud.text !== ""
                text: hud.text
                font.family: Theme.font
                font.pixelSize: 14
                font.weight: Font.Medium
                color: Theme.m3onSurfaceVariant
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: hud.level < 0 && hud.text !== ""
                text: hud.text
                font.family: Theme.font
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: Theme.m3onSurface
            }
        }
    }
}
