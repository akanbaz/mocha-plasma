import QtQuick
import org.kde.kirigami as Kirigami

// Glossy glass card shared by the Mocha desktop widgets: a faint Mocha tint,
// a sheen across the top half, a light rim and a soft shadow.
//
// `rail` joins stacked widgets into one continuous card. "single" is a card of its own;
// "top", "middle" and "bottom" each draw their slice of one tall rounded slab, so only
// the slab's outer corners are rounded and a hairline marks where two widgets meet.
Item {
    id: glassRoot
    property bool hovered: false
    property real radius: Kirigami.Units.cornerRadius * 4
    property string rail: "single"

    readonly property bool joined: rail === "top" || rail === "middle" || rail === "bottom"
    readonly property bool joinTop: rail === "middle" || rail === "bottom"
    readonly property bool joinBottom: rail === "top" || rail === "middle"
    readonly property color fill: pal.glass(hovered ? 0.48 : 0.40)

    // ---- a card of its own ----
    Kirigami.ShadowedRectangle {
        anchors.fill: parent
        visible: !glassRoot.joined
        radius: glassRoot.radius
        color: glassRoot.fill
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        shadow.size: Kirigami.Units.gridUnit * 1.2
        shadow.color: Qt.rgba(0, 0, 0, 0.22)
        shadow.yOffset: 3
        Behavior on color { ColorAnimation { duration: 250 } }
    }

    // ---- one slice of the rail slab ----
    Item {
        anchors.fill: parent
        visible: glassRoot.joined
        clip: true
        Rectangle {
            x: 0
            width: parent.width
            // extend past the joined edges so their corners and rim fall outside the clip
            y: glassRoot.joinTop ? -glassRoot.radius * 2 : 0
            height: parent.height + (glassRoot.joinTop ? glassRoot.radius * 2 : 0) + (glassRoot.joinBottom ? glassRoot.radius * 2 : 0)
            radius: glassRoot.radius
            color: glassRoot.fill
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)
            Behavior on color { ColorAnimation { duration: 250 } }
        }
        Rectangle {   // hairline where this widget meets the one above
            visible: glassRoot.joinTop
            x: Kirigami.Units.largeSpacing * 1.5
            width: parent.width - x * 2
            height: 1
            color: Qt.rgba(1, 1, 1, 0.09)
        }
    }

    // sheen: only at the top of a card or of the whole slab
    Rectangle {
        visible: !glassRoot.joinTop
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
