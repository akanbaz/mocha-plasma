import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

Item {
    id: rep
    readonly property real maxTextWidth: Kirigami.Units.gridUnit * Plasmoid.configuration.maxTitleWidth
    // "graphite" (Mocha Islands panel theme): neutral glass, no buttons; "tinted": mauve
    readonly property bool graphite: Plasmoid.configuration.style === "graphite"

    // The slot animates its width; clip so the pill never draws over the
    // neighbouring widgets while it grows or shrinks, and fade it with the slot.
    Layout.preferredWidth: root.shown ? pill.implicitWidth : 0
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth
    Layout.fillHeight: true
    clip: true
    visible: root.shown || Layout.preferredWidth > 0.5
    opacity: root.shown ? 1 : 0
    Behavior on Layout.preferredWidth {
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.25)
        implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2   // same side padding as the other pills
        width: implicitWidth
        height: implicitHeight
        radius: height / 2
        clip: true
        color: rep.graphite
            ? Qt.rgba(1, 1, 1, (root.expanded || wheelArea.containsMouse) ? 0.11 : 0.06)
            : Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, (root.expanded || wheelArea.containsMouse) ? 0.20 : 0.12)
        border.width: 1
        border.color: rep.graphite
            ? Qt.rgba(1, 1, 1, root.expanded ? Math.min(1, pal.borderAlpha * 2) : pal.borderAlpha)
            : Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, root.expanded ? 0.55 : 0.28)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        // progress line along the bottom edge
        Rectangle {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            // inset from the rim and the rounded ends, so the line doesn't sit on the border
            anchors.bottomMargin: 1
            anchors.leftMargin: pill.radius * 0.7
            height: 2
            radius: 1
            width: (pill.width - pill.radius * 1.4) * root.progress
            visible: root.length > 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: rep.graphite ? Qt.rgba(1, 1, 1, 0.55) : root.mauve }
                GradientStop { position: 1; color: rep.graphite ? Qt.rgba(1, 1, 1, 0.30) : root.lavender }
            }
            Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
        }

        // whole-pill gestures: click, middle-click, scroll
        MouseArea {
            id: wheelArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton) root.player.PlayPause();
                else root.expanded = !root.expanded;
            }
            onWheel: wheel => {
                const step = wheel.angleDelta.y > 0 ? 1 : -1;
                if (wheel.modifiers & Qt.ShiftModifier) root.seekBy(step * 5e6);
                else root.volumeBy(step * 0.05);
            }
        }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            // artwork (round), falling back to the player's icon
            Item {
                Layout.preferredWidth: pill.height - 6
                Layout.preferredHeight: pill.height - 6
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.active ? (root.player.artUrl || "") : ""
                    sourceSize: Qt.size(64, 64)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Kirigami.ShadowedTexture {
                    anchors.fill: parent
                    visible: art.status === Image.Ready
                    source: art
                    radius: height / 2
                    color: "transparent"
                    // a slow spin while playing, like a record
                    rotation: 0
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 12000; loops: Animation.Infinite
                        running: root.playing && Plasmoid.configuration.spinArt && Kirigami.Units.longDuration > 1
                    }
                }
                Kirigami.Icon {
                    anchors.fill: parent
                    visible: art.status !== Image.Ready
                    source: root.active ? (root.player.iconName || "media-playback-start") : ""
                }
            }

            // title · artist, scrolling on hover when cut off
            Item {
                id: titleBox
                Layout.preferredWidth: Math.min(label.implicitWidth, rep.maxTextWidth)
                Layout.preferredHeight: label.implicitHeight
                clip: true

                Text {
                    id: label
                    y: 0
                    // at rest a long title ends in "…" instead of being cut mid-letter;
                    // on hover it shows in full and scrolls
                    width: wheelArea.containsMouse ? implicitWidth : titleBox.width
                    elide: wheelArea.containsMouse ? Text.ElideNone : Text.ElideRight
                    textFormat: Text.StyledText
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    color: root.text
                    text: root.active
                        ? "<b>" + label.esc(root.title) + "</b>"
                          + (root.artist ? "<font color='" + root.subtext + "'>  ·  " + label.esc(root.artist) + "</font>" : "")
                        : ""
                    function esc(s) {
                        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
                    }
                    readonly property real overflow: Math.max(0, implicitWidth - titleBox.width)

                    SequentialAnimation on x {
                        running: wheelArea.containsMouse && label.overflow > 0
                        loops: Animation.Infinite
                        PauseAnimation { duration: 600 }
                        NumberAnimation { to: -label.overflow; duration: label.overflow * 25; easing.type: Easing.InOutSine }
                        PauseAnimation { duration: 900 }
                        NumberAnimation { to: 0; duration: label.overflow * 12; easing.type: Easing.InOutSine }
                        onStopped: label.x = 0
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) root.player.PlayPause();
                        else root.expanded = !root.expanded;
                    }
                    onDoubleClicked: root.raisePlayer()
                    onWheel: wheel => wheel.accepted = false
                }
            }

            PillButton {
                visible: !rep.graphite
                iconName: "media-skip-backward"
                enabled: root.active && !!root.player && root.player.canGoPrevious
                onClicked: root.player.Previous()
            }
            PillButton {
                visible: !rep.graphite
                iconName: root.playing ? "media-playback-pause" : "media-playback-start"
                enabled: root.active && !!root.player && (root.playing ? root.player.canPause : root.player.canPlay)
                highlighted: true
                onClicked: root.player.PlayPause()
            }
            PillButton {
                visible: !rep.graphite
                iconName: "media-skip-forward"
                enabled: root.active && !!root.player && root.player.canGoNext
                onClicked: root.player.Next()
            }
        }
    }

    component PillButton: Item {
        id: btn
        property string iconName
        property bool highlighted: false
        signal clicked()

        Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 1.05)
        Layout.preferredHeight: Layout.preferredWidth
        opacity: enabled ? 1 : 0.4

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: root.mauve
            opacity: mouse.containsMouse ? 0.30 : (btn.highlighted ? 0.18 : 0)
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small
            height: width
            source: btn.iconName
            color: root.text
            isMask: true
            scale: mouse.pressed ? 0.85 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutBack } }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.enabled
            onClicked: btn.clicked()
            onWheel: wheel => wheel.accepted = false
        }
    }
}
