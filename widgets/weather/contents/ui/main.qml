/*
    Mocha Weather: a Catppuccin Mocha weather card for the desktop.
    Data comes from Plasma's own weather engine (the same sources and
    location as Plasma's weather widget), refreshed every 30 minutes.
*/
import QtQuick
import QtQuick.Layouts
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

    // Catppuccin Mocha
    readonly property color text: pal.text
    readonly property color subtext: pal.subtext0
    readonly property color overlay: pal.overlay1
    readonly property color peach: pal.peach
    readonly property color blue: pal.blue
    readonly property color sky: pal.sky
    readonly property string mono: "JetBrainsMono Nerd Font"   // icon glyphs only; text uses the system font
    readonly property real pad: Kirigami.Units.largeSpacing * 1.5    // section padding, as in Stats

    // the card draws its own glossy glass (below), so no Plasma frame
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    // no place chosen yet (a fresh install): ask for one instead of loading
    readonly property bool hasPlace: Plasmoid.configuration.placeInfo !== ""
    readonly property string source: Plasmoid.configuration.provider + "|weather|" + Plasmoid.configuration.placeInfo
    property var data: ({})
    readonly property bool ready: data.Temperature !== undefined || data["Short Forecast Day 0"] !== undefined

    P5Support.DataSource {
        id: weather
        engine: "weather"
        connectedSources: root.hasPlace ? [root.source] : []
        interval: Math.max(5, Plasmoid.configuration.refreshMinutes) * 60 * 1000
        onNewData: (src, d) => { if (src === root.source) root.data = d; }
    }

    // "Tue|weather-clouds|light cloud|6|1|9" -> { day, icon, cond, high, low, rain }
    function forecast(i) {
        const raw = data["Short Forecast Day " + i];
        if (!raw) return null;
        const f = String(raw).split("|");
        return { day: f[0], icon: f[1], cond: f[2], high: f[3], low: f[4], rain: f[5] };
    }
    function cap(s) { s = String(s || ""); return s.charAt(0).toUpperCase() + s.slice(1); }
    function temp(v) {
        if (v === undefined || v === "" || v === "N/A" || isNaN(Number(v))) return "–";
        return Math.round(Number(v)) + "°";
    }

    readonly property var today: forecast(0)
    readonly property string icon: (data["Condition Icon"] && data["Condition Icon"] !== "weather-none-available")
                                   ? data["Condition Icon"] : (today ? today.icon : "weather-none-available")
    readonly property string condition: cap(data["Current Conditions"] || (today ? today.cond : ""))
    readonly property string place: String(data.Place || Plasmoid.configuration.placeInfo.split("|")[0]).split(",")[0]

    toolTipMainText: !hasPlace ? "Weather: no place chosen" : ready ? place + "  " + temp(data.Temperature) + "  " + condition : "Weather"
    toolTipSubText: ready ? (data.Credit || "") + (data["Observation Period"] ? "\nObserved " + data["Observation Period"] : "") + "\nClick for the full forecast" : ""

    fullRepresentation: MouseArea {
        id: card
        // fill the whole desktop slot so the gaps between cards stay even
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumWidth: Number.POSITIVE_INFINITY
        Layout.maximumHeight: Number.POSITIVE_INFINITY
        Layout.preferredWidth: Kirigami.Units.gridUnit * 17
        // the same padding above and below the content as every other section of the card
        // (Plasma snaps desktop widgets to a grid of small-icon cells and grows them to their
        // minimum: half a cell less lets it snap to the nearest cell, not always the next one up)
        Layout.preferredHeight: col.implicitHeight + root.pad * 2 - Kirigami.Units.iconSizes.small / 2
        Layout.minimumHeight: Plasmoid.formFactor === PlasmaCore.Types.Planar ? col.implicitHeight + root.pad * 2 - Kirigami.Units.iconSizes.small / 2 : -1
        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        hoverEnabled: true
        cursorShape: root.data["Credit Url"] ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!root.hasPlace) Plasmoid.internalAction("configure").trigger();
            else if (root.data["Credit Url"]) Qt.openUrlExternally(root.data["Credit Url"]);
        }

        GlassCard { anchors.fill: parent; hovered: card.containsMouse; rail: Plasmoid.configuration.railPosition }

        ColumnLayout {
            id: col
            // natural height, centred: the space above and below stays even at any widget height
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.largeSpacing * 2    // as Stats
            anchors.rightMargin: Kirigami.Units.largeSpacing * 2
            // the line between now and the forecast gets the same room as the lines between sections
            spacing: root.pad

            // ---- now ----
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.large
                    Layout.preferredHeight: Layout.preferredWidth
                    source: root.icon
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QQC2.Label {
                        text: root.ready ? root.temp(root.data.Temperature) : "…"
                        color: root.text
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2.2
                        font.weight: Font.Light
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: root.ready ? root.condition : root.hasPlace ? "Loading weather…" : "Click to choose a place"
                        color: root.text
                        font.weight: Font.DemiBold
                        font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                        elide: Text.ElideRight
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        // hidden, not removed, until the weather arrives: the card keeps its height
                        opacity: root.ready ? 1 : 0
                        textFormat: Text.StyledText
                        text: root.place
                              + (root.today ? "  ·  <font color='" + root.peach + "'>↑" + root.temp(root.today.high) + "</font>"
                                             + " <font color='" + root.blue + "'>↓" + root.temp(root.today.low) + "</font>" : "")
                              + (root.data.Humidity !== undefined ? "  ·  " + root.data.Humidity + "%" : "")
                        color: root.subtext
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        elide: Text.ElideRight
                    }
                }
            }

            // ---- forecast ----
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: root.text
                opacity: 0.08
                visible: Plasmoid.configuration.forecastDays > 0
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                uniformCellSizes: true      // every day column gets the same width
                Repeater {
                    id: days
                    // blank columns while loading, so the card is already its full height and
                    // doesn't grow out of a stack when the forecast arrives
                    model: !root.ready ? Plasmoid.configuration.forecastDays : Math.min(Plasmoid.configuration.forecastDays,
                                                 Math.max(0, Number(root.data["Total Weather Days"] || 0) - 1))
                    delegate: ColumnLayout {
                        required property int index
                        readonly property var f: root.forecast(index + 1)
                        Layout.fillWidth: true
                        // a column may not otherwise grow past its widest label, which
                        // would stop the row from spanning the card
                        Layout.maximumWidth: Number.POSITIVE_INFINITY
                        spacing: 2
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: f ? f.day : ""
                            color: root.subtext
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.weight: Font.DemiBold
                        }
                        Kirigami.Icon {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Layout.preferredWidth
                            source: f ? f.icon : ""
                            QQC2.ToolTip.text: f ? root.cap(f.cond) : ""
                            QQC2.ToolTip.visible: tipArea.containsMouse
                            MouseArea { id: tipArea; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                        }
                        // high above low, so neighbouring days never run together
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: f ? root.temp(f.high) : ""
                            color: root.peach
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.features: { "tnum": 1 }
                        }
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: f ? root.temp(f.low) : ""
                            color: root.blue
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.features: { "tnum": 1 }
                            opacity: 0.9
                        }
                        // chance of rain: the drop is a Nerd Font glyph, the number the system font;
                        // kept (invisible) below 20% so every column has the same height
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 2
                            opacity: f && Number(f.rain) >= 20 ? 1 : 0
                            QQC2.Label {
                                text: "\u{f058c}"
                                color: root.sky
                                font.family: root.mono
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                            }
                            QQC2.Label {
                                text: f ? f.rain + "%" : ""
                                color: root.sky
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
            }
        }
    }
}
