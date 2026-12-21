import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: page
    property string cfg_railPosition
    property alias cfg_use24h: use24h.checked
    property alias cfg_showSeconds: showSeconds.checked
    property alias cfg_maxEvents: maxEvents.value
    property alias cfg_eventDays: eventDays.value
    property alias cfg_groupByDay: groupByDay.checked
    property int cfg_linkVersion

    readonly property bool inPanel: {
        try {
            const ff = plasmoid.formFactor;
            return ff === PlasmaCore.Types.Horizontal || ff === PlasmaCore.Types.Vertical;
        } catch (e) {
            return false;
        }
    }

    // create the private calendar file (readable only by you) and open it in a text editor
    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    // after editing links: the widget re-reads them when you press Apply or OK
    function bumpLinks() {
        cfg_linkVersion = (cfg_linkVersion || 0) + 1;
    }
    // the Refresh button: write straight to the widget's settings so it re-reads at once,
    // and keep cfg_ equal so Apply has nothing left to change
    function refreshNow() {
        const next = (cfg_linkVersion || 0) + 1;
        cfg_linkVersion = next;
        try {
            plasmoid.configuration.linkVersion = next;
        } catch (e) {
            // no direct access: the bump above applies on Apply/OK
        }
    }
    function editFeeds(file) {
        exec.connectSource("d=\"$HOME/.config/mocha-calendar\"; mkdir -p \"$d\" && chmod 700 \"$d\" && touch \"$d/" + file
                           + "\" && chmod 600 \"$d/" + file + "\" && xdg-open \"$d/" + file + "\" # " + Date.now());
        bumpLinks();
    }

    Kirigami.FormLayout {
        QQC2.CheckBox { id: use24h; Kirigami.FormData.label: "Time:"; text: "24-hour clock" }
        QQC2.CheckBox { id: showSeconds; text: "Show seconds" }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: maxEvents
            Kirigami.FormData.label: "Upcoming events shown:"
            from: 0; to: 12
        }
        QQC2.SpinBox {
            id: eventDays
            Kirigami.FormData.label: "Look ahead:"
            enabled: maxEvents.value > 0
            from: 1; to: 60
            textFromValue: v => v === 1 ? "1 day" : v + " days"
            valueFromText: t => parseInt(t) || 14
        }
        QQC2.CheckBox {
            id: groupByDay
            enabled: maxEvents.value > 0
            text: "Group events by day (Today, Tomorrow, …)"
        }
        RowLayout {
            Kirigami.FormData.label: "Calendars:"
            QQC2.Button { text: "Private links…"; icon.name: "document-edit"; onClicked: editFeeds("ical-url") }
            QQC2.Button { text: "Public calendars…"; icon.name: "document-edit"; onClicked: editFeeds("public-feeds") }
            QQC2.Button {
                text: "Refresh events now"
                icon.name: "view-refresh"
                enabled: maxEvents.value > 0
                onClicked: page.refreshNow()
            }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: "Private links: one secret iCal address per line (Google Calendar → Settings → your calendar → "
                + "\"Secret address in iCal format\"; Nextcloud and Outlook have the same). The file stays on this "
                + "computer and only you can read it.\n\nPublic calendars: one per line as Name|#colour|https://….ics\n\n"
                + "Needs python-icalendar and python-recurring-ical-events."
        }
        QQC2.ComboBox {
            visible: !page.inPanel
            Kirigami.FormData.label: "Stack position:"
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            model: [{ id: "single", label: "On its own" }, { id: "top", label: "Top of a stack" },
                    { id: "middle", label: "Middle of a stack" }, { id: "bottom", label: "Bottom of a stack" }]
            textRole: "label"; valueRole: "id"
            currentIndex: Math.max(0, ["single", "top", "middle", "bottom"].indexOf(cfg_railPosition))
            onActivated: cfg_railPosition = currentValue
        }
        QQC2.Label {
            visible: !page.inPanel
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            text: "Place Mocha desktop widgets edge to edge, one above another, and set each one's position: they join into a single glass card."
        }
    }
}
