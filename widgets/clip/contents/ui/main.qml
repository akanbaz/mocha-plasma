/*
    Mocha Clipboard: centered clipboard history card.
    Click / Enter: make the item current and paste it into the app you
    were using (via contents/code/mocha-paste + ydotool).
    Ctrl+click / Ctrl+Enter: only copy it.
    Uses Plasma's own Klipper history, so nothing is lost.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.clipboard as Klipper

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

    Plasmoid.icon: "edit-paste"
    Plasmoid.title: "Clipboard"
    Plasmoid.status: PlasmaCore.Types.PassiveStatus     // lives in the tray overflow
    preferredRepresentation: compactRepresentation
    activationTogglesExpanded: false
    fullRepresentation: Item {}
    property string pasteHint: ""
    Timer {
        id: pasteHintTimer
        interval: 6000
        onTriggered: root.pasteHint = ""
    }
    function reportPasteFailure(data) {
        const err = String((data && data.stderr) || "") + String((data && data.stdout) || "");
        const missing = /ydotool missing/i.test(err);
        root.pasteHint = missing
            ? "Copied. Pasting needs ydotool (ydotoold and /dev/uinput)."
            : "Copied. Could not paste into the previous app.";
        pasteHintTimer.restart();
    }

    toolTipMainText: "Clipboard"
    toolTipSubText: pasteHint.length > 0 ? pasteHint
                    : "Click an item to paste · assign a shortcut (e.g. Meta+V) in Configure → Keyboard Shortcuts"

    Plasmoid.onActivated: toggle()
    onExpandedChanged: function () {
        if (root.expanded) {
            root.expanded = false;
            root.toggle();
        }
    }

    Klipper.HistoryModel {
        id: history
        filterCaseSensitivity: Qt.CaseInsensitive
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            const err = String(data.stderr || "") + String(data.stdout || "");
            const code = data["exit code"];
            const failed = (code !== undefined && Number(code) !== 0)
                           || /mocha-paste: ydotool (missing|failed)/i.test(err);
            if (failed) {
                root.reportPasteFailure(data);
            } else {
                root.pasteHint = "";
                pasteHintTimer.stop();
            }
        }
    }

    Kicker.WindowSystem { id: windowSystem }

    // Meta+V arrives twice for tray applets (activated + the tray expanding
    // us); treat calls that close together as one.
    property double lastToggle: 0

    function toggle() {
        const now = Date.now();
        if (now - lastToggle < 300) {
            return;
        }
        lastToggle = now;
        if (card.visible) {
            card.visible = false;
            return;
        }
        content.reset();
        if (root.pasteHint.length > 0) {
            pasteHintTimer.restart();
        }
        // Ask KWin where the pointer is. If that is slow or fails, open on the
        // primary screen anyway after a short wait instead of not opening at all.
        waitingForCursor = true;
        openFallback.restart();
        cursorQuery.connectSource(root.unique(root.codeCmd("mocha-cursor.sh") + " " + Plasmoid.configuration.popupWidth + " " + Plasmoid.configuration.popupHeight));
    }

    // Plasma's command runner silently ignores a command identical to one that
    // is still running, so every request gets a unique (shell comment) tag.
    property int requestSeq: 0
    function unique(cmd) {
        requestSeq++;
        return cmd + " # " + requestSeq;
    }

    property bool waitingForCursor: false
    Timer {
        id: openFallback
        interval: 700
        onTriggered: {
            if (!root.waitingForCursor) {
                return;
            }
            root.waitingForCursor = false;
            cursorQuery.connectedSources = [];
            root.showOnPrimaryScreen();
        }
    }

    // Fallback: centre the popup on the main screen (the one at the desktop's
    // top-left corner), not just whichever screen Qt lists first.
    function showOnPrimaryScreen() {
        const all = Qt.application.screens;
        let s = all.length > 0 ? all[0] : null;
        for (let i = 0; i < all.length; i++) {
            if (all[i].virtualX === 0 && all[i].virtualY === 0) {
                s = all[i];
                break;
            }
        }
        const sx = s ? s.virtualX : 0, sy = s ? s.virtualY : 0;
        const sw = s ? s.width : 1280, sh = s ? s.height : 720;
        const gap = Kirigami.Units.largeSpacing;
        const w = content.implicitWidth + card.margins.left + card.margins.right;
        const h = content.implicitHeight + card.margins.top + card.margins.bottom;
        // showAt() puts the popup just below-right of a point, so aim that point
        // so the popup ends up centred
        showAt(sx + (sw - w) / 2 - gap, sy + (sh - h) / 2 - gap, sx, sy, sw, sh);
    }

    // Place the popup just below-right of the pointer, flipping to stay on screen.
    function showAt(px, py, ax, ay, aw, ah) {
        const gap = Kirigami.Units.largeSpacing;
        // the dialog has no size until first shown: use content size + frame margins
        const w = content.implicitWidth + card.margins.left + card.margins.right;
        const h = content.implicitHeight + card.margins.top + card.margins.bottom;
        let x = px + gap, y = py + gap;
        if (x + w > ax + aw) x = px - w - gap;
        if (y + h > ay + ah) y = py - h - gap;
        card.x = Math.round(Math.max(ax + gap, Math.min(x, ax + aw - w - gap)));
        card.y = Math.round(Math.max(ay + gap, Math.min(y, ay + ah - h - gap)));
        card.visible = true;
        focusTimer.restart();
    }

    // take keyboard focus once the popup window actually exists
    Timer {
        id: focusTimer
        interval: 30
        property int tries: 0
        onTriggered: {
            card.requestActivate();
            windowSystem.forceActive(content);
            if (tries === 0) {
                content.opened();
            }
            // retry a few times if the window didn't actually get focus
            if (!card.active && card.visible && tries < 5) {
                tries++;
                restart();
            } else {
                tries = 0;
            }
        }
    }

    P5Support.DataSource {
        id: cursorQuery
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            if (!root.waitingForCursor) {
                return;   // too late: the fallback already opened the popup
            }
            root.waitingForCursor = false;
            openFallback.stop();
            const v = String(data.stdout || "").trim().split(/\s+/).map(Number);
            if (v.length >= 8 && isFinite(v[6]) && isFinite(v[7])) {
                content.popupWidth = v[6];
                content.popupHeight = v[7];
            }
            if (v.length >= 6 && v.slice(0, 6).every(n => isFinite(n)) && v[4] > 0 && v[5] > 0) {
                root.showAt(v[0], v[1], v[2], v[3], v[4], v[5]);
            } else {
                root.showOnPrimaryScreen();
            }
        }
    }

    // paste = true: set as clipboard, close, then paste into the previous app
    function activate(uuid, paste) {
        if (!uuid) {
            return;
        }
        history.moveToTop(uuid);
        card.visible = false;
        if (paste) {
            // paste into the app you were using (needs ydotoold running)
            runner.connectSource(root.unique(root.codeCmd("mocha-paste.sh")));
        }
    }

    compactRepresentation: Kirigami.Icon {
        source: Plasmoid.icon
        active: mouse.containsMouse
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.toggle()
        }
    }

    PlasmaCore.Dialog {
        id: card
        visible: false
        type: PlasmaCore.Dialog.PopupMenu
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true

        mainItem: ClipContent {
            id: content
            model: history
            pasteHint: root.pasteHint
            scale: cardScale
            opacity: cardOpacity
            onActivateRequested: (uuid, paste) => root.activate(uuid, paste)
            onCloseRequested: card.visible = false
            onPasteHintDismissed: {
                root.pasteHint = "";
                pasteHintTimer.stop();
            }
        }
    }
}
