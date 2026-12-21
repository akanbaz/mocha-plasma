/*
    MonthGrid: a plain month calendar (weekday names + 6 weeks) in the widget's colours.
    Today gets an accent-tinted square; days of the next/previous month are dimmed.
    Same API the widget used from KDE's MonthView: previousView(), nextView(),
    resetToToday(), selectedMonth (name), selectedYear.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: grid
    property date today: new Date()
    property string todayKey: ""
    property int shownYear: today.getFullYear()
    property int shownMonth: today.getMonth()      // 0-11
    readonly property string selectedMonth: Qt.locale().standaloneMonthName(shownMonth, Locale.LongFormat)
    readonly property int selectedYear: shownYear
    readonly property int firstDay: Qt.locale().firstDayOfWeek   // 0 = Sunday … 6, Qt.locale() style

    function previousView() { if (shownMonth === 0) { shownMonth = 11; shownYear--; } else shownMonth--; }
    function nextView() { if (shownMonth === 11) { shownMonth = 0; shownYear++; } else shownMonth++; }
    function resetToToday() { shownYear = today.getFullYear(); shownMonth = today.getMonth(); }

    // the 42 dates shown, starting on the locale's first weekday
    readonly property var days: {
        const first = new Date(shownYear, shownMonth, 1);
        const lead = (first.getDay() - firstDay + 7) % 7;
        let out = [];
        for (let i = 0; i < 42; i++) {
            out.push(new Date(shownYear, shownMonth, 1 - lead + i));
        }
        return out;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        // weekday names
        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            Repeater {
                model: 7
                Text {
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName((grid.firstDay + index) % 7, Locale.ShortFormat)
                    color: root.subtext
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.DemiBold
                }
            }
        }
        // the weeks
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rowSpacing: 0
            columnSpacing: 0
            Repeater {
                model: grid.days
                Item {
                    id: cell
                    required property var modelData
                    readonly property bool inMonth: modelData.getMonth() === grid.shownMonth
                    readonly property bool isToday: {
                        if (grid.todayKey) {
                            const m = modelData.getMonth() + 1;
                            const d = modelData.getDate();
                            return (modelData.getFullYear() + "-" + (m < 10 ? "0" : "") + m
                                    + "-" + (d < 10 ? "0" : "") + d) === grid.todayKey;
                        }
                        return modelData.getFullYear() === grid.today.getFullYear()
                               && modelData.getMonth() === grid.today.getMonth()
                               && modelData.getDate() === grid.today.getDate();
                    }
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    Rectangle {   // today
                        visible: cell.isToday
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) - 4
                        height: width
                        radius: Math.max(4, pal.windowRadius / 2)
                        color: pal.alpha(pal.accentColor, 0.22)
                        border.width: 1
                        border.color: pal.alpha(pal.accentColor, 0.75)
                    }
                    Text {
                        anchors.centerIn: parent
                        text: cell.modelData.getDate()
                        color: cell.isToday ? pal.text : root.text
                        opacity: cell.inMonth ? 1 : 0.4
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1   // KDE's grid drew ~1.08x
                        font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }
    }
}
