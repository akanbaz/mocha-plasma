import QtQuick
import org.kde.kirigami as Kirigami

// Glossy glass card shared by the Mocha desktop widgets: a faint Mocha tint,
// a sheen across the top half, a light rim and a soft shadow.
Item {
    id: glassRoot
    property bool hovered: false
    property real radius: Kirigami.Units.cornerRadius * 4

    Kirigami.ShadowedRectangle {
        id: body
        anchors.fill: parent
        radius: glassRoot.radius
        color: pal.glass(glassRoot.hovered ? 0.48 : 0.40)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        shadow.size: Kirigami.Units.gridUnit * 1.2
        shadow.color: Qt.rgba(0, 0, 0, 0.22)
        shadow.yOffset: 3
        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
    }
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 1
        height: Math.min(parent.height * 0.55, Kirigami.Units.gridUnit * 8)
        radius: glassRoot.radius - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }
}
