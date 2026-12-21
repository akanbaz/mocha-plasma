/*
    Mocha Well: groups the widgets after it in a panel. It takes almost no room itself and
    draws one rounded glass backdrop from its own place to the end of the panel's widgets,
    under them (widgets later in the panel paint above it).
    Put it right before the first widget of the group; the group runs to the panel's end.
    Horizontal panels only; elsewhere it draws nothing.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal

    MochaPalette {
        id: pal
        flavour: Plasmoid.configuration.flavour
        accent: Plasmoid.configuration.accent
    }

    fullRepresentation: Item {
        id: rep
        Layout.preferredWidth: Kirigami.Units.smallSpacing
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        Layout.fillHeight: true

        // how far the panel's widgets reach to our right, in our own coordinates
        property real reach: 0
        property Item row: null
        function findRow() {
            // the panel lays its widgets out in one row: the nearest ancestor holding us
            // and at least two other widgets
            for (let a = rep; a && a.parent; a = a.parent) {
                if (a.parent.children.length >= 3) {
                    return a.parent;
                }
            }
            return null;
        }
        function measure() {
            if (!row) {
                row = findRow();
            }
            if (!row) {
                reach = 0;
                return;
            }
            let right = 0;
            for (let i = 0; i < row.children.length; i++) {
                const c = row.children[i];
                if (c.visible && c.width > 0 && c.height > 0) {
                    right = Math.max(right, c.x + c.width);
                }
            }
            reach = Math.max(0, right - rep.mapToItem(row, 0, 0).x);
        }
        // Widgets grow, hide and appear without telling us, and QML can't watch a sibling's
        // geometry generically: look again once a second (a few dozen property reads).
        Timer {
            interval: 1000
            running: root.inPanel && rep.visible
            repeat: true
            triggeredOnStart: true
            onTriggered: rep.measure()
        }
        onWidthChanged: measure()

        Rectangle {
            visible: root.inPanel && rep.reach > 0
            anchors.verticalCenter: parent.verticalCenter
            width: rep.reach + Kirigami.Units.smallSpacing
            // a pill plus 3 px each side. It may stand a little taller than our own slot (a
            // floating panel's slot is shorter than that), which is the look; only a panel too
            // thin for it caps it, so it never spills out of the panel
            height: Math.min(rep.Window.height > 0 ? rep.Window.height - 2 : Infinity,
                             Math.round(Kirigami.Units.gridUnit * 1.25) + 6)
            radius: height / 2
            color: pal.alpha(pal.crust, 0.55)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, pal.borderAlpha * 0.6)
            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
    }
}
