import QtQuick

// Wraps a desktop widget: draggable unless widgets are locked; remembers its position per screen.
Item {
    id: m
    required property string wid
    required property string screenName
    required property point defaultPos
    readonly property bool enabled_: Settings.data.widgets[wid] !== false
    default property alias content: holder.data

    width: holder.childrenRect.width
    height: holder.childrenRect.height
    visible: enabled_
    z: drag.active ? 10 : 0

    function place() {
        if (drag.active) return;
        const p = (Settings.data.positions[screenName] || {})[wid];
        const pt = p ? Qt.point(p.x, p.y) : defaultPos;
        // keep on screen
        x = Math.max(0, Math.min(pt.x, (parent?.width ?? 9999) - width));
        y = Math.max(0, Math.min(pt.y, (parent?.height ?? 9999) - height));
    }
    Component.onCompleted: place()
    onDefaultPosChanged: place()
    Connections { target: Settings.data; function onPositionsChanged() { m.place(); } }
    Connections { target: m.parent; function onWidthChanged() { m.place(); } function onHeightChanged() { m.place(); } }

    Item { id: holder }

    DragHandler {
        id: drag
        enabled: !Settings.data.locked
        cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onActiveChanged: if (!active) Settings.savePos(m.screenName, m.wid, m.x, m.y)
    }
    scale: drag.active ? 1.02 : 1
    Behavior on scale { NumberAnimation { duration: 150 } }
}
