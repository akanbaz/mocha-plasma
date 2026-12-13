import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

ColumnLayout {
    id: card

    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth
    spacing: Kirigami.Units.largeSpacing

    readonly property bool hasShuffle: root.active && root.player.shuffle !== undefined
                                       && root.player.shuffle !== Mpris.ShuffleStatus.Unknown
    readonly property bool hasLoop: root.active && root.player.loopStatus !== undefined
                                    && root.player.loopStatus !== Mpris.LoopStatus.Unknown

    // ---- artwork + text ----
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 6.5
        Layout.topMargin: Kirigami.Units.smallSpacing

        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.largeSpacing * 1.5

            Item {
                Layout.preferredWidth: parent.height
                Layout.preferredHeight: parent.height
                Image {
                    id: bigArt
                    anchors.fill: parent
                    source: root.active ? (root.player.artUrl || "") : ""
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Kirigami.ShadowedTexture {
                    anchors.fill: parent
                    visible: bigArt.status === Image.Ready
                    source: bigArt
                    radius: Kirigami.Units.cornerRadius * 3
                    color: "transparent"
                    shadow.size: Kirigami.Units.gridUnit
                    shadow.color: Qt.rgba(0, 0, 0, 0.45)
                    shadow.yOffset: 3
                }
                Rectangle {
                    anchors.fill: parent
                    visible: bigArt.status !== Image.Ready
                    radius: Kirigami.Units.cornerRadius * 3
                    color: Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.14)
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: parent.width * 0.5
                        height: width
                        source: root.active ? (root.player.iconName || "media-default-album") : "media-default-album"
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2
                PC3.Label {
                    Layout.fillWidth: true
                    text: root.title
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                    font.weight: Font.DemiBold
                    color: root.text
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                PC3.Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.artist
                    color: root.mauve
                    elide: Text.ElideRight
                }
                PC3.Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.album
                    color: root.overlay
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    elide: Text.ElideRight
                }
            }
        }
    }

    // ---- seek bar ----
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        visible: root.length > 0

        PC3.Slider {
            id: seek
            Layout.fillWidth: true
            from: 0
            to: Math.max(1, root.length)
            enabled: root.active && !!root.player && root.player.canSeek
            // follow the player unless the user is dragging
            Binding on value { when: !seek.pressed; value: root.position; restoreMode: Binding.RestoreNone }
            onPressedChanged: if (!pressed) root.seekTo(value)
        }
        RowLayout {
            Layout.fillWidth: true
            PC3.Label {
                text: root.fmt(seek.pressed ? seek.value : root.position)
                font.family: root.mono
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                color: root.subtext
            }
            Item { Layout.fillWidth: true }
            PC3.Label {
                text: "-" + root.fmt(root.length - (seek.pressed ? seek.value : root.position))
                font.family: root.mono
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                color: root.subtext
            }
        }
    }

    // ---- transport ----
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Kirigami.Units.largeSpacing

        ToggleButton {
            visible: card.hasShuffle
            iconName: "media-playlist-shuffle"
            checked: root.active && root.player.shuffle === Mpris.ShuffleStatus.On
            tip: "Shuffle"
            onClicked: root.player.shuffle = checked ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
        }
        RoundButton {
            iconName: "media-skip-backward"
            enabled: root.active && !!root.player && root.player.canGoPrevious
            tip: "Previous"
            onClicked: root.player.Previous()
        }
        RoundButton {
            iconName: root.playing ? "media-playback-pause" : "media-playback-start"
            big: true
            enabled: root.active && !!root.player && (root.playing ? root.player.canPause : root.player.canPlay)
            tip: root.playing ? "Pause" : "Play"
            onClicked: root.player.PlayPause()
        }
        RoundButton {
            iconName: "media-skip-forward"
            enabled: root.active && !!root.player && root.player.canGoNext
            tip: "Next"
            onClicked: root.player.Next()
        }
        ToggleButton {
            visible: card.hasLoop
            iconName: root.active && root.player.loopStatus === Mpris.LoopStatus.Track
                      ? "media-playlist-repeat-song" : "media-playlist-repeat"
            checked: root.active && root.player.loopStatus !== Mpris.LoopStatus.None
            tip: root.active && root.player.loopStatus === Mpris.LoopStatus.Track ? "Repeat track"
                 : root.active && root.player.loopStatus === Mpris.LoopStatus.Playlist ? "Repeat all" : "Repeat off"
            onClicked: {
                const L = Mpris.LoopStatus;
                root.player.loopStatus = root.player.loopStatus === L.None ? L.Playlist
                                       : root.player.loopStatus === L.Playlist ? L.Track : L.None;
            }
        }
    }

    // ---- volume ----
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: root.active && root.player.volume !== undefined && root.player.volume >= 0

        Kirigami.Icon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            source: !root.active ? "audio-volume-high"
                  : root.player.volume <= 0 ? "audio-volume-muted"
                  : root.player.volume < 0.34 ? "audio-volume-low"
                  : root.player.volume < 0.67 ? "audio-volume-medium" : "audio-volume-high"
            color: root.subtext
            isMask: true
        }
        PC3.Slider {
            id: vol
            Layout.fillWidth: true
            from: 0
            to: 1
            stepSize: 0.01
            Binding on value { when: !vol.pressed; value: root.active ? root.player.volume : 0; restoreMode: Binding.RestoreNone }
            onMoved: if (root.active) root.player.changeVolume(value - root.player.volume, false)
        }
        PC3.Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
            horizontalAlignment: Text.AlignRight
            text: Math.round(vol.value * 100) + "%"
            font.family: root.mono
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: root.subtext
        }
    }

    // ---- player row: identity, open, switch ----
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: root.text
        opacity: 0.08
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            source: root.remote ? "smartphone" : (root.active ? (root.player.iconName || "media-playback-start") : "")
        }
        PC3.Label {
            Layout.fillWidth: true
            textFormat: Text.StyledText
            text: !root.active ? ""
                  : root.remote ? root.remoteApp + "<font color='" + root.overlay + "'>  ·  on </font>" + root.remoteDevice
                  : (root.player.identity || "")
            color: root.subtext
            elide: Text.ElideRight
        }
        PC3.ToolButton {
            visible: root.active && !root.remote
            text: "Open"
            icon.name: "window-new"
            onClicked: root.raisePlayer()
        }
        PC3.ToolButton {
            visible: root.remoteIsMusic
            text: "Play here"
            icon.name: "computer-laptop"
            QQC2.ToolTip.text: "Pause it on " + root.remoteDevice + " and carry on from the same second on this laptop (YouTube)"
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: root.continueHere()
        }
        PC3.ToolButton {
            visible: root.remote
            text: "KDE Connect"
            icon.name: "kdeconnect"
            QQC2.ToolTip.text: "Playing on " + root.remoteDevice + ": open KDE Connect"
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: root.raisePlayer()
        }
    }

    // other players (only when more than one is running)
    Flow {
        Layout.fillWidth: true
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing
        visible: playerChips.realCount > 1

        Repeater {
            id: playerChips
            model: root.playersModel
            property int realCount: 0
            // count real players from the model data (not from `visible`, which
            // is always false while this row itself is hidden)
            onItemAdded: Qt.callLater(recount)
            onItemRemoved: Qt.callLater(recount)
            onCountChanged: Qt.callLater(recount)
            function recount() {
                let n = 0;
                for (let i = 0; i < count; i++) {
                    const it = itemAt(i);
                    if (it && !it.model.isMultiplexer) n++;
                }
                realCount = n;
            }

            delegate: Rectangle {
                required property int index
                required property var model
                readonly property bool current: root.playersModel.currentIndex === index
                    || (root.active && model.identity === root.player.identity)
                visible: !model.isMultiplexer
                width: chipRow.implicitWidth + Kirigami.Units.largeSpacing * 2
                height: Kirigami.Units.gridUnit * 1.5
                radius: height / 2
                color: current ? Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.25) : Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: current ? Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.5) : Qt.rgba(1, 1, 1, 0.08)
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Icon {
                        width: Kirigami.Units.iconSizes.small; height: width
                        source: model.iconName || "media-playback-start"
                    }
                    PC3.Label {
                        text: model.identity || ""
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        color: current ? root.mauve : root.text
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.playersModel.currentIndex = index
                }
            }
        }
    }

    // ---- small building blocks ----
    component RoundButton: QQC2.AbstractButton {
        id: rb
        property string iconName
        property bool big: false
        property string tip
        implicitWidth: Math.round(Kirigami.Units.gridUnit * (big ? 2.6 : 1.9))
        implicitHeight: implicitWidth
        opacity: enabled ? 1 : 0.4
        background: Rectangle {
            radius: width / 2
            color: rb.big ? root.mauve : Qt.rgba(1, 1, 1, rb.hovered ? 0.10 : 0.0)
            scale: rb.pressed ? 0.92 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutBack } }
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
        contentItem: Item {
            Kirigami.Icon {
                anchors.centerIn: parent
                width: rb.big ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.small
                height: width
                source: rb.iconName
                isMask: true
                color: rb.big ? root.crust : root.text
            }
        }
        QQC2.ToolTip.text: tip
        QQC2.ToolTip.visible: hovered && tip.length > 0
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    component ToggleButton: QQC2.AbstractButton {
        id: tb
        property string iconName
        property string tip
        implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.7)
        implicitHeight: implicitWidth
        background: Rectangle {
            radius: width / 2
            color: tb.checked ? Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.22)
                              : Qt.rgba(1, 1, 1, tb.hovered ? 0.08 : 0)
        }
        contentItem: Item {
            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.small
                height: width
                source: tb.iconName
                isMask: true
                color: tb.checked ? root.mauve : root.overlay
            }
        }
        QQC2.ToolTip.text: tip
        QQC2.ToolTip.visible: hovered && tip.length > 0
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
    }
}
