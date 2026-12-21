// The Mocha Glass card: app icons, or window previews, as Settings.qml says.
// Knows nothing about KWin: it gets a model with caption / icon / windowId / closeable roles
// and a component that draws a window.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

FocusScope {
    id: root

    property var model
    property int currentIndex: 0
    property real screenWidth: 1920
    property real screenHeight: 1080
    property bool canClose: false
    property Component thumbnail
    property var windowLookup: null

    function _winMeta(winId) {
        if (!windowLookup || winId === undefined || winId === null)
            return null;
        try { return windowLookup(winId); } catch (e) { return null; }
    }
    function _lookupKey(map, winId) {
        const m = _winMeta(winId);
        if (!m || !map) return "";
        const df = m.df || "";
        const dfStrip = df.replace(/\.desktop$/i, "");
        const cls = m.cls || "";
        const keys = [df, df.toLowerCase(), dfStrip, dfStrip.toLowerCase(), cls, cls.toLowerCase()];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            if (k && map[k])
                return map[k];
        }
        return "";
    }
    function bestIcon(winId, fallbackIcon) {
        return _lookupKey(cfg.appIcons, winId) || fallbackIcon;
    }
    function bestAppName(winId, caption) {
        const found = _lookupKey(cfg.appNames, winId);
        if (found) return found;
        const t = String(caption || "");
        const parts = t.split(/ [—–-] /);
        return parts.length > 1 ? parts[parts.length - 1] : t;
    }

    Settings { id: cfg }
    readonly property bool previews: cfg.style === "previews"
    readonly property int sizeStep: cfg.size === "small" ? 0 : cfg.size === "large" ? 2 : 1

    signal selected(int index)
    signal activated(int index)
    signal closeRequested(int index)

    // Catppuccin Mocha
    readonly property color crust: "#11111b"
    readonly property color textColor: "#cdd6f4"
    readonly property color subtext: "#a6adc8"
    readonly property color accent: cfg.accent

    readonly property int pad: Kirigami.Units.gridUnit
    readonly property int maxColumns: Math.max(1, cfg.maxColumns)
    readonly property real aspect: Math.max(1.2, Math.min(2.0, screenWidth / Math.max(1, screenHeight)))
    // icons: 48 / 64 / 96 px; previews: 10 / 12.5 / 15 grid units wide
    readonly property int iconSize: previews ? Kirigami.Units.iconSizes.smallMedium
                                    : [Kirigami.Units.iconSizes.large, Kirigami.Units.iconSizes.huge, 96][sizeStep]
    readonly property int tileWidth: previews ? Math.round(Kirigami.Units.gridUnit * [10, 12.5, 15][sizeStep])
                                     : Math.round(iconSize * 1.9)
    readonly property int thumbHeight: Math.round((tileWidth - 12) / aspect)
    readonly property int tileHeight: previews ? thumbHeight + 12 + Kirigami.Units.gridUnit * 2
                                      : Math.round(iconSize + Kirigami.Units.gridUnit * 2.6)
    readonly property int gap: Kirigami.Units.smallSpacing * 2
    readonly property int fitColumns: Math.max(1, Math.min(maxColumns,
                                        Math.floor((screenWidth * 0.9 - pad * 2 + gap) / (tileWidth + gap))))
    // balanced rows: 10 windows -> 5 + 5, 9 -> 5 + 4, not 8 + 2
    readonly property int columns: Math.max(1, Math.min(grid.count,
                                        Math.ceil(grid.count / Math.max(1, Math.ceil(grid.count / fitColumns)))))
    readonly property int rows: Math.max(1, Math.ceil(grid.count / columns))
    readonly property int visibleRows: Math.max(1, Math.min(rows,
                                        Math.floor((screenHeight * 0.75 - pad * 3 - titleBar.height) / (tileHeight + gap))))

    width: Math.max(pad * 2 + columns * (tileWidth + gap) - gap, Kirigami.Units.gridUnit * 18)
    height: pad * 2 + visibleRows * (tileHeight + gap) - gap + (titleBar.visible ? pad * 0.75 + titleBar.height : 0)

    Rectangle {   // the card: Surfboard-style Mocha liquid glass (dark outer rim + accent inner hairline)
        anchors.fill: parent
        radius: cfg.cardRadius
        color: Qt.rgba(0.118, 0.118, 0.180, 0.96)
        border.width: 1
        border.color: Qt.rgba(0.067, 0.067, 0.106, 0.85)
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, Math.min(0.42, cfg.borderAlpha * 2.2))
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 2
            height: Math.min(parent.height * 0.35, 84)
            radius: Math.max(0, parent.radius - 2)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.07) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Rectangle {
            x: parent.radius
            y: 1
            width: Math.max(0, parent.width - 2 * parent.radius)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.5; color: Qt.rgba(0.804, 0.839, 0.957, 0.22) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
    }

    GridView {
        id: grid
        // each cell carries a gap on its right and bottom, which runs into the card's padding
        x: Math.round((root.width - root.columns * (root.tileWidth + root.gap) + root.gap) / 2)
        y: root.pad
        width: root.columns * cellWidth
        height: root.visibleRows * cellHeight
        cellWidth: root.tileWidth + root.gap
        cellHeight: root.tileHeight + root.gap
        model: root.model
        currentIndex: root.currentIndex
        focus: true
        clip: true
        interactive: root.rows > root.visibleRows
        keyNavigationWraps: true
        highlightMoveDuration: 0
        highlightFollowsCurrentItem: false
        boundsBehavior: Flickable.StopAtBounds
        // The selection glides between tiles: each edge springs on its own, the leading edge
        // a little faster, so the outline stretches toward where it is going and then settles.
        property bool glide: false
        Timer { interval: 60; running: true; onTriggered: grid.glide = true }
        highlight: Item {
            id: hl
            z: 0
            readonly property Item at: grid.currentItem
            property real l: at ? at.x : 0
            property real t: at ? at.y : 0
            property real r: at ? at.x + at.width : 0
            property real b: at ? at.y + at.height : 0
            readonly property real goalL: at ? at.x : 0
            readonly property real goalT: at ? at.y : 0
            Behavior on l { enabled: grid.glide; SpringAnimation { spring: hl.goalL < hl.l ? 4.5 : 2.6; damping: 0.36; epsilon: 0.3 } }
            Behavior on r { enabled: grid.glide; SpringAnimation { spring: hl.goalL > hl.l ? 4.5 : 2.6; damping: 0.36; epsilon: 0.3 } }
            Behavior on t { enabled: grid.glide; SpringAnimation { spring: hl.goalT < hl.t ? 4.5 : 2.6; damping: 0.36; epsilon: 0.3 } }
            Behavior on b { enabled: grid.glide; SpringAnimation { spring: hl.goalT > hl.t ? 4.5 : 2.6; damping: 0.36; epsilon: 0.3 } }
            x: l; y: t
            width: Math.max(0, r - l); height: Math.max(0, b - t)
            Rectangle {
                anchors.fill: parent
                radius: cfg.windowRadius
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                border.width: 2
                border.color: root.accent
            }
        }
        onCurrentIndexChanged: if (currentIndex !== root.currentIndex) root.selected(currentIndex)

        delegate: Item {
            id: cell
            required property int index
            required property var model
            readonly property bool current: GridView.isCurrentItem
            width: root.tileWidth
            height: root.tileHeight

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.activated(cell.index)
            }

            Rectangle {   // tile
                anchors.fill: parent
                radius: cfg.windowRadius
                // the selected look comes from the gliding highlight; tiles only show hover
                color: !cell.current && mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
            }

            Rectangle {   // previews: dark rounded well holding the window
                id: well
                visible: root.previews
                x: 6; y: 6
                width: parent.width - 12
                height: root.previews ? root.thumbHeight : 0
                radius: Math.max(0, cfg.windowRadius - 4)
                color: root.crust
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, cfg.borderAlpha)
                Loader {
                    anchors.fill: parent
                    anchors.margins: 4
                    readonly property var windowId: cell.model.windowId
                    active: root.previews
                    sourceComponent: root.thumbnail
                }
            }

            Kirigami.Icon {
                id: icon
                x: root.previews ? 10 : (parent.width - width) / 2
                y: root.previews ? well.y + well.height + (parent.height - well.y - well.height - height) / 2
                                 : Kirigami.Units.gridUnit * 0.6
                width: root.iconSize
                height: root.iconSize
                roundToIconSize: false
                smooth: true
                source: root.bestIcon(cell.model.windowId, cell.model.icon)
            }

            Text {   // icons: app name under the icon; previews: window title beside the icon
                anchors { left: root.previews ? icon.right : parent.left; right: parent.right
                          leftMargin: root.previews ? Kirigami.Units.smallSpacing : 6; rightMargin: 6 }
                y: root.previews ? icon.y + (icon.height - height) / 2 : icon.y + icon.height + Kirigami.Units.smallSpacing * 1.5
                horizontalAlignment: root.previews ? Text.AlignLeft : Text.AlignHCenter
                text: root.previews ? String(cell.model.caption || "") : root.bestAppName(cell.model.windowId, cell.model.caption)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: cell.current ? root.textColor : root.subtext
                font.pointSize: root.previews ? Kirigami.Theme.defaultFont.pointSize : Kirigami.Theme.smallFont.pointSize + 0.5
                font.weight: cell.current ? Font.DemiBold : Font.Normal
            }

            Rectangle {   // close button, on the selected or hovered tile
                visible: root.canClose && cell.model.closeable && (cell.current || mouse.containsMouse)
                anchors { right: parent.right; top: parent.top; margins: 5 }
                width: Kirigami.Units.gridUnit * 1.1; height: width; radius: width / 2
                color: closeMouse.containsMouse ? "#f38ba8" : Qt.rgba(0.067, 0.067, 0.106, 0.85)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, cfg.borderAlpha)
                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    color: closeMouse.containsMouse ? root.crust : root.textColor
                    font.pixelSize: parent.width * 0.5
                }
                MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.closeRequested(cell.index) }
            }
        }
    }

    Text {   // the selected window's full title
        id: titleBar
        visible: cfg.showTitle && !root.previews
        height: visible ? implicitHeight : 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                  leftMargin: root.pad * 1.5; rightMargin: root.pad * 1.5; bottomMargin: root.pad }
        horizontalAlignment: Text.AlignHCenter
        text: grid.currentItem ? String(grid.currentItem.model.caption || "") : ""
        textFormat: Text.PlainText
        elide: Text.ElideMiddle
        color: root.textColor
        font.pointSize: Kirigami.Theme.defaultFont.pointSize
    }

    Text {
        anchors.centerIn: parent
        visible: grid.count === 0
        text: "No open windows"
        color: root.subtext
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left) grid.moveCurrentIndexLeft();
        else if (event.key === Qt.Key_Right) grid.moveCurrentIndexRight();
        else if (event.key === Qt.Key_Up) grid.moveCurrentIndexUp();
        else if (event.key === Qt.Key_Down) grid.moveCurrentIndexDown();
        else return;
        root.selected(grid.currentIndex);
    }
}
