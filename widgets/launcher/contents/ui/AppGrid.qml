import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import QtQuick.Controls as QQC2

GridView {
    id: grid

    property real cellSize: Kirigami.Units.gridUnit * 6
    property int columns: 7
    property Item upTarget
    property Item downTarget

    signal launch(int index)
    signal menu(int index, Item item, string favoriteId)

    cellWidth: cellSize
    cellHeight: cellSize
    clip: true
    keyNavigationEnabled: true
    keyNavigationWraps: false
    highlightFollowsCurrentItem: false
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: 0

    PC3.ScrollBar.vertical: PC3.ScrollBar {}

    // Velocity tilt: while the grid scrolls, tiles lean back in proportion to how fast it
    // moves, and spring upright when it stops. A jump after a pause (search, reset) doesn't count.
    property real tilt: 0
    property real _lastY: 0
    property double _lastT: 0
    Behavior on tilt { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.05 } }
    onContentYChanged: {
        const now = Date.now();
        const dt = now - _lastT;
        if (dt > 8 && dt < 200) {
            const v = (contentY - _lastY) / dt;              // px per ms
            tilt = Math.max(-22, Math.min(22, v * 10));
            settle.restart();
        }
        _lastY = contentY;
        _lastT = now;
    }
    Timer { id: settle; interval: 80; onTriggered: grid.tilt = 0 }

    Keys.onReturnPressed: launch(currentIndex)
    Keys.onEnterPressed: launch(currentIndex)
    Keys.onUpPressed: event => {
        if (currentIndex < columns) {
            if (upTarget) upTarget.forceActiveFocus();
        } else {
            moveCurrentIndexUp();
        }
    }
    Keys.onDownPressed: event => {
        if (currentIndex + columns >= count) {
            if (downTarget) downTarget.forceActiveFocus();
            else if (currentIndex < count - 1) currentIndex = count - 1;
        } else {
            moveCurrentIndexDown();
        }
    }

    delegate: Item {
        id: tile
        required property int index
        required property var model

        readonly property bool selected: GridView.isCurrentItem && grid.activeFocus
        readonly property bool hot: hover.hovered || selected

        width: grid.cellWidth
        height: grid.cellHeight
        transform: Rotation {
            origin.x: tile.width / 2
            origin.y: tile.height / 2
            axis { x: 1; y: 0; z: 0 }
            angle: grid.tilt
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            radius: Kirigami.Units.cornerRadius * 2
            color: pal.accentColor
            opacity: tile.selected ? 0.30 : (hover.hovered ? 0.16 : 0)
            border.width: tile.selected ? 1 : 0
            border.color: pal.accentColor
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing * 2
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Kirigami.Units.iconSizes.large
                Layout.preferredHeight: Kirigami.Units.iconSizes.large
                source: tile.model.decoration
                active: tile.hot
                scale: tile.hot ? 1.08 : 1
                Behavior on scale {
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack }
                }
            }
            PC3.Label {
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: tile.model.display
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.95
            }
        }

        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: grid.launch(tile.index)
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: grid.menu(tile.index, tile, tile.model.favoriteId || "")
        }

        QQC2.ToolTip.text: tile.model.description || ""
        QQC2.ToolTip.visible: hover.hovered && (tile.model.description || "").length > 0
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay * 2
    }
}
