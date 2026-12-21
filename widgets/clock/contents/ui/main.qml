/*
    Mocha Calendar: a glossy glass month calendar for the desktop, with
    today's date and the time in a slim header.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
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

    readonly property color text: pal.text
    readonly property color subtext: pal.subtext0

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property date now: new Date()
    readonly property bool showSeconds: !!Plasmoid.configuration.showSeconds

    function dayKey(d) {
        const m = d.getMonth() + 1;
        const day = d.getDate();
        return d.getFullYear() + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day;
    }
    // changes only at midnight, so the 42-cell month grid does not rebind isToday every tick
    readonly property string todayKey: dayKey(now)
    readonly property date todayDate: new Date(now.getFullYear(), now.getMonth(), now.getDate())

    // with seconds: tick on the second boundary; otherwise wake once a minute
    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        function realign() {
            const d = new Date();
            root.now = d;
            if (root.showSeconds) {
                interval = 1000 - d.getMilliseconds();
            } else {
                interval = 60000 - (d.getSeconds() * 1000 + d.getMilliseconds()) + 20;
            }
            restart();
        }
        onTriggered: realign()
        Component.onCompleted: realign()
    }
    onShowSecondsChanged: clockTimer.realign()

    readonly property string timeFormat: (Plasmoid.configuration.use24h ? "HH:mm" : "h:mm")
                                         + (root.showSeconds ? ":ss" : "")

    // ---- Google Calendar (private iCal link, see contents/code/mocha-ical) ----
    property var events: []
    property string eventsError: ""
    property int requestSeq: 0
    // pause the 15-min helper when mocha-ical reports no-link (no private or public feeds)
    property bool icalIdle: false
    readonly property bool eventsEnabled: Plasmoid.configuration.maxEvents > 0
    readonly property string calendarNote: {
        if (!root.eventsEnabled) {
            return "";
        }
        if (root.eventsError === "no-link") {
            return "Configure → Private links";
        }
        if (root.eventsError === "offline") {
            return "Calendar offline — showing cached events";
        }
        if (root.eventsError === "error") {
            return "Could not read calendar events";
        }
        return root.eventsError;
    }
    P5Support.DataSource {
        id: ical
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            try {
                const r = JSON.parse(String(data.stdout || "{}"));
                if (r.ok || r.events) {
                    root.events = r.events || [];
                    root.eventsError = r.stale ? "offline" : "";
                    root.icalIdle = false;
                } else {
                    root.events = [];
                    root.eventsError = r.error || "error";
                    // no-link means private links and public URLs are both empty
                    root.icalIdle = root.eventsError === "no-link";
                }
            } catch (e) {
                root.eventsError = "error";
                root.icalIdle = false;
            }
        }
    }
    function refreshEvents() {
        if (!root.eventsEnabled) {
            root.events = [];
            root.eventsError = "";
            root.icalIdle = false;
            return;
        }
        icalIdle = false;
        requestSeq++;
        ical.connectSource(root.codeCmd("mocha-ical") + " " + Math.max(1, Plasmoid.configuration.eventDays) + " "
                         + Plasmoid.configuration.maxEvents + " # " + requestSeq);
    }
    Component.onCompleted: refreshEvents()
    // Configure bumps linkVersion after editing links or clicking Refresh: refresh at once
    readonly property int linkVersion: Plasmoid.configuration.linkVersion
    onLinkVersionChanged: refreshEvents()
    readonly property int maxEvents: Plasmoid.configuration.maxEvents
    onMaxEventsChanged: refreshEvents()
    readonly property int eventDays: Plasmoid.configuration.eventDays
    onEventDaysChanged: refreshEvents()
    Timer {
        // 15 min while feeds exist; 30 min while idle (no-link) so a later edit still recovers
        interval: root.icalIdle ? 30 * 60 * 1000 : 15 * 60 * 1000
        running: root.eventsEnabled
        repeat: true
        onTriggered: root.refreshEvents()
    }

    // "Today 14:00", "Tue 09:30", "Today · all day"
    readonly property bool groupByDay: Plasmoid.configuration.groupByDay
    function dayText(ev) {
        const d = new Date(ev.start);
        const today = new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate());
        const day = new Date(d.getFullYear(), d.getMonth(), d.getDate());
        const diff = Math.round((day - today) / 86400000);
        return diff <= 0 ? "Today" : diff === 1 ? "Tomorrow" : Qt.formatDate(d, root.groupByDay ? "dddd d MMMM" : "ddd d");
    }
    function timeText(ev) {
        return ev.allDay ? "all day" : Qt.formatTime(new Date(ev.start), Plasmoid.configuration.use24h ? "HH:mm" : "h:mm ap");
    }
    // grouped: the day goes in a heading above that day's events, so a row shows only the time
    function whenText(ev) {
        return root.groupByDay ? timeText(ev)
             : dayText(ev) + (ev.allDay ? " · all day" : "  " + timeText(ev));
    }

    toolTipMainText: Qt.formatDate(now, "dddd d MMMM yyyy")
    toolTipSubText: Qt.formatTime(now, timeFormat)

    fullRepresentation: Item {
        id: card
        // fill the whole desktop slot so the gaps between cards stay even
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumWidth: Number.POSITIVE_INFINITY
        Layout.maximumHeight: Number.POSITIVE_INFINITY
        Layout.preferredWidth: Kirigami.Units.gridUnit * 17
        Layout.preferredHeight: col.implicitHeight + Kirigami.Units.largeSpacing * 2

        HoverHandler { id: hover }
        GlassCard { anchors.fill: parent; hovered: hover.hovered; rail: Plasmoid.configuration.railPosition }

        ColumnLayout {
            id: col
            anchors.fill: parent
            // the same side and top padding as the other sections of the card
            anchors.margins: Kirigami.Units.largeSpacing * 1.5
            anchors.leftMargin: Kirigami.Units.largeSpacing
            anchors.rightMargin: Kirigami.Units.largeSpacing
            // the day cells already have room below their numbers
            anchors.bottomMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            // one compact line: ‹ November 2026 ›  (click the month for today) ... time
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                NavButton { glyph: "‹"; onClicked: month.previousView() }
                QQC2.Label {
                    text: month.selectedMonth + " " + month.selectedYear
                    color: pal.accentColor
                    font.weight: Font.DemiBold
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: month.resetToToday() }
                }
                NavButton { glyph: "›"; onClicked: month.nextView() }
                Item { Layout.fillWidth: true }
                QQC2.Label {
                    text: Qt.formatTime(root.now, root.timeFormat)
                    color: root.subtext
                    font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                    font.features: { "tnum": 1 }
                    Layout.rightMargin: Kirigami.Units.largeSpacing   // ends where the other sections' text ends
                }
            }

            // our own month grid (KDE's draws today in the system highlight colour,
            // which a widget can't change): today follows the accent
            MonthGrid {
                id: month
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Kirigami.Units.gridUnit * 6
                today: root.todayDate
                todayKey: root.todayKey
            }

            // ---- upcoming events from your calendars ----
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: root.text
                opacity: 0.10
                visible: upcoming.visible
            }
            ColumnLayout {
                id: upcoming
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing
                spacing: 2
                visible: root.events.length > 0 || root.calendarNote !== ""
                QQC2.Label {
                    visible: root.calendarNote !== ""
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: root.calendarNote
                    color: root.eventsError === "no-link" ? root.subtext : pal.peach
                    opacity: root.eventsError === "no-link" ? 0.7 : 0.9
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.eventsError === "no-link"
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const a = Plasmoid.internalAction("configure");
                            if (a) {
                                a.trigger();
                            } else {
                                root.refreshEvents();
                            }
                        }
                    }
                }
                Repeater {
                    model: root.events
                    delegate: ColumnLayout {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 2
                        QQC2.Label {   // day heading, when grouping by day
                            visible: root.groupByDay
                                     && (index === 0 || root.dayText(root.events[index - 1]) !== root.dayText(modelData))
                            Layout.topMargin: index === 0 ? 0 : Kirigami.Units.smallSpacing
                            text: root.dayText(modelData)
                            color: pal.accentColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.weight: Font.DemiBold
                        }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        Rectangle {
                            Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3
                            color: pal.accentColor
                        }
                        QQC2.Label {
                            text: root.whenText(modelData)
                            color: root.subtext
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.features: { "tnum": 1 }
                        }
                        QQC2.Label {
                            Layout.fillWidth: true
                            text: modelData.title
                            color: root.text
                            font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                            elide: Text.ElideRight
                        }
                    }
                    }
                }
            }
        }
    }

    component NavButton: QQC2.AbstractButton {
        id: nb
        property string glyph
        implicitWidth: Kirigami.Units.gridUnit * 1.2
        implicitHeight: implicitWidth
        background: Rectangle { radius: width / 2; color: Qt.rgba(1, 1, 1, nb.hovered ? 0.12 : 0) }
        contentItem: QQC2.Label {
            text: nb.glyph
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.text
            font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1
        }
    }
}
