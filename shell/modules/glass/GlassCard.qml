import QtQuick

// Frosted panel: translucent fill, bright top edge, soft hairline border.
Rectangle {
    id: card
    radius: Theme.radius
    color: Theme.glass
    border.width: 1
    border.color: Theme.stroke

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha("#ffffff", Theme.light ? 0.35 : 0.06) }
            GradientStop { position: 0.45; color: "transparent" }
        }
    }
}
