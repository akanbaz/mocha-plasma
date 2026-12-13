/*
    Mocha Weather: a Catppuccin Mocha weather card for the desktop.
    Data comes from Plasma's own weather engine (the same sources and
    location as Plasma's weather widget), refreshed every 30 minutes.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Catppuccin colours: flavour and accent come from the widget\'s Appearance settings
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
    readonly property string mono: "JetBrainsMono Nerd Font"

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
        Layout.preferredHeight: col.implicitHeight + Kirigami.Units.largeSpacing * 2
        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        hoverEnabled: true
        cursorShape: root.data["Credit Url"] ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!root.hasPlace) Plasmoid.internalAction("configure").trigger();
            else if (root.data["Credit Url"]) Qt.openUrlExternally(root.data["Credit Url"]);
        }

        // ---- glossy glass: faint Mocha tint, light rim, soft shadow ----
        Kirigami.ShadowedRectangle {
            id: glass
            anchors.fill: parent
            radius: Kirigami.Units.cornerRadius * 4
            color: pal.glass(card.containsMouse ? 0.48 : 0.40)   // Mocha base, very light
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)
            shadow.size: Kirigami.Units.gridUnit * 1.2
            shadow.color: Qt.rgba(0, 0, 0, 0.22)
            shadow.yOffset: 3
            Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
        }
        // gloss: a sheen across the top half that fades out
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: parent.height * 0.55
            radius: glass.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        ColumnLayout {
            id: col
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowBlur: 0.8
                shadowColor: Qt.rgba(0, 0, 0, 0.75)
                shadowVerticalOffset: 1
                shadowHorizontalOffset: 0
            }
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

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
                        visible: root.ready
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
                visible: days.count > 0
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                uniformCellSizes: true      // every day column gets the same width
                Repeater {
                    id: days
                    model: root.ready ? Math.min(Plasmoid.configuration.forecastDays,
                                                 Math.max(0, Number(root.data["Total Weather Days"] || 0) - 1)) : 0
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
                            font.pointSize: Kirigami.Theme.smallFont.pointSize - 0.5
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
                            font.family: root.mono
                            font.pointSize: Kirigami.Theme.smallFont.pointSize - 0.5
                        }
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: f ? root.temp(f.low) : ""
                            color: root.blue
                            font.family: root.mono
                            font.pointSize: Kirigami.Theme.smallFont.pointSize - 0.5
                            opacity: 0.9
                        }
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: f && Number(f.rain) >= 20 ? "\u{f058c} " + f.rain + "%" : " "
                            color: root.sky
                            font.family: root.mono
                            font.pointSize: Kirigami.Theme.smallFont.pointSize - 0.5
                        }
                    }
                }
            }
        }
    }
}
