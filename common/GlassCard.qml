import QtQuick
import org.kde.kirigami as Kirigami

// Surfboard-style Mocha liquid glass card shared by the Mocha desktop widgets:
// translucent Mocha tint, dark crust outer rim, luminous accent-tinted inner hairline,
// soft top-edge specular glow, and shadow.
//
// `rail` joins stacked widgets into one continuous card. "single" is a card of its own;
// "top", "middle" and "bottom" each draw their slice of one tall rounded slab, so only
// the slab's outer corners are rounded and a hairline marks where two widgets meet.
Item {
    id: glassRoot
    property bool hovered: false
    property real radius: pal.cardRadius
    property string rail: "single"

    readonly property bool joined: rail === "top" || rail === "middle" || rail === "bottom"
    readonly property bool joinTop: rail === "middle" || rail === "bottom"
    readonly property bool joinBottom: rail === "top" || rail === "middle"
    readonly property color fill: pal.alpha(pal.base, hovered ? 0.62 : 0.54)
    readonly property color outerRim: pal.alpha(pal.crust, 0.78)
    readonly property color innerRim: pal.alpha(pal.accentColor, Math.min(0.42, pal.borderAlpha * 2.2))

    // ---- a card of its own ----
    Kirigami.ShadowedRectangle {
        anchors.fill: parent
        visible: !glassRoot.joined
        radius: glassRoot.radius
        color: glassRoot.fill
        border.width: 1
        border.color: glassRoot.outerRim
        shadow.size: Kirigami.Units.gridUnit * 1.2
        shadow.color: Qt.rgba(0, 0, 0, 0.28)
        shadow.yOffset: 3
        Behavior on color { ColorAnimation { duration: 240 } }

        // Surfboard-style luminous inner rim
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, glassRoot.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: glassRoot.innerRim
        }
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
            border.color: glassRoot.outerRim
            Behavior on color { ColorAnimation { duration: 240 } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(0, glassRoot.radius - 1)
                color: "transparent"
                border.width: 1
                border.color: glassRoot.innerRim
            }
        }
        Rectangle {   // hairline where this widget meets the one above
            visible: glassRoot.joinTop
            x: Kirigami.Units.largeSpacing * 1.5
            width: parent.width - x * 2
            height: 1
            color: pal.alpha(pal.accentColor, pal.borderAlpha * 0.9)
        }
    }

    // inner top-edge glow + catch-light (only at the top of a card or of the whole slab)
    Rectangle {
        visible: !glassRoot.joinTop
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 2
        height: Math.min(parent.height * 0.45, Kirigami.Units.gridUnit * 6)
        radius: Math.max(0, glassRoot.radius - 2)
        gradient: Gradient {
            GradientStop { position: 0.0; color: pal.alpha(pal.accentColor, 0.09) }
            GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.04) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }
    Rectangle {
        visible: !glassRoot.joinTop
        x: glassRoot.radius
        y: 1
        width: Math.max(0, parent.width - 2 * glassRoot.radius)
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
            GradientStop { position: 0.5; color: pal.alpha(pal.text, 0.22) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
}
