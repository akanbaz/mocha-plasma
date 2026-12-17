import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: page
    property string cfg_railPosition
    property string cfg_provider
    property string cfg_placeInfo
    property alias cfg_forecastDays: days.value
    property alias cfg_refreshMinutes: refresh.value

    readonly property var providers: [
        { id: "bbcukmet", label: "BBC Weather (UK and worldwide)" },
        { id: "dwd", label: "Deutscher Wetterdienst (Germany)" },
        { id: "envcan", label: "Environment Canada" },
        { id: "noaa", label: "NOAA (United States)" }
    ]

    // search: the weather engine answers "<provider>|validate|<text>" with
    // "<provider>|valid|single|multiple|place|<name>|extra|<id>|place|…"
    property var results: []
    property string searching: ""
    P5Support.DataSource {
        id: weather
        engine: "weather"
        onNewData: (source, data) => {
            disconnectSource(source);
            page.searching = "";
            const f = String(data.validate || "").split("|");
            let out = [];
            if (f[1] === "valid") {
                for (let i = 3; i + 1 < f.length; i += 2) {
                    if (f[i] === "place") {
                        const extra = f[i + 2] === "extra" ? f[i + 3] : "";
                        out.push({ name: f[i + 1], extra: extra });
                        if (extra) i += 2;
                    }
                }
            }
            page.results = out;
            status.text = out.length ? "" : "No places found";
        }
    }
    function search() {
        const q = query.text.trim();
        if (!q) return;
        results = [];
        status.text = "Searching…";
        searching = cfg_provider + "|validate|" + q;
        weather.connectSource(searching);
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Kirigami.FormData.label: "Provider:"
            model: page.providers
            textRole: "label"; valueRole: "id"
            currentIndex: Math.max(0, page.providers.findIndex(p => p.id === cfg_provider))
            onActivated: { cfg_provider = currentValue; page.results = []; }
        }
        QQC2.Label {
            Kirigami.FormData.label: "Place:"
            text: cfg_placeInfo ? cfg_placeInfo.split("|")[0] : "none chosen yet"
            font.weight: Font.DemiBold
        }
        RowLayout {
            QQC2.TextField {
                id: query
                placeholderText: "Search for a town or city"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                onAccepted: page.search()
            }
            QQC2.Button { text: "Search"; icon.name: "search"; onClicked: page.search() }
        }
        QQC2.Label { id: status; visible: text !== ""; opacity: 0.75 }
        ColumnLayout {
            visible: page.results.length > 0
            spacing: 0
            Repeater {
                model: page.results
                QQC2.ItemDelegate {
                    required property var modelData
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 18
                    text: modelData.name
                    highlighted: cfg_placeInfo === modelData.name + "|" + modelData.extra
                    onClicked: { cfg_placeInfo = modelData.name + "|" + modelData.extra; page.results = []; }
                }
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox { id: days; Kirigami.FormData.label: "Forecast days:"; from: 1; to: 7 }
        QQC2.SpinBox {
            id: refresh
            Kirigami.FormData.label: "Refresh every:"
            from: 10; to: 180; stepSize: 5
            textFromValue: v => v + " min"
            valueFromText: t => parseInt(t)
        }
        QQC2.ComboBox {
            Kirigami.FormData.label: "Stack position:"
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            model: [{ id: "single", label: "On its own" }, { id: "top", label: "Top of a stack" },
                    { id: "middle", label: "Middle of a stack" }, { id: "bottom", label: "Bottom of a stack" }]
            textRole: "label"; valueRole: "id"
            currentIndex: Math.max(0, ["single", "top", "middle", "bottom"].indexOf(cfg_railPosition))
            onActivated: cfg_railPosition = currentValue
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            text: "Place Mocha desktop widgets edge to edge, one above another, and set each one's position: they join into a single glass card."
        }
    }
}
