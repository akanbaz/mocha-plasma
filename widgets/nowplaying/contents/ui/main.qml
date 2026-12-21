/*
    Mocha Now Playing: a glossy glass now-playing card for the desktop.
    Artwork, title, artist, progress and controls; fades away when nothing is
    playing or paused. Clicking the artwork brings the player to the front.
*/
import QtQuick
import QtQml
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    // Catppuccin colours: flavour and accent come from the widget's Appearance settings
    MochaPalette {
        id: pal
        flavour: Plasmoid.configuration.flavour
        accent: Plasmoid.configuration.accent
    }

    // helper scripts ship inside the widget, in contents/code
    function codeCmd(name) {
        const dir = decodeURIComponent(Qt.resolvedUrl("../code/").toString().replace(/^file:\/\//, ""));
        return (name.endsWith(".sh") ? "bash " : "python3 ") + "'" + dir + name + "'";
    }

    readonly property color text: pal.text
    readonly property color subtext: pal.subtext0
    readonly property color accent: pal.accentColor

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Mpris.Mpris2Model { id: mpris }

    // Pick the player to show: KDE's current player, unless it is a placeholder such as
    // the "about:blank" page a browser's picture-in-picture window registers; then prefer a
    // player that is playing a real track.
    property int playersTick: 0
    Instantiator {
        model: mpris
        delegate: QtObject {
            required property var model
            readonly property var container: model.container
            readonly property string track: container ? String(container.track || "") : ""
            readonly property int status: container ? container.playbackStatus : 0
            onTrackChanged: root.playersTick++
            onStatusChanged: root.playersTick++
        }
        onObjectAdded: root.playersTick++
        onObjectRemoved: root.playersTick++
        id: playerList
    }
    function isPlaceholder(p) {
        const t = p ? String(p.track || "").trim() : "";
        return !p || t === "" || t === "about:blank";
    }
    function choosePlayer(tick) {
        const cur = mpris.currentPlayer;
        if (cur && !isPlaceholder(cur)) {
            return cur;
        }
        let fallback = null;
        for (let i = 0; i < playerList.count; i++) {
            const o = playerList.objectAt(i);
            const c = o ? o.container : null;
            if (!c || isPlaceholder(c)) continue;
            if (c.playbackStatus === Mpris.PlaybackStatus.Playing) return c;
            if (!fallback) fallback = c;
        }
        return fallback || cur;
    }
    readonly property var player: choosePlayer(playersTick + (mpris.currentPlayer ? String(mpris.currentPlayer.track).length : 0))
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool active: !!player && !!player.track
        && (player.playbackStatus === Mpris.PlaybackStatus.Playing
            || player.playbackStatus === Mpris.PlaybackStatus.Paused)

    // like the media pill: only disappear after 1.5 s without media, so the gap
    // between two songs doesn't make the card blink
    property bool shown: active
    onActiveChanged: {
        if (active) { hideTimer.stop(); shown = true; } else { hideTimer.restart(); }
    }
    Timer { id: hideTimer; interval: 1500; onTriggered: root.shown = root.active }

    readonly property real length: active ? Number(player.length || 0) : 0
    readonly property real position: active ? Number(player.position || 0) : 0
    Timer {
        interval: 1000; repeat: true
        running: root.playing
        onTriggered: root.player.updatePosition()
    }

    // bring the player forward (KWin-assisted, see contents/code/mocha-raise)
    property int requestSeq: 0
    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
    }
    readonly property bool onPhone: active && String(player.desktopEntry || "").indexOf("org.kde.kdeconnect") === 0
    // "Play here" only for music and YouTube apps (same list as contents/code/mocha-continue-here)
    readonly property bool phoneMusic: onPhone && /spotify|youtube|yt ?music|morphe|revanced|vanced|newpipe|apple music|amazon music|jiosaavn|saavn|gaana|wynk|hungama|soundcloud|deezer|tidal|qobuz|pandora|napster|anghami|audiomack|resso|poweramp|musicolet|meld|vlc|music|podcast|pocket ?casts|audible/i.test(String(player.identity || "").replace(/ - [^-]*$/, ""))
        || (onPhone && !!player.album && !!player.artist)
    // pause the phone and carry on from the same second here (contents/code/mocha-continue-here)
    function continueHere() {
        requestSeq++;
        runner.connectSource(root.codeCmd("mocha-continue-here") + " # " + requestSeq);
    }

    function raisePlayer() {
        if (!active) return;
        if (String(player.desktopEntry || "").indexOf("org.kde.kdeconnect") === 0) {
            requestSeq++; runner.connectSource("kdeconnect-app # " + requestSeq); return;
        }
        if (player.canRaise) player.Raise();
        const q = s => "'" + String(s || "").replace(/'/g, "'\\''") + "'";
        requestSeq++;
        runner.connectSource(root.codeCmd("mocha-raise") + " " + Number(player.instancePid || player.kdePid || 0)
                             + " " + q(player.desktopEntry) + " " + q(player.track) + " # " + requestSeq);
    }

    // Web players (X, YouTube posts...) send whole multi-line posts as the "title", often
    // HTML-encoded (&amp;): decode the common entities and flatten to one line.
    function clean(s) {
        return String(s || "")
            .replace(/&#(\d+);/g, (m, n) => String.fromCodePoint(Number(n)))
            .replace(/&#x([0-9a-f]+);/gi, (m, n) => String.fromCodePoint(parseInt(n, 16)))
            .replace(/&quot;/g, "\"").replace(/&apos;|&#39;/g, "'")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&nbsp;/g, " ")
            .replace(/&amp;/g, "&")
            .replace(/\s+/g, " ").trim();
    }

    // A Chromium-based browser's picture-in-picture page (Brave, Chrome...) reports itself as "about:blank" with no title; the
    // song's name is still in the YouTube window's title ("YouTube - (35) Song - YouTube"
    // for the app, "Song - YouTube - <browser name>" for a tab), so borrow it from there.
    // The unfiltered window model is only created while that fallback is actually needed.
    readonly property bool needsYtFallback: active && isPlaceholder(player)
    Loader {
        id: ytLoader
        active: root.needsYtFallback
        sourceComponent: Component {
            TaskManager.TasksModel {
                filterByVirtualDesktop: false
                filterByScreen: false
                filterByActivity: false
                groupMode: TaskManager.TasksModel.GroupDisabled
                onDataChanged: root.ytTick++
                onCountChanged: root.ytTick++
            }
        }
        onLoaded: root.ytTick++
    }
    property int ytTick: 0
    readonly property string youtubeWindowTitle: {
        ytTick;
        const ytTasks = ytLoader.item;
        if (!ytTasks) return "";
        for (let i = 0; i < ytTasks.count; i++) {
            let t = String(ytTasks.data(ytTasks.index(i, 0), Qt.DisplayRole) || "");
            if (!/YouTube/.test(t) || /^YouTube$/.test(t)) continue;
            t = t.replace(/\s+[-—]\s+(Brave( Origin)?|Chromium|Google Chrome|Vivaldi|Microsoft Edge|Opera|(Mozilla )?Firefox)$/, "").replace(/^YouTube - /, "").replace(/ - YouTube$/, "")
                 .replace(/^\(\d+\)\s*/, "").trim();
            if (t && t !== "YouTube") return t;
        }
        return "";
    }
    readonly property string title: !active ? ""
        : (isPlaceholder(player) && youtubeWindowTitle) ? clean(youtubeWindowTitle) : clean(player.track)
    readonly property string artist: !active ? "" : (isPlaceholder(player) && youtubeWindowTitle) ? "YouTube" : clean(player.artist || player.identity)

    toolTipMainText: active ? title : "Nothing playing"
    toolTipSubText: active ? [artist, clean(player.album), clean(player.identity)].filter(s => !!s).join("\n") : ""

    fullRepresentation: Item {
        id: rep
        // fill the whole desktop slot so the gaps between cards stay even
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumWidth: Number.POSITIVE_INFINITY
        Layout.maximumHeight: Number.POSITIVE_INFINITY
        Layout.preferredWidth: Kirigami.Units.gridUnit * 17
        Layout.preferredHeight: Kirigami.Units.gridUnit * 6.5

        opacity: root.shown ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

        HoverHandler { id: hover }
        GlassCard { anchors.fill: parent; hovered: hover.hovered }

        RowLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            // artwork (rounded), falling back to the player's icon
            Item {
                Layout.preferredWidth: parent.height
                Layout.preferredHeight: parent.height
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.active ? (root.player.artUrl || "") : ""
                    sourceSize: Qt.size(192, 192)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Kirigami.ShadowedTexture {
                    anchors.fill: parent
                    visible: art.status === Image.Ready
                    source: art
                    radius: pal.windowRadius
                    color: "transparent"
                }
                Rectangle {
                    anchors.fill: parent
                    visible: art.status !== Image.Ready
                    radius: pal.windowRadius
                    color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: parent.width * 0.5; height: width
                        source: root.active ? (root.player.iconName || "media-default-album") : "media-default-album"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.raisePlayer()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                QQC2.Label {
                    Layout.fillWidth: true
                    text: root.title
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    maximumLineCount: 1
                    color: root.text
                    font.weight: Font.DemiBold
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    elide: Text.ElideRight
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: root.artist
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    maximumLineCount: 1
                    color: root.subtext
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    elide: Text.ElideRight
                }
                Item { Layout.fillHeight: true }

                // progress
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 3
                    radius: 1.5
                    color: Qt.rgba(1, 1, 1, 0.12)
                    visible: root.length > 0
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        color: root.accent
                        width: parent.width * Math.max(0, Math.min(1, root.position / Math.max(1, root.length)))
                        Behavior on width { NumberAnimation { duration: 900 } }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Item { Layout.fillWidth: true }
                    CardButton {
                        iconName: "media-skip-backward"
                        enabled: root.active && !!root.player && root.player.canGoPrevious
                        onClicked: root.player.Previous()
                    }
                    CardButton {
                        iconName: root.playing ? "media-playback-pause" : "media-playback-start"
                        big: true
                        enabled: root.active && !!root.player && (root.playing ? root.player.canPause : root.player.canPlay)
                        onClicked: root.player.PlayPause()
                    }
                    CardButton {
                        iconName: "media-skip-forward"
                        enabled: root.active && !!root.player && root.player.canGoNext
                        onClicked: root.player.Next()
                    }
                    Item { Layout.fillWidth: true }
                    // playing on the phone: continue it on this laptop
                    CardButton {
                        visible: root.phoneMusic
                        iconName: "computer-laptop"
                        onClicked: root.continueHere()
                        QQC2.ToolTip.text: "Play here: pause the phone, carry on from the same second on this laptop"
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }
        }
    }

    component CardButton: QQC2.AbstractButton {
        id: b
        property string iconName
        property bool big: false
        implicitWidth: Math.round(Kirigami.Units.gridUnit * (big ? 1.8 : 1.4))
        implicitHeight: implicitWidth
        opacity: enabled ? 1 : 0.4
        background: Rectangle {
            radius: width / 2
            color: b.big ? root.accent : Qt.rgba(1, 1, 1, b.hovered ? 0.14 : 0)
            scale: b.pressed ? 0.9 : 1
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
        }
        contentItem: Item {
            Kirigami.Icon {
                anchors.centerIn: parent
                width: b.big ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.small
                height: width
                source: b.iconName
                isMask: true
                color: b.big ? pal.crust : root.text
            }
        }
    }
}
