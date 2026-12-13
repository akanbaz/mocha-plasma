import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    property alias cfg_use24h: use24h.checked
    property alias cfg_showSeconds: showSeconds.checked
    property alias cfg_maxEvents: maxEvents.value

    // create the private calendar file (readable only by you) and open it in a text editor
    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => disconnectSource(source)
    }
    function editFeeds(file) {
        exec.connectSource("d=\"$HOME/.config/mocha-calendar\"; mkdir -p \"$d\" && chmod 700 \"$d\" && touch \"$d/" + file
                           + "\" && chmod 600 \"$d/" + file + "\" && xdg-open \"$d/" + file + "\" # " + Date.now());
    }

    Kirigami.FormLayout {
        QQC2.CheckBox { id: use24h; Kirigami.FormData.label: "Time:"; text: "24-hour clock" }
        QQC2.CheckBox { id: showSeconds; text: "Show seconds" }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: maxEvents
            Kirigami.FormData.label: "Upcoming events shown:"
            from: 0; to: 8
        }
        RowLayout {
            Kirigami.FormData.label: "Calendars:"
            QQC2.Button { text: "Private links…"; icon.name: "document-edit"; onClicked: editFeeds("ical-url") }
            QQC2.Button { text: "Public calendars…"; icon.name: "document-edit"; onClicked: editFeeds("public-feeds") }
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
    }
}
