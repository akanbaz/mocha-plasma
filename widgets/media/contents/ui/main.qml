/*
    Mocha Media: now-playing pill for the panel, with a detail card.

    Pill:  click = open card · middle-click = play/pause
           scroll = volume · Shift+scroll = seek ±5 s
           double-click title = bring the player to the front
    Card:  artwork, seek bar, shuffle/prev/play/next/repeat, volume,
           open player, switch between players.
    The pill takes no space when nothing is playing or paused.
*/
import QtQuick
import QtQml
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as P5Support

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

    // Catppuccin Mocha
    // accent follows the colour scheme (Mocha Tweaks → Accent)
    readonly property color mauve: pal.accentColor
    readonly property color lavender: Qt.lighter(pal.accentColor, 1.12)
    readonly property color text: pal.text
    readonly property color subtext: pal.subtext0
    readonly property color overlay: pal.overlay1
    readonly property color surface: pal.surface0
    readonly property color crust: pal.crust
    readonly property string mono: "JetBrainsMono Nerd Font"

    Mpris.Mpris2Model { id: mpris }
    readonly property var playersModel: mpris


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

    // `shown` follows `active`, but only hides after 1.5 s of inactivity, so the
    // brief "no track" gaps between songs don't make the pill flicker.
    property bool shown: active
    onActiveChanged: {
        if (active) {
            hideTimer.stop();
            shown = true;
        } else {
            hideTimer.restart();
        }
    }
    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.shown = root.active
    }

    // position in µs, kept fresh while playing
    readonly property real length: active ? Number(player.length || 0) : 0
    readonly property real position: active ? Number(player.position || 0) : 0
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

    Timer {
        interval: 1000
        repeat: true
        running: root.playing && (root.expanded || Plasmoid.status === PlasmaCore.Types.ActiveStatus)
        onTriggered: root.player.updatePosition()
    }

    function fmt(us) {
        const t = Math.max(0, Math.floor(Number(us) / 1e6));
        const h = Math.floor(t / 3600), m = Math.floor((t % 3600) / 60), s = t % 60;
        const ss = (s < 10 ? "0" : "") + s;
        return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + ss : m + ":" + ss;
    }
    function seekBy(us) {
        if (active && player.canSeek) {
            player.Seek(us);
            player.updatePosition();
        }
    }
    function seekTo(us) {
        seekBy(us - position);
    }
    // Media playing on a phone through KDE Connect has no window here.
    readonly property bool remote: active && String(player.desktopEntry || "").indexOf("org.kde.kdeconnect") === 0
    readonly property string remoteApp: remote ? String(player.identity || "").replace(/ - [^-]*$/, "") : ""
    // "Play here" only for music and YouTube apps (same list as contents/code/mocha-continue-here):
    // for X, Instagram, browsers... the phone sends post text, not a song, and no link
    readonly property bool remoteIsMusic: remote && /spotify|youtube|yt ?music|morphe|revanced|vanced|newpipe|apple music|amazon music|jiosaavn|saavn|gaana|wynk|hungama|soundcloud|deezer|tidal|qobuz|pandora|napster|anghami|audiomack|resso|poweramp|musicolet|meld|vlc|music|podcast|pocket ?casts|audible/i.test(remoteApp)
        || (remote && !!player.album && !!player.artist)
    readonly property string remoteDevice: remote ? (String(player.identity || "").match(/ - ([^-]*)$/) || ["", "phone"])[1] : ""

    // Bring the player's window to the front. The app's own Raise() is usually
    // blocked by KWin's focus-stealing prevention on Wayland, so mocha-raise
    // asks KWin to activate the matching window directly.
    function raisePlayer() {
        if (!active) {
            return;
        }
        expanded = false;
        if (remote) {
            // nothing to raise locally: open KDE Connect, where the phone's controls live
            raiser.connectSource(root.unique("kdeconnect-app"));
            return;
        }
        if (player.canRaise) {
            player.Raise();
        }
        const q = s => "'" + String(s || "").replace(/'/g, "'\\''") + "'";
        const pid = Number(player.instancePid || player.kdePid || 0);
        raiser.connectSource(root.unique(root.codeCmd("mocha-raise") + " " + pid + " "
                             + q(player.desktopEntry) + " " + q(player.track)));
    }

    // Continue the phone's song on this laptop: contents/code/mocha-continue-here pauses the
    // phone and opens the same track on YouTube at the same second.
    function continueHere() {
        if (!remote) {
            return;
        }
        expanded = false;
        raiser.connectSource(root.unique(root.codeCmd("mocha-continue-here")));
    }

    // Plasma's command runner silently ignores a command identical to one that
    // is still running, so every request gets a unique (shell comment) tag.
    property int requestSeq: 0
    function unique(cmd) {
        requestSeq++;
        return cmd + " # " + requestSeq;
    }

    P5Support.DataSource {
        id: raiser
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
    }

    function volumeBy(delta) {
        if (active) {
            player.changeVolume(delta, true);
        }
    }

    preferredRepresentation: compactRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: shown ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    onShownChanged: if (!shown) expanded = false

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
    readonly property string artist: !active ? "" : (isPlaceholder(player) && youtubeWindowTitle) ? "YouTube" : clean(player.artist)
    readonly property string album: active ? clean(player.album) : ""

    toolTipMainText: active ? title : "Nothing playing"
    toolTipSubText: active
        ? [artist, album, clean(player.identity)].filter(s => !!s).join("\n")
          + "\n\nClick: details · Middle-click: play/pause\nScroll: volume · Shift+scroll: seek"
        : ""

    compactRepresentation: Pill {}
    fullRepresentation: Card {}
}
