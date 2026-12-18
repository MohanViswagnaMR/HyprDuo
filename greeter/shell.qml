//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
// HyprDuo login screen — a quickshell greeter for greetd.
// Assets (wallpaper, avatar, colours, user) are copied into $HYPRDUO_GREETER_ASSETS
// (default /var/lib/hyprduo-greeter) by `install.sh --sync`, because the greeter user
// cannot read the home folder. Run outside greetd it is a preview: nothing is authenticated.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Greetd
import Quickshell.Services.UPower

ShellRoot {
    id: root

    readonly property string assets: Quickshell.env("HYPRDUO_GREETER_ASSETS") || "/var/lib/hyprduo-greeter"
    readonly property bool preview: !Greetd.available

    // ---- data -------------------------------------------------------------------------
    property var colours: ({})
    property string userName: ""
    property string realName: ""
    property var sessions: []          // [{ name, exec }]
    property int sessionIndex: 0

    // ---- auth state -------------------------------------------------------------------
    property bool busy: false
    property string errorText: ""
    property string pendingPassword: ""
    signal failed()

    function c(name, fallback) {
        const v = colours[name];
        return v ? "#" + v : fallback;
    }
    readonly property color cSurface: c("surface", "#141218")
    readonly property color cOnSurface: c("onSurface", "#e6e0e9")
    readonly property color cOnSurfaceVariant: c("onSurfaceVariant", "#cac4d0")
    readonly property color cPrimary: c("primary", "#d0bcff")
    readonly property color cOnPrimary: c("onPrimary", "#381e72")
    readonly property color cContainer: c("surfaceContainerHigh", "#2b2930")
    readonly property color cOutline: c("outlineVariant", "#49454f")
    readonly property color cError: c("error", "#f2b8b5")

    readonly property string fontSans: sansLoader.status === FontLoader.Ready ? sansLoader.name : "sans-serif"
    readonly property string fontIcons: "Material Symbols Rounded"

    function login(password) {
        if (busy || !password)
            return;
        errorText = "";
        if (preview) {
            errorText = "Preview only: not connected to greetd";
            failed();
            return;
        }
        busy = true;
        pendingPassword = password;
        Greetd.createSession(userName);
    }

    function launchSession() {
        const s = sessions[sessionIndex] ?? { exec: "start-hyprland" };
        // The desktop file's Exec may hold several words; run it through a login shell for the user's PATH.
        Greetd.launch(["sh", "-lc", `exec ${s.exec}`], [], true);
    }

    FontLoader {
        id: sansLoader
        source: "file://" + root.assets + "/GoogleSansFlex.ttf"
    }

    FileView {
        path: root.assets + "/colours.json"
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.colours = d.colours ?? d;
            } catch (e) {}
        }
    }

    FileView {
        path: root.assets + "/user.json"
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.userName = d.user ?? "";
                root.realName = d.name || d.user || "";
                const pref = d.session ?? "Hyprland";
                const i = root.sessions.findIndex(s => s.name === pref);
                if (i >= 0)
                    root.sessionIndex = i;
            } catch (e) {}
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "for f in /usr/share/wayland-sessions/*.desktop; do n=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-); e=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2-); [ -n \"$n\" ] && printf '%s\\t%s\\n' \"$n\" \"$e\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.trim().split("\n").filter(l => l.includes("\t")).map(l => {
                    const [name, exec] = l.split("\t");
                    return { name, exec };
                });
                // Plain Hyprland first: it is the everyday session.
                list.sort((a, b) => (a.name === "Hyprland" ? -1 : b.name === "Hyprland" ? 1 : a.name.localeCompare(b.name)));
                root.sessions = list;
            }
        }
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                Greetd.respond(root.pendingPassword);
                root.pendingPassword = "";
            } else if (error) {
                root.errorText = message;
            }
        }
        function onReadyToLaunch() {
            root.launchSession();
        }
        function onAuthFailure(message) {
            root.busy = false;
            root.pendingPassword = "";
            root.errorText = message && message.length < 60 ? message : "Wrong password";
            root.failed();
        }
        function onError(error) {
            root.busy = false;
            root.pendingPassword = "";
            root.errorText = error;
            root.failed();
            Greetd.cancelSession();
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ---- one window per screen; the login card sits on the first (top) screen ---------
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            readonly property bool primary: modelData === Quickshell.screens[0]

            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hyprduo-greeter"
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "black"

            // Wallpaper, blurred and dimmed more once you start typing
            Image {
                id: wall
                anchors.fill: parent
                source: "file://" + root.assets + "/wallpaper"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
                sourceSize.width: win.width
            }
            MultiEffect {
                anchors.fill: parent
                source: wall
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 64
                blur: win.primary && card.engaged ? 0.9 : 0.35
                brightness: win.primary && card.engaged ? -0.18 : -0.08
                Behavior on blur { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                Behavior on brightness { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.35) }
                    GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0.05) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.55) }
                }
            }

            // Date + clock
            Column {
                id: clockCol
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: win.primary ? parent.height * 0.09 : parent.height * 0.3
                spacing: -8
                opacity: win.primary && card.engaged ? 0.75 : 1
                scale: win.primary && card.engaged ? 0.86 : 1
                Behavior on opacity { NumberAnimation { duration: 400 } }
                Behavior on scale { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.date, "dddd, d MMMM") + "  ·  " + Qt.formatTime(clock.date, "AP")
                    color: root.cOnSurface
                    font.family: root.fontSans
                    font.pixelSize: 24
                    font.weight: Font.Medium
                    opacity: 0.9
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, "h:mm AP").split(" ")[0]
                    color: root.cOnSurface
                    font.family: root.fontSans
                    font.pixelSize: 132
                    font.weight: Font.DemiBold
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0, 0, 0, 0.45)
                        shadowBlur: 0.8
                        shadowVerticalOffset: 3
                    }
                }
            }

            // ---- login card -------------------------------------------------------------
            Item {
                id: card

                readonly property bool engaged: pw.text.length > 0 || pw.activeFocus && root.busy

                visible: win.primary
                width: 400
                height: cardCol.implicitHeight + 56
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: clockCol.bottom
                anchors.topMargin: 36

                Rectangle {
                    anchors.fill: parent
                    radius: 32
                    color: Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.55)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                }

                Column {
                    id: cardCol
                    anchors.centerIn: parent
                    width: parent.width - 56
                    spacing: 14

                    ClippingRectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 104; height: 104; radius: 52
                        color: root.cContainer
                        border.color: Qt.rgba(root.cPrimary.r, root.cPrimary.g, root.cPrimary.b, 0.6)
                        border.width: 2

                        Image {
                            id: face
                            anchors.fill: parent
                            source: "file://" + root.assets + "/face"
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 208
                            asynchronous: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: face.status !== Image.Ready
                            text: "person"
                            font.family: root.fontIcons
                            font.pixelSize: 56
                            color: root.cOnSurfaceVariant
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.realName || "Welcome"
                        color: root.cOnSurface
                        font.family: root.fontSans
                        font.pixelSize: 26
                        font.weight: Font.DemiBold
                    }

                    // Password field + go button
                    Item {
                        id: field
                        width: parent.width
                        height: 54

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: Qt.rgba(root.cContainer.r, root.cContainer.g, root.cContainer.b, 0.85)
                            border.width: pw.activeFocus ? 2 : 1
                            border.color: root.errorText ? root.cError : pw.activeFocus ? root.cPrimary : root.cOutline
                            Behavior on border.color { ColorAnimation { duration: 200 } }
                        }

                        Text {
                            id: lockIcon
                            anchors.left: parent.left
                            anchors.leftMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.capsLock ? "keyboard_capslock" : "lock"
                            font.family: root.fontIcons
                            font.pixelSize: 22
                            color: root.capsLock ? root.cPrimary : root.cOnSurfaceVariant
                        }

                        TextInput {
                            id: pw
                            anchors.left: lockIcon.right
                            anchors.leftMargin: 12
                            anchors.right: goBtn.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            echoMode: TextInput.Password
                            passwordCharacter: "●"
                            color: root.cOnSurface
                            font.family: root.fontSans
                            font.pixelSize: 18
                            font.letterSpacing: 2
                            selectionColor: root.cPrimary
                            focus: win.primary
                            enabled: !root.busy
                            clip: true
                            onAccepted: root.login(text)
                            onTextChanged: if (text.length) root.errorText = ""
                            Keys.onEscapePressed: { text = ""; root.errorText = ""; }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !pw.text
                                text: root.busy ? "Signing in…" : "Password"
                                color: root.cOnSurfaceVariant
                                font.family: root.fontSans
                                font.pixelSize: 17
                                font.letterSpacing: 0
                                opacity: 0.8
                            }
                        }

                        Rectangle {
                            id: goBtn
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 42; height: 42; radius: 21
                            color: pw.text ? root.cPrimary : "transparent"
                            Behavior on color { ColorAnimation { duration: 200 } }

                            Text {
                                anchors.centerIn: parent
                                text: root.busy ? "progress_activity" : "arrow_forward"
                                font.family: root.fontIcons
                                font.pixelSize: 24
                                color: pw.text ? root.cOnPrimary : root.cOnSurfaceVariant
                                RotationAnimation on rotation {
                                    running: root.busy
                                    loops: Animation.Infinite
                                    from: 0; to: 360; duration: 900
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.login(pw.text)
                            }
                        }

                        // Shake on failure
                        SequentialAnimation {
                            id: shake
                            NumberAnimation { target: field; property: "x"; to: -14; duration: 50 }
                            NumberAnimation { target: field; property: "x"; to: 12; duration: 70 }
                            NumberAnimation { target: field; property: "x"; to: -8; duration: 70 }
                            NumberAnimation { target: field; property: "x"; to: 4; duration: 60 }
                            NumberAnimation { target: field; property: "x"; to: 0; duration: 50 }
                        }
                        Connections {
                            target: root
                            function onFailed() {
                                pw.text = "";
                                pw.forceActiveFocus();
                                shake.restart();
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: root.errorText ? implicitHeight : 0
                        text: root.errorText
                        color: root.cError
                        font.family: root.fontSans
                        font.pixelSize: 14
                        Behavior on height { NumberAnimation { duration: 150 } }
                    }

                    // Session picker (click to cycle)
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: sessRow.implicitWidth + 28
                        height: 34
                        radius: 17
                        color: sessMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04)
                        visible: root.sessions.length > 0

                        Row {
                            id: sessRow
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "desktop_windows"
                                font.family: root.fontIcons
                                font.pixelSize: 18
                                color: root.cOnSurfaceVariant
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.sessions[root.sessionIndex]?.name ?? ""
                                font.family: root.fontSans
                                font.pixelSize: 14
                                color: root.cOnSurfaceVariant
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.sessions.length > 1
                                text: "unfold_more"
                                font.family: root.fontIcons
                                font.pixelSize: 18
                                color: root.cOnSurfaceVariant
                            }
                        }
                        MouseArea {
                            id: sessMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, root.sessions.length);
                                pw.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // ---- bottom bar: status (left) + power (right) ----------------------------
            Row {
                visible: win.primary
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 28
                spacing: 16

                Row {
                    spacing: 6
                    visible: UPower.displayDevice.isLaptopBattery
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property real p: UPower.displayDevice.percentage
                        text: UPower.onBattery ? (p > 0.9 ? "battery_full" : p > 0.6 ? "battery_5_bar" : p > 0.35 ? "battery_3_bar" : p > 0.15 ? "battery_2_bar" : "battery_alert") : "battery_charging_full"
                        font.family: root.fontIcons
                        font.pixelSize: 20
                        color: root.cOnSurface
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(UPower.displayDevice.percentage * 100) + "%"
                        font.family: root.fontSans
                        font.pixelSize: 15
                        color: root.cOnSurface
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.preview
                    text: "Preview"
                    font.family: root.fontSans
                    font.pixelSize: 14
                    color: root.cPrimary
                }
            }

            Row {
                visible: win.primary
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 22
                spacing: 10

                Repeater {
                    model: [
                        { icon: "bedtime", label: "Sleep", cmd: ["systemctl", "suspend"] },
                        { icon: "restart_alt", label: "Restart", cmd: ["systemctl", "reboot"] },
                        { icon: "power_settings_new", label: "Shut down", cmd: ["systemctl", "poweroff"] }
                    ]

                    delegate: Rectangle {
                        id: pbtn
                        required property var modelData
                        width: 48; height: 48; radius: 24
                        color: pm.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.06)
                        border.color: Qt.rgba(1, 1, 1, 0.08)
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: pbtn.modelData.icon
                            font.family: root.fontIcons
                            font.pixelSize: 22
                            color: root.cOnSurface
                        }
                        // Tooltip-style label above the button
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 8
                            text: pbtn.modelData.label
                            opacity: pm.containsMouse ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                            font.family: root.fontSans
                            font.pixelSize: 13
                            color: root.cOnSurface
                        }
                        MouseArea {
                            id: pm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!root.preview) Quickshell.execDetached(pbtn.modelData.cmd)
                        }
                    }
                }
            }

            // Preview mode: Esc closes
            Shortcut {
                enabled: root.preview && win.primary
                sequence: "Ctrl+Q"
                onActivated: Qt.quit()
            }
        }
    }

    // Caps Lock indicator, read from the LED (the greeter has no compositor IPC)
    property bool capsLock: false
    Process {
        id: capsProc
        command: ["sh", "-c", "cat /sys/class/leds/*::capslock/brightness 2>/dev/null | sort -r | head -1"]
        stdout: StdioCollector { onStreamFinished: root.capsLock = text.trim() === "1" }
    }
    Timer {
        interval: 500
        running: true
        repeat: true
        onTriggered: capsProc.running = true
    }
}
