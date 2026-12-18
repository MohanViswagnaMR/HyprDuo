// LOCAL PATCH: App Library content — Suggestions (most used + pinned) · category tiles · A–Z list with index · search.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import HyprDuo.Config
import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property real maxHeight

    readonly property int pad: Tokens.padding.extraLarge
    property string query: ""
    property string openGroup: "" // category opened from its tile
    property int sel: 0 // keyboard selection in search results
    readonly property string view: GlassSettings.data.launcherView === "list" ? "list" : "grid"
    readonly property bool searching: query.trim() !== ""

    implicitHeight: Math.min(maxHeight, pad * 2 + header.implicitHeight + Tokens.spacing.large + body.contentHeight)

    Behavior on implicitHeight {
        Anim {}
    }

    function reset(): void {
        search.text = "";
        openGroup = "";
        sel = 0;
        menu.visible = false;
        body.contentY = 0;
        search.forceActiveFocus();
    }
    Component.onCompleted: reset()
    Connections {
        target: root.screenState
        function onAppLibraryChanged(): void {
            if (root.screenState.appLibrary)
                root.reset();
        }
    }

    function close(): void {
        screenState.appLibrary = false;
    }
    function launch(e: var): void {
        if (!e)
            return;
        const u = Object.assign({}, GlassSettings.data.usage || {});
        u[e.id] = (u[e.id] || 0) + 1;
        GlassSettings.data.usage = u;
        Apps.launch(e); // handles terminal apps too
        close();
    }
    function togglePin(e: var): void {
        if (!e)
            return;
        const p = GlassSettings.data.pinned;
        GlassSettings.data.pinned = p.includes(e.id) ? p.filter(x => x !== e.id) : p.concat([e.id]);
    }
    function icon(e: var): string {
        return Quickshell.iconPath(e?.icon ?? "", "application-x-executable");
    }
    function showMenu(e: var, p: point): void {
        menu.entry = e;
        menu.x = Math.max(8, Math.min(p.x, width - menu.width - 8));
        menu.y = Math.max(8, Math.min(p.y, height - menu.height - 8));
        menu.visible = true;
    }

    // ---------- data ----------
    readonly property var groupDefs: [
        ["Internet", "public", ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging", "P2P", "RemoteAccess"]],
        ["Productivity", "description", ["Office", "WordProcessor", "Spreadsheet", "Presentation", "Viewer", "Calendar", "ContactManagement"]],
        ["Developer", "code", ["Development", "IDE", "Debugger", "RevisionControl", "WebDevelopment"]],
        ["Creativity", "palette", ["Graphics", "Photography", "2DGraphics", "3DGraphics", "RasterGraphics", "VectorGraphics"]],
        ["Entertainment", "play_circle", ["AudioVideo", "Audio", "Video", "Player", "Music", "Recorder", "Game"]],
        ["Education", "school", ["Education", "Science"]],
        ["Utilities", "handyman", ["Utility", "Accessories", "TextEditor", "FileManager", "Archiving", "FileTools"]],
        ["System", "memory", ["System", "Monitor", "PackageManager", "TerminalEmulator", "Security", "Settings", "DesktopSettings", "HardwareSettings"]]
    ]
    function groupOf(e: var): string {
        const cats = e.categories || [];
        for (const g of groupDefs)
            if (cats.some(c => g[2].includes(c)))
                return g[0];
        return "Other";
    }
    function groupIcon(n: string): string {
        const g = groupDefs.find(x => x[0] === n);
        return g ? g[1] : "apps";
    }
    function letterOf(name: string): string {
        return /[a-z]/i.test(name[0]) ? name[0].toUpperCase() : "#";
    }

    readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ e: e, group: groupOf(e) })).sort((a, b) => a.e.name.localeCompare(b.e.name))
    readonly property var groups: {
        const u = GlassSettings.data.usage || {};
        return groupDefs.map(g => g[0]).concat(["Other"]).map(n => ({ name: n, items: apps.filter(a => a.group === n).map(a => a.e).sort((x, y) => (u[y.id] || 0) - (u[x.id] || 0)) })).filter(g => g.items.length);
    }
    readonly property var suggestions: {
        const u = GlassSettings.data.usage || {};
        const out = apps.map(a => a.e).filter(e => u[e.id]).sort((a, b) => u[b.id] - u[a.id]).slice(0, 8);
        for (const id of GlassSettings.data.pinned) {
            const e = apps.find(a => a.e.id === id)?.e;
            if (e && !out.includes(e) && out.length < 8)
                out.push(e);
        }
        return out;
    }
    readonly property var results: {
        const q = query.trim().toLowerCase();
        if (!q)
            return [];
        const score = e => {
            const n = e.name.toLowerCase();
            if (n.startsWith(q))
                return 3;
            if (n.split(/\s+/).some(w => w.startsWith(q)))
                return 2;
            if (n.includes(q) || (e.genericName || "").toLowerCase().includes(q) || (e.keywords || []).some(k => k.toLowerCase().includes(q)))
                return 1;
            return 0;
        };
        return apps.map(a => ({ e: a.e, s: score(a.e) })).filter(x => x.s).sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name)).map(x => x.e);
    }
    onResultsChanged: sel = 0
    readonly property var letters: {
        const out = [];
        for (const a of apps) {
            const l = letterOf(a.e.name);
            if (!out.includes(l))
                out.push(l);
        }
        return out;
    }

    // clicks on empty space close the menu
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: menu.visible = false
    }

    // ---------- header: search + view switch ----------
    RowLayout {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.pad
        spacing: Tokens.spacing.medium

        IconButton {
            visible: root.openGroup !== ""
            icon: "arrow_back"
            type: IconButton.Tonal
            onClicked: root.openGroup = ""
        }

        SearchBar {
            id: search

            Layout.fillWidth: true
            font: Tokens.font.body.medium
            placeholderText: root.openGroup ? root.openGroup : "Search apps"

            onTextChanged: {
                root.query = text;
                if (text)
                    root.openGroup = "";
            }

            Keys.onPressed: ev => {
                const cols = Math.max(1, Math.floor(resultsFlow.width / 118));
                const n = root.results.length;
                if (ev.key === Qt.Key_Escape) {
                    if (menu.visible)
                        menu.visible = false;
                    else if (search.text)
                        search.text = "";
                    else if (root.openGroup)
                        root.openGroup = "";
                    else
                        root.close();
                    ev.accepted = true;
                } else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && n) {
                    root.launch(root.results[Math.min(root.sel, n - 1)]);
                    ev.accepted = true;
                } else if (n && (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) && (ev.key === Qt.Key_Tab || search.cursorPosition === search.text.length)) {
                    root.sel = (root.sel + 1) % n;
                    ev.accepted = true;
                } else if (n && (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) && (ev.key === Qt.Key_Backtab || search.cursorPosition === search.text.length)) {
                    root.sel = (root.sel - 1 + n) % n;
                    ev.accepted = true;
                } else if (n && ev.key === Qt.Key_Down) {
                    root.sel = Math.min(n - 1, root.sel + cols);
                    ev.accepted = true;
                } else if (n && ev.key === Qt.Key_Up) {
                    root.sel = Math.max(0, root.sel - cols);
                    ev.accepted = true;
                }
            }
        }

        StyledText {
            visible: root.searching
            text: root.results.length + (root.results.length === 1 ? " app" : " apps")
            font: Tokens.font.label.medium
            color: Colours.palette.m3onSurfaceVariant
        }

        // segmented Library / A–Z switch
        StyledRect {
            implicitWidth: seg.implicitWidth + 8
            implicitHeight: 44
            radius: Tokens.rounding.full
            color: Colours.tPalette.m3surfaceContainer

            Row {
                id: seg

                anchors.centerIn: parent

                Repeater {
                    model: [["grid", "apps", "Library"], ["list", "sort_by_alpha", "A–Z"]]

                    StyledRect {
                        id: segBtn

                        required property var modelData
                        readonly property bool on: root.view === modelData[0]

                        implicitWidth: segRow.implicitWidth + 26
                        implicitHeight: 36
                        radius: Tokens.rounding.full
                        color: on ? Colours.palette.m3primary : segMouse.containsMouse ? Qt.alpha(Colours.palette.m3onSurface, 0.08) : "transparent"

                        Row {
                            id: segRow

                            anchors.centerIn: parent
                            spacing: 6

                            MaterialIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: segBtn.modelData[1]
                                color: segBtn.on ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                fontStyle: Tokens.font.icon.small
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: segBtn.modelData[2]
                                font: Tokens.font.label.builders.medium.weight(Font.DemiBold).build()
                                color: segBtn.on ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                            }
                        }

                        MouseArea {
                            id: segMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                GlassSettings.data.launcherView = segBtn.modelData[0];
                                root.openGroup = "";
                                body.contentY = 0;
                                search.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------- body ----------
    StyledFlickable {
        id: body

        anchors.left: parent.left
        anchors.right: azIndex.visible ? azIndex.left : parent.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.pad
        anchors.rightMargin: azIndex.visible ? Tokens.spacing.small : root.pad
        anchors.topMargin: Tokens.spacing.large
        anchors.bottomMargin: root.pad

        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        StyledScrollBar.vertical: StyledScrollBar {
            flickable: body
        }

        Column {
            id: content

            width: body.width
            spacing: Tokens.spacing.large

            // ===== search results =====
            Flow {
                id: resultsFlow

                visible: root.searching
                width: parent.width
                spacing: 4

                Repeater {
                    model: root.searching ? root.results : []

                    AppIcon {
                        required property var modelData
                        required property int index

                        lib: root
                        entry: modelData
                        size: 64
                        highlight: index === root.sel
                    }
                }
            }
            StyledText {
                visible: root.searching && root.results.length === 0
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: 60
                bottomPadding: 60
                text: "No apps match \"" + root.query.trim() + "\""
                font: Tokens.font.body.medium
                color: Colours.palette.m3onSurfaceVariant
            }

            // ===== an opened category =====
            Column {
                visible: !root.searching && root.openGroup !== ""
                width: parent.width
                spacing: Tokens.spacing.medium

                Row {
                    spacing: Tokens.spacing.medium

                    StyledRect {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: Tokens.rounding.medium
                        color: Colours.palette.m3primaryContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: root.groupIcon(root.openGroup)
                            color: Colours.palette.m3onPrimaryContainer
                            fontStyle: Tokens.font.icon.medium
                        }
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.openGroup
                        font: Tokens.font.headline.medium
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: root.openGroup ? (root.groups.find(g => g.name === root.openGroup)?.items ?? []) : []

                        AppIcon {
                            required property var modelData

                            lib: root
                            entry: modelData
                            size: 64
                        }
                    }
                }
            }

            // ===== Library (grid) =====
            Column {
                id: gridCol

                visible: !root.searching && !root.openGroup && root.view === "grid"
                width: parent.width
                spacing: Tokens.spacing.medium

                SectionLabel {
                    visible: root.suggestions.length > 0
                    text: "SUGGESTIONS"
                }
                StyledRect {
                    id: sugBox

                    visible: root.suggestions.length > 0
                    width: parent.width
                    implicitHeight: 132
                    radius: Tokens.rounding.extraLarge
                    color: Qt.alpha(Colours.palette.m3primaryContainer, Colours.light ? 0.5 : 0.35)

                    Row {
                        anchors.centerIn: parent
                        spacing: Math.max(4, Math.min(28, (parent.width - root.suggestions.length * 112) / (root.suggestions.length + 1)))

                        Repeater {
                            model: root.suggestions

                            AppIcon {
                                required property var modelData

                                lib: root
                                entry: modelData
                                size: 58
                            }
                        }
                    }
                }

                SectionLabel {
                    id: libLabel

                    text: "LIBRARY"
                }
                Grid {
                    id: tiles

                    // biggest tile size that fits every category on screen without scrolling
                    readonly property real avail: root.maxHeight - root.pad * 2 - header.implicitHeight - Tokens.spacing.large - (sugBox.visible ? sugBox.implicitHeight + 24 + gridCol.spacing * 2 : 0) - libLabel.implicitHeight - gridCol.spacing - 4
                    readonly property int n: root.groups.length
                    readonly property real tile: {
                        for (let s = 200; s >= 112; s -= 4) {
                            const c = Math.max(2, Math.floor((width + 18) / (s + 18)));
                            const r = Math.ceil(n / c);
                            if (r * (s + 36) + (r - 1) * 18 <= avail)
                                return s;
                        }
                        return 112;
                    }

                    width: parent.width
                    columns: Math.max(2, Math.floor((width + 18) / (tile + 18)))
                    columnSpacing: Math.max(18, Math.min(40, (width - columns * tile) / Math.max(1, columns - 1)))
                    rowSpacing: 18

                    Repeater {
                        model: root.groups

                        CategoryTile {
                            required property var modelData

                            lib: root
                            group: modelData
                            size: tiles.tile
                        }
                    }
                }
            }

            // ===== A–Z list =====
            Column {
                id: azList

                visible: !root.searching && !root.openGroup && root.view === "list"
                width: parent.width
                spacing: 2

                Repeater {
                    model: root.view === "list" ? root.letters : []

                    Column {
                        id: letterSec

                        required property string modelData

                        objectName: "letter-" + modelData
                        width: azList.width
                        spacing: 2

                        StyledText {
                            leftPadding: Tokens.padding.medium
                            topPadding: Tokens.padding.medium
                            bottomPadding: Tokens.padding.extraSmall
                            text: letterSec.modelData
                            font: Tokens.font.title.builders.small.weight(Font.Black).build()
                            color: Colours.palette.m3primary
                        }

                        Repeater {
                            model: root.apps.filter(a => root.letterOf(a.e.name) === letterSec.modelData)

                            StyledRect {
                                id: appRow

                                required property var modelData

                                width: azList.width
                                implicitHeight: 54
                                radius: Tokens.rounding.large
                                color: rowMouse.containsMouse ? Colours.palette.m3primaryContainer : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Tokens.padding.medium
                                    anchors.rightMargin: Tokens.padding.large
                                    spacing: Tokens.spacing.medium

                                    IconImage {
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        asynchronous: true
                                        source: root.icon(appRow.modelData.e)
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        StyledText {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: appRow.modelData.e.name
                                            font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                                        }
                                        StyledText {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            visible: text !== ""
                                            text: appRow.modelData.e.genericName || appRow.modelData.e.comment || ""
                                            font: Tokens.font.label.small
                                            color: Colours.palette.m3onSurfaceVariant
                                        }
                                    }
                                    StyledRect {
                                        implicitWidth: chip.implicitWidth + 18
                                        implicitHeight: 24
                                        radius: Tokens.rounding.full
                                        color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

                                        Row {
                                            id: chip

                                            anchors.centerIn: parent
                                            spacing: 4

                                            MaterialIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: root.groupIcon(appRow.modelData.group)
                                                color: Colours.palette.m3primary
                                                fontStyle: Tokens.font.icon.small
                                            }
                                            StyledText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: appRow.modelData.group
                                                font: Tokens.font.label.small
                                            }
                                        }
                                    }
                                    MaterialIcon {
                                        visible: GlassSettings.data.pinned.includes(appRow.modelData.e.id)
                                        text: "push_pin"
                                        color: Colours.palette.m3primary
                                        fontStyle: Tokens.font.icon.small
                                    }
                                }

                                MouseArea {
                                    id: rowMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: ev => ev.button === Qt.RightButton ? root.showMenu(appRow.modelData.e, mapToItem(root, ev.x, ev.y)) : root.launch(appRow.modelData.e)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // A–Z index strip
    Column {
        id: azIndex

        visible: !root.searching && !root.openGroup && root.view === "list"
        anchors.right: parent.right
        anchors.rightMargin: Tokens.padding.medium
        anchors.verticalCenter: body.verticalCenter
        spacing: 1

        Repeater {
            model: root.letters

            StyledText {
                id: letter

                required property string modelData

                width: 22
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font: Tokens.font.label.builders.small.weight(Font.Bold).build()
                color: im.containsMouse ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant

                MouseArea {
                    id: im

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        for (let i = 0; i < azList.children.length; i++) {
                            const c = azList.children[i];
                            if (c.objectName === "letter-" + letter.modelData) {
                                body.contentY = Math.min(c.y, Math.max(0, body.contentHeight - body.height));
                                break;
                            }
                        }
                    }
                }
            }
        }
    }

    // right-click menu
    StyledRect {
        id: menu

        property var entry: null
        readonly property bool pinned: GlassSettings.data.pinned.includes(entry?.id)

        visible: false
        z: 10
        implicitWidth: 210
        implicitHeight: menuCol.implicitHeight + 12
        radius: Tokens.rounding.large
        color: Colours.palette.m3surfaceContainerHigh
        border.width: 1
        border.color: Colours.palette.m3outlineVariant

        Column {
            id: menuCol

            anchors.fill: parent
            anchors.margins: 6

            Repeater {
                model: [["open_in_new", "Open", () => root.launch(menu.entry)], [menu.pinned ? "keep_off" : "push_pin", menu.pinned ? "Unpin from dock" : "Pin to dock", () => root.togglePin(menu.entry)]]

                StyledRect {
                    id: mi

                    required property var modelData

                    width: menuCol.width
                    implicitHeight: 38
                    radius: Tokens.rounding.medium
                    color: xm.containsMouse ? Colours.palette.m3primaryContainer : "transparent"

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        spacing: 10

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: mi.modelData[0]
                            color: Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.small
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: mi.modelData[1]
                            font: Tokens.font.body.small
                        }
                    }

                    MouseArea {
                        id: xm

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            mi.modelData[2]();
                            menu.visible = false;
                        }
                    }
                }
            }
        }
    }

    component SectionLabel: StyledText {
        font: Tokens.font.label.builders.medium.weight(Font.Bold).build()
        color: Colours.palette.m3onSurfaceVariant
    }
}
