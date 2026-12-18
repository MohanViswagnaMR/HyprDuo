import QtQuick

// Circular progress ring with an icon and a percentage label.
Item {
    id: ring
    property real value: 0      // 0..1
    property string icon: ""
    property string label: ""
    property color accent: Theme.primary

    onValueChanged: canvas.requestPaint()
    onAccentChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const r = Math.min(width, height) / 2 - 6;
            ctx.lineWidth = 7;
            ctx.lineCap = "round";
            ctx.strokeStyle = Theme.track;
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI); ctx.stroke();
            ctx.strokeStyle = ring.accent;
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(0.001, Math.min(1, ring.value)));
            ctx.stroke();
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: -2
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: ring.icon; font.family: Theme.icons; font.pixelSize: 20; color: ring.accent }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(ring.value * 100) + "%"; font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.m3onSurface }
    }
    Behavior on value { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
}
