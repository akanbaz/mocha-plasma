/*
    Mocha VPN: a top-bar pill showing which country the VPN exits in (🇬🇧 GB, or
    🇮🇳 IN › GB for a provider's "virtual location"), or a dim "VPN off". Click for a
    compact Mocha glass card listing the saved VPN connections with round flags and ping
    times; click one to switch to it, or disconnect. Everything goes through
    contents/code/mocha-vpn (NetworkManager, an optional Cloudflare trace for the real exit country,
    ping for latency).
*/
import QtQuick
import QtQml
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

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
    readonly property color green: pal.green
    readonly property color yellow: pal.yellow
    readonly property color red: pal.red
    readonly property color subtext: pal.subtext0
    readonly property color overlay: pal.overlay2   // overlay0 was too faint on the panel
    readonly property color text: pal.text
    readonly property color mauve: pal.accentColor
    readonly property string mono: "JetBrainsMono Nerd Font"

    // The pill is the widget itself; the card is our own frameless glass popup, so it can
    // look like the other Mocha cards instead of Plasma's standard popup frame.
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: cardOpen ? PlasmaCore.Types.RequiresAttentionStatus
        : (status.state === "off" && !Plasmoid.configuration.showWhenOff) ? PlasmaCore.Types.HiddenStatus
        : PlasmaCore.Types.ActiveStatus

    property var status: ({ state: "off" })
    property var vpns: []
    property string pending: ""     // connection being switched to, until NetworkManager reports it
    property bool cardOpen: false
    property Item pillItem: null
    property double closedAt: 0     // a click on the pill closes the card first; don't reopen it

    // ---------------------------------------------------------------- helper calls
    readonly property string helper: "MOCHA_VPN_CHECK_EXIT=" + (Plasmoid.configuration.checkExit ? "1" : "0")
                                     + " " + root.codeCmd("mocha-vpn")
    property int seq: 0
    function run(args) {
        seq++;
        exec.connectSource(helper + " " + args + " # " + seq);
    }
    function quote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'";
    }
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            let out;
            try {
                out = JSON.parse(String(data.stdout || "null"));
            } catch (e) {
                return;
            }
            if (source.indexOf(" status ") > 0) {
                root.status = out || { state: "off" };
                if (root.pending && root.status.state !== "connecting") {
                    root.pending = "";
                }
            } else if (source.indexOf(" list ") > 0) {
                root.vpns = out || [];
            } else {
                root.refresh();
            }
        }
    }
    function refresh() {
        run("status");
        if (cardOpen) {
            run("list");
        }
    }

    // plasma-nm is optional (CI's Plasma container does not ship it). Probe at runtime
    // so a missing module never becomes a top-level import crash.
    property var nmHolder: null
    property var nmStatus: null
    property var nmEnabled: null
    property var nmHandler: null
    property bool nmAttached: false
    function probeNetworkManagement() {
        if (nmAttached) {
            return;
        }
        try {
            const holder = Qt.createQmlObject(
                "import QtQuick\n"
                + "import org.kde.plasma.networkmanagement\n"
                + "QtObject {\n"
                + "    property QtObject status: NetworkStatus {}\n"
                + "    property QtObject enabled: EnabledConnections {}\n"
                + "    property QtObject handler: Handler {}\n"
                + "}\n",
                root, "mochaNmProbe");
            nmHolder = holder;
            nmStatus = holder.status;
            nmEnabled = holder.enabled;
            nmHandler = holder.handler;
            nmAttached = !!(nmStatus || nmEnabled || nmHandler);
        } catch (e) {
            nmHolder = null;
            nmStatus = null;
            nmEnabled = null;
            nmHandler = null;
            nmAttached = false;
        }
    }
    function scheduleNmRefresh() {
        nmDebounce.restart();
    }
    Timer {
        id: nmDebounce
        interval: 250
        onTriggered: root.refresh()
    }
    Connections {
        target: root.nmStatus
        enabled: root.nmStatus !== null
        function onActiveConnectionsChanged() { root.scheduleNmRefresh() }
        function onConnectivityChanged() { root.scheduleNmRefresh() }
    }
    Connections {
        target: root.nmEnabled
        enabled: root.nmEnabled !== null
        function onNetworkingEnabled() { root.scheduleNmRefresh() }
        function onWirelessEnabled() { root.scheduleNmRefresh() }
    }
    Connections {
        target: root.nmHandler
        enabled: root.nmHandler !== null
        function onConnectionActivationFailed() { root.scheduleNmRefresh() }
        function onHotspotActiveChanged() { root.scheduleNmRefresh() }
    }
    Component.onCompleted: probeNetworkManagement()
    Component.onDestruction: {
        nmDebounce.stop();
        nmStatus = null;
        nmEnabled = null;
        nmHandler = null;
        if (nmHolder) {
            nmHolder.destroy();
            nmHolder = null;
        }
        nmAttached = false;
    }

    readonly property int pollMs: {
        if (root.connecting) {
            return 1000;
        }
        if (root.cardOpen) {
            return 3000;
        }
        const cfg = Plasmoid.configuration.interval;
        // With a live NM listener, idle checks are only a safety net.
        return root.nmAttached ? Math.max(cfg, 60000) : cfg;
    }
    Timer {
        interval: root.pollMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    onCardOpenChanged: {
        if (cardOpen) {
            run("list");
        } else {
            closedAt = Date.now();
        }
    }
    // a keyboard shortcut set for the widget ("activate widget") opens the glass card
    Connections {
        target: Plasmoid
        function onActivated() {
            root.cardOpen = !root.cardOpen;
        }
    }

    function toggleCard() {
        if (!cardOpen && Date.now() - closedAt < 300) {
            return;   // this click is what just closed it
        }
        cardOpen = !cardOpen;
    }

    function connectTo(name) {
        pending = name;
        run("up " + quote(name));
    }
    function disconnectAll() {
        pending = "";
        run("down");
    }

    // ---------------------------------------------------------------- state
    // "GB" -> 🇬🇧
    function flag(cc) {
        if (!cc || cc.length !== 2) {
            return "";
        }
        const A = 0x1F1E6;
        return String.fromCodePoint(A + cc.charCodeAt(0) - 65, A + cc.charCodeAt(1) - 65);
    }
    readonly property bool on: status.state === "on"
    readonly property bool connecting: status.state === "connecting" || pending !== ""
    readonly property bool virtualLoc: on && !!status.virtual
    readonly property color accent: connecting ? yellow : on ? green : overlay

    toolTipMainText: cardOpen ? "" : on ? (virtualLoc ? "VPN on: " + status.namedName + " (virtual), sites see " + status.countryName
                                      : "VPN on: " + (status.countryName || status.country || "unknown country"))
                   : connecting ? "VPN connecting…" : "VPN off"
    toolTipSubText: cardOpen ? "" : (on ? status.name + (status.ip ? "\nExit IP " + status.ip : "")
                          + (virtualLoc ? "\n\n" + status.name + " is a virtual location: its server is in "
                                          + status.countryName + ", so websites see a " + status.countryName
                                          + " address, not " + status.namedName + "." : "")
                        : connecting ? (pending || status.name || "") : "Your traffic isn't going through a VPN")
                    + "\n\nClick to switch or disconnect"

    // ---------------------------------------------------------------- the pill
    fullRepresentation: MouseArea {
        id: area
        Layout.preferredWidth: pill.implicitWidth
        Layout.minimumWidth: pill.implicitWidth
        Layout.fillHeight: true
        hoverEnabled: true
        onClicked: root.toggleCard()

        Rectangle {
            id: pill
            Component.onCompleted: root.pillItem = pill
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.25)
            implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
            width: implicitWidth
            height: implicitHeight
            radius: height / 2
            // off: a quiet neutral pill; colour is kept for on (green) and connecting (yellow)
            readonly property bool calm: !root.on && !root.connecting
            // "flat": no pill at all while off, for a panel that groups its widgets (Mocha Well)
            readonly property bool flat: calm && Plasmoid.configuration.flat
            color: flat ? Qt.rgba(1, 1, 1, (area.containsMouse || root.cardOpen) ? 0.08 : 0)
                 : calm ? Qt.rgba(1, 1, 1, (area.containsMouse || root.cardOpen) ? 0.11 : 0.06)
                        : Qt.rgba(root.accent.r, root.accent.g, root.accent.b,
                                  (area.containsMouse || root.cardOpen) ? 0.22 : 0.14)
            border.width: 1
            border.color: flat ? "transparent"
                        : calm ? Qt.rgba(1, 1, 1, pal.borderAlpha) : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.36)
            Behavior on color { ColorAnimation { duration: 150 } }

            Row {
                id: row
                anchors.centerIn: parent
                spacing: Math.round(Kirigami.Units.smallSpacing * 1.5)

                Text {   // shield: locked when on, crossed out when off; pulses while connecting
                    text: (root.on || root.connecting) ? "\u{f099d}" : "\u{f099c}"
                    color: root.accent
                    font.family: root.mono
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize
                    anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity {
                        running: root.connecting
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 500 }
                        NumberAnimation { to: 1; duration: 500 }
                        onStopped: parent.opacity = 1
                    }
                }
                Text {
                    visible: root.on && Plasmoid.configuration.showFlag && text.length > 0
                    text: root.flag(root.virtualLoc ? root.status.named : root.status.country)
                    font.family: "Noto Color Emoji"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: root.connecting ? "Connecting…"
                        : root.on ? (root.virtualLoc ? root.status.named : (root.status.country || "VPN"))
                        : "VPN off"
                    color: root.on && !root.connecting ? root.text : root.subtext
                    font.family: root.mono
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {   // where traffic really exits, for virtual locations
                    visible: root.virtualLoc && !root.connecting
                    text: "› " + root.status.country
                    color: root.yellow
                    font.family: root.mono
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {   // chevron: it opens a card
                    text: "\u{f0140}"
                    color: root.subtext
                    font.family: root.mono
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    anchors.verticalCenter: parent.verticalCenter
                    rotation: root.cardOpen ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 150 } }
                }
            }
        }
    }

    // ---------------------------------------------------------------- the glass card
    PlasmaCore.Dialog {
        id: dialog
        visualParent: root.pillItem
        location: Plasmoid.location
        type: PlasmaCore.Dialog.PopupMenu
        backgroundHints: PlasmaCore.Dialog.NoBackground
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        visible: root.cardOpen
        onVisibleChanged: if (!visible) root.cardOpen = false

        mainItem: Item {
            id: shell
            // room around the card for its soft shadow
            readonly property int shadowPad: Kirigami.Units.smallSpacing * 2
            readonly property int rowHeight: Math.round(Kirigami.Units.gridUnit * 1.4)
            width: Kirigami.Units.gridUnit * 10.5 + shadowPad * 2
            height: list.implicitHeight + 6 + shadowPad * 2
            focus: true
            Keys.onEscapePressed: root.cardOpen = false

            // the card: Surfboard-style Mocha liquid glass (dark outer rim + accent inner hairline)
            Kirigami.ShadowedRectangle {
                id: glass
                anchors.fill: parent
                anchors.margins: shell.shadowPad
                radius: pal.cardRadius
                color: pal.alpha(pal.base, 0.93)
                border.width: 1
                border.color: pal.alpha(pal.crust, 0.82)
                shadow.size: shell.shadowPad
                shadow.color: Qt.rgba(0, 0, 0, 0.42)
                shadow.yOffset: 2

                // luminous accent inner rim
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.max(0, parent.radius - 1)
                    color: "transparent"
                    border.width: 1
                    border.color: pal.alpha(pal.accentColor, Math.min(0.42, pal.borderAlpha * 2.2))
                }
                // sheen across the top
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 2
                    height: Math.round(parent.height * 0.40)
                    radius: Math.max(0, parent.radius - 2)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: pal.alpha(pal.accentColor, 0.08) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                    }
                }
                // light catching the top edge
                Rectangle {
                    x: parent.radius
                    y: 1
                    width: parent.width - 2 * parent.radius
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                        GradientStop { position: 0.5; color: pal.alpha(pal.text, 0.22) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                    }
                }

                ColumnLayout {
                    id: list
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 1

                    Repeater {
                        model: root.vpns
                        delegate: ServerRow {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: shell.rowHeight
                            vpn: modelData
                        }
                    }

                    QQC2.Label {
                        visible: root.vpns.length === 0
                        Layout.fillWidth: true
                        Layout.margins: Kirigami.Units.largeSpacing
                        horizontalAlignment: Text.AlignHCenter
                        text: "No saved VPN connections"
                        color: root.subtext
                        font: Kirigami.Theme.smallFont
                    }

                    Rectangle {   // separator
                        visible: root.on || root.connecting
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        Layout.topMargin: 2
                        Layout.bottomMargin: 2
                        Layout.preferredHeight: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }

                    RowButton {
                        visible: root.on || root.connecting
                        Layout.fillWidth: true
                        Layout.preferredHeight: shell.rowHeight
                        onClicked: root.disconnectAll()
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
                            anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5
                            spacing: Kirigami.Units.smallSpacing * 1.5
                            Text {
                                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.9)
                                horizontalAlignment: Text.AlignHCenter
                                text: "\u{f0425}"   // power
                                color: root.red
                                font.family: root.mono
                                font.pointSize: Kirigami.Theme.smallFont.pointSize + 1
                            }
                            QQC2.Label {
                                Layout.fillWidth: true
                                text: "Disconnect VPN"
                                color: root.text
                                font: Kirigami.Theme.smallFont
                            }
                        }
                    }
                }
            }
        }
    }

    // A full-width clickable row with a soft hover highlight.
    component RowButton: MouseArea {
        id: rb
        property bool highlighted: false
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: pal.windowRadius
            color: rb.highlighted ? "transparent" : Qt.rgba(1, 1, 1, rb.containsMouse ? 0.07 : 0)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    // One saved VPN: round flag, name, ✓ when active, ping time.
    component ServerRow: RowButton {
        id: sr
        property var vpn: ({})
        readonly property bool isActive: !!vpn.active && !root.pending
        readonly property bool isPending: root.pending === vpn.name || (!!vpn.connecting && !!vpn.active)
        highlighted: isActive
        onClicked: if (!isActive && !isPending) root.connectTo(vpn.name)

        // active row: an accent-tinted panel
        Rectangle {
            anchors.fill: parent
            visible: sr.isActive || sr.isPending
            radius: pal.windowRadius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, sr.containsMouse ? 0.22 : 0.16) }
                GradientStop { position: 1.0; color: Qt.rgba(root.green.r, root.green.g, root.green.b, 0.07) }
            }
            border.width: 1
            border.color: Qt.rgba(root.mauve.r, root.mauve.g, root.mauve.b, 0.28)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
            anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5
            spacing: Kirigami.Units.smallSpacing * 1.5

            RoundFlag {
                cc: sr.vpn.country || ""
                Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 0.9)
                Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 0.9)
            }
            QQC2.Label {
                text: sr.vpn.name || ""
                color: root.text
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: sr.isActive ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
                Layout.fillWidth: !sr.isActive
            }
            Text {
                visible: sr.isActive
                text: "\u{f012c}"   // check
                color: root.text
                font.family: root.mono
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                Layout.fillWidth: true
            }
            // right side: green dot + ms when active, ms otherwise, or "Connecting…"
            Rectangle {
                visible: sr.isActive
                Layout.preferredWidth: 6
                Layout.preferredHeight: 6
                radius: 3
                color: root.green
                Rectangle {   // soft glow
                    anchors.centerIn: parent
                    width: 12; height: 12; radius: 6
                    color: Qt.rgba(root.green.r, root.green.g, root.green.b, 0.22)
                    z: -1
                }
            }
            QQC2.Label {
                text: sr.isPending ? "Connecting…"
                    : (sr.vpn.ms === null || sr.vpn.ms === undefined) ? "—" : sr.vpn.ms + " ms"
                color: sr.isPending ? root.yellow : root.subtext
                font.pointSize: Kirigami.Theme.smallFont.pointSize - 0.5
                font.features: { "tnum": 1 }
            }
        }
    }

    // A country flag cut into a circle, with a faint rim.
    component RoundFlag: Item {
        id: rf
        property string cc
        Item {
            id: flagSrc
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Text {
                anchors.centerIn: parent
                text: root.flag(rf.cc)
                font.family: "Noto Color Emoji"
                font.pixelSize: Math.round(parent.height * 1.5)
            }
        }
        Rectangle {
            id: circleMask
            anchors.fill: parent
            radius: width / 2
            visible: false
            layer.enabled: true
            layer.smooth: true
        }
        MultiEffect {
            anchors.fill: parent
            source: flagSrc
            maskEnabled: true
            maskSource: circleMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: rf.cc ? "transparent" : Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: pal.borderColor
        }
    }
}
