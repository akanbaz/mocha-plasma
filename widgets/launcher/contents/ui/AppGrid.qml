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
    // moves, and spring upright when it stops. Speed is smoothed over the last few scroll
    // events (touchpads send many tiny ones, wheels a few big ones). A jump after a pause
    // (typing a search, reopening) doesn't count.
    property real tilt: 0
    property real _vel: 0
    property real _lastY: 0
    property double _lastT: 0
    Behavior on tilt { SpringAnimation { spring: 2.6; damping: 0.22; epsilon: 0.05 } }
    onContentYChanged: {
        const now = Date.now();
        const dt = now - _lastT;
        if (dt < 250) {
            const v = (contentY - _lastY) / Math.max(4, dt);    // px per ms
            _vel = _vel * 0.5 + v * 0.5;
            tilt = Math.max(-28, Math.min(28, _vel * 16));
            settle.restart();
        } else {
            _vel = 0;
        }
        _lastY = contentY;
        _lastT = now;
    }
    // Lean around the tile's horizontal centre line with a close perspective (Qt's own
    // Rotation uses a very distant one, so the lean is hardly visible on tile-sized items).
    function tiltMatrix(w, h) {
        const a = tilt * Math.PI / 180, s = Math.sin(a), c = Math.cos(a), d = w * 2.2;
        const cx = w / 2, cy = h / 2;
        return Qt.matrix4x4(1, -cx * s / d, 0, cx * s * cy / d,
                            0, c - cy * s / d, 0, cy - c * cy + cy * cy * s / d,
                            0, 0, 1, 0,
                            0, -s / d, 0, 1 + s * cy / d);
    }
    Timer { id: settle; interval: 180; onTriggered: { grid._vel = 0; grid.tilt = 0; } }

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
        transform: Matrix4x4 { matrix: grid.tiltMatrix(tile.width, tile.height) }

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
