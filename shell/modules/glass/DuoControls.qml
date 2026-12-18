import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C
import Quickshell
import Quickshell.Io

// Asus Duo Controls — settings app for the Zenbook Duo.
// Open: Super+Shift+D · app library ("Asus Duo Controls") · qs -c hyprduo ipc call duo toggle
// Saves to ~/.config/duo-controls/config.json and reloads Hyprland (~/.config/caelestia/duo-controls.lua applies it).
FloatingWindow {
    id: app
    title: "Asus Duo Controls"
    visible: false
    implicitWidth: 940
    implicitHeight: 600
    color: Qt.alpha(Theme.surface, Theme.light ? 0.95 : 0.93)

    readonly property string home: Quickshell.env("HOME")
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR")
    property string page: "keys"
    property var cfg: ({ keys: [], keyDisplay: { enabled: true, mode: "shortcuts+special" }, screen: { auto: true, force: "auto", layout: "below", scale: 1.6 } })
    property bool dirty: false
    property string toast: ""

    IpcHandler {
        target: "duo"
        function toggle(): void { app.visible = !app.visible; }
        function open(): void { app.visible = true; }
        function openPage(name: string): void { app.page = name; app.visible = true; }
    }

    // ---------- config file ----------
    FileView {
        id: cfgFile
        path: app.home + "/.config/duo-controls/config.json"
        watchChanges: true
        onFileChanged: if (!app.dirty) reload()
        onLoaded: { try { app.cfg = JSON.parse(text()); } catch (e) {} }
    }
    function edit(fn) { const c = JSON.parse(JSON.stringify(cfg)); fn(c); cfg = c; dirty = true; }
    // text fields: change in place so the list isn't rebuilt (keeps typing focus)
    function editKey(i, field, v) { cfg.keys[i][field] = v; dirty = true; }
    function save() {
        cfgFile.setText(JSON.stringify(cfg, null, 4) + "\n");
        dirty = false;
        Quickshell.execDetached(["hyprctl", "reload"]);
        flash("Saved and applied");
    }
    function flash(t) { toast = t; toastTimer.restart(); }
    Timer { id: toastTimer; interval: 2200; onTriggered: app.toast = "" }

    // ---------- live state ----------
    property bool lifted: false
    property int kbdLight: 3
    property bool touchpadOff: false
    property bool fnLock: false
    property bool micService: false
    property real bottomBright: 1
    Timer {
        interval: 1000; running: app.visible; repeat: true; triggeredOnStart: true
        onTriggered: stateProc.running = true
    }
    Process {
        id: stateProc
        command: ["sh", "-c",
            "[ -e \"$XDG_RUNTIME_DIR/duo-screen-lifted\" ] && echo lifted=1 || echo lifted=0;" +
            "echo light=$(cat ~/.local/state/duo-kbd-light 2>/dev/null || echo 3);" +
            "echo fn=$(cat ~/.local/state/duo-kbd-fnlock 2>/dev/null || echo 0);" +
            "[ -e \"$XDG_RUNTIME_DIR/touchpad-off\" ] && echo tp=1 || echo tp=0;" +
            "systemctl --user is-active -q duo-kbd-watch && echo mic=1 || echo mic=0;" +
            "echo bb=$(brightnessctl -m -d card1-eDP-2-backlight 2>/dev/null | cut -d, -f4 | tr -d %)"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {};
                for (const l of text.trim().split("\n")) { const [k, x] = l.split("="); v[k] = x; }
                app.lifted = v.lifted === "1";
                app.kbdLight = parseInt(v.light) || 0;
                app.touchpadOff = v.tp === "1";
                app.fnLock = v.fn === "1";
                app.micService = v.mic === "1";
                if (!bbSlider.pressed && v.bb) app.bottomBright = parseInt(v.bb) / 100;
            }
        }
    }
    function run(cmd) { Quickshell.execDetached(["sh", "-c", cmd]); stateProc.running = true; }

    // ---------- layout ----------
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // sidebar
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 220
            color: Qt.alpha(Theme.m3onSurface, 0.04)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 6

                RowLayout {
                    spacing: 10
                    Layout.bottomMargin: 16
                    Icon { text: "keyboard"; size: 30; color: Theme.primary }
                    ColumnLayout {
                        spacing: 0
                        Label { text: "Asus Duo"; size: 18; bold: true }
                        Label { text: "Controls"; size: 13; color: Theme.m3onSurfaceVariant }
                    }
                }
                NavItem { id_: "keys"; icon: "keyboard_command_key"; label: "Custom keys" }
                NavItem { id_: "display"; icon: "subtitles"; label: "Key display" }
                NavItem { id_: "screen"; icon: "splitscreen_bottom"; label: "Second screen" }
                NavItem { id_: "keyboard"; icon: "light_mode"; label: "Keyboard" }
                Item { Layout.fillHeight: true }
                Label {
                    text: app.lifted ? "⌨  Keyboard lifted" : "⌨  Keyboard docked"
                    size: 12; color: Theme.m3onSurfaceVariant
                }
            }
        }

        // content
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 26
            spacing: 18

            Label {
                text: ({ keys: "Custom keys", display: "Key display", screen: "Second screen", keyboard: "Keyboard" })[app.page]
                size: 24; bold: true
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: ["keys", "display", "screen", "keyboard"].indexOf(app.page)

                // ===== Custom keys =====
                ColumnLayout {
                    spacing: 10
                    Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: "Shortcut, a name (shown in the key display) and the command it runs. Example shortcut: SUPER + F12"
                        size: 13; color: Theme.m3onSurfaceVariant
                    }
                    RowLayout {
                        spacing: 8
                        Label { Layout.preferredWidth: 150; text: "Shortcut"; size: 12; bold: true; color: Theme.m3onSurfaceVariant }
                        Label { Layout.preferredWidth: 150; text: "Name"; size: 12; bold: true; color: Theme.m3onSurfaceVariant }
                        Label { Layout.fillWidth: true; text: "Command"; size: 12; bold: true; color: Theme.m3onSurfaceVariant }
                    }
                    C.ScrollView {
                        id: keysScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: availableWidth
                        ColumnLayout {
                            width: keysScroll.availableWidth
                            spacing: 8
                            Repeater {
                                model: app.cfg.keys ?? []
                                RowLayout {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Field { Layout.preferredWidth: 150; text: modelData.combo ?? ""; onEdited: v => app.editKey(index, "combo", v) }
                                    Field { Layout.preferredWidth: 150; text: modelData.label ?? ""; onEdited: v => app.editKey(index, "label", v) }
                                    Field { Layout.fillWidth: true; text: modelData.command ?? ""; mono: true; onEdited: v => app.editKey(index, "command", v) }
                                    IconButton { icon: "delete"; onClicked: app.edit(c => c.keys.splice(index, 1)) }
                                }
                            }
                        }
                    }
                    RowLayout {
                        spacing: 10
                        Button_ { text: "Add key"; icon: "add"; onClicked: app.edit(c => { c.keys = c.keys ?? []; c.keys.push({ combo: "SUPER + ", label: "", command: "" }); }) }
                        Item { Layout.fillWidth: true }
                    }
                }

                // ===== Key display =====
                ColumnLayout {
                    spacing: 14
                    SettingRow {
                        title: "Show keys on screen"
                        sub: "Top-right corner, e.g.  Ctrl + C — Copy"
                        Switch { on: app.cfg.keyDisplay?.enabled !== false
                            MouseArea { anchors.fill: parent; onClicked: app.edit(c => { c.keyDisplay = c.keyDisplay ?? {}; c.keyDisplay.enabled = !(c.keyDisplay.enabled !== false); }) } }
                    }
                    SettingRow {
                        title: "What to show"
                        sub: "Letters you type never show, so passwords stay private"
                        Segmented {
                            options: [["shortcuts", "Shortcuts"], ["shortcuts+special", "Shortcuts + special keys"]]
                            value: app.cfg.keyDisplay?.mode ?? "shortcuts+special"
                            onPicked: v => app.edit(c => { c.keyDisplay = c.keyDisplay ?? {}; c.keyDisplay.mode = v; })
                        }
                    }
                    Button_ { text: "Preview"; icon: "visibility"; onClicked: Quickshell.execDetached(["qs", "-c", "hyprduo", "ipc", "call", "keyshow", "push", "Ctrl + C", "Copy"]) }
                    Item { Layout.fillHeight: true }
                }

                // ===== Second screen =====
                ColumnLayout {
                    spacing: 14
                    SettingRow {
                        title: "Turn on when keyboard is lifted"
                        sub: "Bottom screen switches on/off by itself"
                        Switch { on: app.cfg.screen?.auto !== false
                            MouseArea { anchors.fill: parent; onClicked: app.edit(c => { c.screen = c.screen ?? {}; c.screen.auto = !(c.screen.auto !== false); }) } }
                    }
                    SettingRow {
                        title: "Bottom screen"
                        sub: "Force it, or let the keyboard decide"
                        Segmented {
                            options: [["auto", "Auto"], ["on", "Always on"], ["off", "Always off"]]
                            value: app.cfg.screen?.force ?? "auto"
                            onPicked: v => app.edit(c => { c.screen = c.screen ?? {}; c.screen.force = v; })
                        }
                    }
                    SettingRow {
                        title: "Layout"
                        sub: "Where the bottom screen sits"
                        Segmented {
                            options: [["below", "Below"], ["right", "Right"], ["mirror", "Mirror"]]
                            value: app.cfg.screen?.layout === "custom" ? "below" : (app.cfg.screen?.layout ?? "below")
                            onPicked: v => app.edit(c => { c.screen = c.screen ?? {}; c.screen.layout = v; })
                        }
                    }
                    SettingRow {
                        title: "Scale"
                        sub: "Size of everything on the bottom screen"
                        Segmented {
                            options: [[1.25, "125%"], [1.5, "150%"], [1.6, "160%"], [2, "200%"]]
                            value: app.cfg.screen?.scale ?? 1.6
                            onPicked: v => app.edit(c => { c.screen = c.screen ?? {}; c.screen.scale = v; })
                        }
                    }
                    SettingRow {
                        title: "Brightness"
                        sub: "Bottom screen only · applies instantly"
                        C.Slider {
                            id: bbSlider
                            Layout.preferredWidth: 240
                            from: 0.05; to: 1; value: app.bottomBright
                            onMoved: app.run("brightnessctl -q -d card1-eDP-2-backlight s " + Math.round(value * 100) + "%")
                        }
                    }
                    Item { Layout.fillHeight: true }
                }

                // ===== Keyboard =====
                ColumnLayout {
                    spacing: 14
                    SettingRow {
                        title: "Keyboard light"
                        sub: "Same as the light key · applies instantly"
                        Segmented {
                            options: [[0, "Off"], [1, "Low"], [2, "Medium"], [3, "High"]]
                            value: app.kbdLight
                            onPicked: v => app.run(app.home + "/.local/bin/duo-kbd light " + v)
                        }
                    }
                    SettingRow {
                        title: "Fn lock"
                        sub: app.fnLock ? "On — top row gives F1–F12 (hold Fn for media keys) · also Fn + Esc" : "Off — top row gives mute, volume, brightness… · also Fn + Esc"
                        Switch { on: app.fnLock
                            MouseArea { anchors.fill: parent; onClicked: app.run(app.home + "/.local/bin/duo-kbd fnlock " + (app.fnLock ? "off" : "on")) } }
                    }
                    SettingRow {
                        title: "Touchpad"
                        sub: "Also Super + F10 · applies instantly"
                        Switch { on: !app.touchpadOff
                            MouseArea { anchors.fill: parent; onClicked: app.run((app.touchpadOff ? "rm -f" : "touch") + " \"$XDG_RUNTIME_DIR/touchpad-off\" && hyprctl reload >/dev/null") } }
                    }
                    SettingRow {
                        title: "Mic-mute light"
                        sub: app.micService ? "Running — the F9 light follows your mic" : "Stopped — the F9 light won't follow your mic"
                        Switch { on: app.micService
                            MouseArea { anchors.fill: parent; onClicked: app.run("systemctl --user " + (app.micService ? "disable --now" : "enable --now") + " duo-kbd-watch") } }
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            // footer
            RowLayout {
                visible: app.page === "keys" || app.page === "display" || app.page === "screen"
                spacing: 10
                Label { text: app.toast !== "" ? app.toast : (app.dirty ? "Unsaved changes" : ""); size: 13; color: app.toast !== "" ? Theme.primary : Theme.m3onSurfaceVariant }
                Item { Layout.fillWidth: true }
                Button_ { text: "Revert"; icon: "undo"; enabled: app.dirty; onClicked: { app.dirty = false; cfgFile.reload(); } }
                Button_ { text: "Save & apply"; icon: "check"; primary: true; enabled: app.dirty; onClicked: app.save() }
            }
        }
    }

    // ---------- small components ----------
    component Label: Text {
        property int size: 14
        property bool bold: false
        font.family: Theme.font; font.pixelSize: size; font.weight: bold ? Font.DemiBold : Font.Normal
        color: Theme.m3onSurface
    }
    component Icon: Text {
        property int size: 20
        font.family: Theme.icons; font.pixelSize: size
        color: Theme.m3onSurface
    }
    component NavItem: Rectangle {
        id: nav
        required property string id_
        required property string icon
        required property string label
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 12
        color: app.page === id_ ? Qt.alpha(Theme.primary, 0.16) : (navMa.containsMouse ? Qt.alpha(Theme.m3onSurface, 0.06) : "transparent")
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; spacing: 10
            Icon { text: nav.icon; size: 20; color: app.page === nav.id_ ? Theme.primary : Theme.m3onSurfaceVariant }
            Label { text: nav.label; bold: app.page === nav.id_ }
        }
        MouseArea { id: navMa; anchors.fill: parent; hoverEnabled: true; onClicked: app.page = nav.id_ }
    }
    component SettingRow: Rectangle {
        id: sr
        required property string title
        property string sub: ""
        default property alias control: slot.data
        Layout.fillWidth: true
        implicitHeight: 66
        radius: 16
        color: Qt.alpha(Theme.m3onSurface, 0.05)
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
            ColumnLayout {
                spacing: 2
                Label { text: sr.title; bold: true }
                Label { text: sr.sub; size: 12; color: Theme.m3onSurfaceVariant; visible: sr.sub !== "" }
            }
            Item { Layout.fillWidth: true }
            RowLayout { id: slot }
        }
    }
    component Segmented: Row {
        id: seg
        property var options: []
        property var value
        signal picked(var v)
        spacing: 4
        Repeater {
            model: seg.options
            Rectangle {
                required property var modelData
                readonly property bool sel: String(seg.value) === String(modelData[0])
                width: segTxt.implicitWidth + 24; height: 32; radius: 10
                color: sel ? Theme.primary : Qt.alpha(Theme.m3onSurface, 0.07)
                Label { id: segTxt; anchors.centerIn: parent; text: modelData[1]; size: 13; color: parent.sel ? Theme.m3onPrimary : Theme.m3onSurface }
                MouseArea { anchors.fill: parent; onClicked: seg.picked(modelData[0]) }
            }
        }
    }
    component Field: C.TextField {
        property bool mono: false
        signal edited(string v)
        onTextEdited: edited(text)
        font.family: mono ? "monospace" : Theme.font
        font.pixelSize: 13
        color: Theme.m3onSurface
        placeholderTextColor: Theme.m3onSurfaceVariant
        selectByMouse: true
        leftPadding: 10
        background: Rectangle { radius: 10; color: Qt.alpha(Theme.m3onSurface, 0.06); border.width: parent.activeFocus ? 1 : 0; border.color: Theme.primary }
        implicitHeight: 36
    }
    component Button_: Rectangle {
        id: btn
        property string text
        property string icon
        property bool primary: false
        property bool enabled: true
        signal clicked
        implicitWidth: btnRow.implicitWidth + 28; implicitHeight: 36; radius: 12
        opacity: enabled ? 1 : 0.4
        color: primary ? Theme.primary : Qt.alpha(Theme.m3onSurface, btnMa.containsMouse ? 0.12 : 0.07)
        RowLayout {
            id: btnRow; anchors.centerIn: parent; spacing: 6
            Icon { text: btn.icon; size: 18; color: btn.primary ? Theme.m3onPrimary : Theme.m3onSurface; visible: btn.icon !== "" }
            Label { text: btn.text; size: 13; bold: true; color: btn.primary ? Theme.m3onPrimary : Theme.m3onSurface }
        }
        MouseArea { id: btnMa; anchors.fill: parent; hoverEnabled: true; onClicked: if (btn.enabled) btn.clicked() }
    }
    component IconButton: Rectangle {
        id: ib
        property string icon
        signal clicked
        implicitWidth: 36; implicitHeight: 36; radius: 10
        color: ibMa.containsMouse ? Qt.alpha(Theme.m3onSurface, 0.10) : "transparent"
        Icon { anchors.centerIn: parent; text: ib.icon; size: 20; color: Theme.m3onSurfaceVariant }
        MouseArea { id: ibMa; anchors.fill: parent; hoverEnabled: true; onClicked: ib.clicked() }
    }
}
