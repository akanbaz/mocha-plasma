/*
    Mocha Stats: CPU / RAM / GPU / network pills for the panel, or a card of meters on the desktop.
    Values use JetBrainsMono Nerd Font and fixed-width padding, so the
    pills never change width as the numbers change.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root

    // Catppuccin colours: flavour and accent come from the widget's Appearance settings
    MochaPalette {
        id: pal
        flavour: Plasmoid.configuration.flavour
        accent: Plasmoid.configuration.accent
    }

    // Catppuccin Mocha
    readonly property color mauve: pal.mauve
    readonly property color blue: pal.blue
    readonly property color teal: pal.teal
    readonly property color subtext: pal.subtext0
    readonly property color text: pal.text
    readonly property string mono: "JetBrainsMono Nerd Font"

    preferredRepresentation: fullRepresentation
    // on the desktop the stats are a card (2 × 2 meters); in a panel they stay pills
    readonly property bool onDesktop: Plasmoid.formFactor === PlasmaCore.Types.Planar
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    Sensors.Sensor { id: cpu;     sensorId: "cpu/all/usage";               updateRateLimit: Plasmoid.configuration.interval }
    Sensors.Sensor { id: cpuTemp; sensorId: "cpu/all/averageTemperature";  updateRateLimit: 3000 }
    Sensors.Sensor { id: ram;     sensorId: "memory/physical/usedPercent"; updateRateLimit: Plasmoid.configuration.interval }
    Sensors.Sensor { id: ramUsed; sensorId: "memory/physical/used";        updateRateLimit: 3000 }
    Sensors.Sensor { id: ramTot;  sensorId: "memory/physical/total";       updateRateLimit: 10000 }
    Sensors.Sensor { id: gpu;     sensorId: "gpu/gpu" + Plasmoid.configuration.gpuIndex + "/usage";              updateRateLimit: Plasmoid.configuration.interval }
    Sensors.Sensor { id: gpuName; sensorId: "gpu/gpu" + Plasmoid.configuration.gpuIndex + "/name";               updateRateLimit: 60000 }
    Sensors.Sensor { id: down;    sensorId: "network/all/download";        updateRateLimit: Plasmoid.configuration.interval }
    Sensors.Sensor { id: up;      sensorId: "network/all/upload";          updateRateLimit: Plasmoid.configuration.interval }

    function num(v) {
        const n = Number(v);
        return isFinite(n) ? n : NaN;
    }
    // "  7%", " 42%", "100%"
    function pct(v) {
        const n = num(v);
        return isNaN(n) ? " --%" : (Math.round(n) + "%").padStart(4, " ");
    }
    // bytes/s -> fixed 4-char width: "  0B", "512K", "1.2M", " 85M"
    function rate(v) {
        let n = num(v);
        if (isNaN(n) || n < 0) {
            return "  --";
        }
        const units = ["B", "K", "M", "G"];
        let i = 0;
        while (n >= 1000 && i < units.length - 1) {
            n /= 1024;
            i++;
        }
        const s = (i > 0 && n < 9.95) ? n.toFixed(1) : Math.round(n).toString();
        return (s + units[i]).padStart(4, " ");
    }

    toolTipMainText: "System"
    toolTipSubText: [
        "CPU  " + cpu.formattedValue + (cpuTemp.formattedValue ? "  ·  " + cpuTemp.formattedValue : ""),
        "RAM  " + ramUsed.formattedValue + " / " + ramTot.formattedValue,
        "GPU  " + gpu.formattedValue + (gpuName.value ? "  ·  " + gpuName.value : ""),
        "Net  ↓ " + down.formattedValue + "   ↑ " + up.formattedValue,
        "",
        "Click to open System Monitor"
    ].join("\n")

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
    }

    fullRepresentation: MouseArea {
        id: area
        // "compact" panel style: CPU over memory as two small meters, for a slim panel
        readonly property bool compact: !root.onDesktop && Plasmoid.configuration.style === "compact"
        readonly property real panelWidth: compact ? micro.implicitWidth + Kirigami.Units.smallSpacing * 2 : pills.implicitWidth
        Layout.preferredWidth: root.onDesktop ? Kirigami.Units.gridUnit * 17 : panelWidth
        Layout.minimumWidth: root.onDesktop ? Kirigami.Units.gridUnit * 13 : panelWidth
        // the same padding above and below the meters as every other section of the card
        // (half a grid cell less, so Plasma's snap lands on the nearest cell; see Weather)
        Layout.preferredHeight: root.onDesktop ? meters.implicitHeight + Kirigami.Units.largeSpacing * 3 - Kirigami.Units.iconSizes.small / 2 : -1
        Layout.minimumHeight: root.onDesktop ? meters.implicitHeight + Kirigami.Units.largeSpacing * 3 - Kirigami.Units.iconSizes.small / 2 : -1
        Layout.fillHeight: true
        Layout.fillWidth: root.onDesktop
        Layout.maximumWidth: root.onDesktop ? Number.POSITIVE_INFINITY : -1
        Layout.maximumHeight: root.onDesktop ? Number.POSITIVE_INFINITY : -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: runner.connectSource("plasma-systemmonitor # " + Date.now())

        // ---- desktop: a glass card of four meters ----
        GlassCard {
            anchors.fill: parent
            visible: root.onDesktop
            hovered: area.containsMouse
            rail: Plasmoid.configuration.railPosition
        }
        GridLayout {
            id: meters
            visible: root.onDesktop
            // natural height, centred, so the space above and below the meters stays even
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            // the labels carry a little room above their letters, the bars none below: even it out
            anchors.verticalCenterOffset: -Math.round(Kirigami.Units.smallSpacing / 2)
            // lines up with the Calendar's and Weather's first letters
            anchors.leftMargin: Kirigami.Units.largeSpacing * 2
            anchors.rightMargin: Kirigami.Units.largeSpacing * 2
            columns: 2
            rowSpacing: Kirigami.Units.largeSpacing * 1.75
            columnSpacing: Kirigami.Units.largeSpacing * 2.5
            Meter { glyph: ""; label: "CPU"; accent: root.mauve; percent: root.num(cpu.value) }
            Meter { glyph: "\u{efc5}"; label: "RAM"; accent: root.blue; percent: root.num(ram.value) }
            Meter { glyph: "\u{f08ae}"; label: "GPU"; accent: root.teal; percent: root.num(gpu.value) }
            Meter { glyph: "\u{f06f3}"; label: "NET"; accent: root.subtext; percent: NaN
                    fraction: root.activity(down.value, up.value)
                    value: "↓" + root.rate(down.value).trim() + "  ↑" + root.rate(up.value).trim() }
        }

        // ---- panel, "compact" style: CPU over memory, each a mini bar and a value ----
        Column {
            id: micro
            visible: area.compact
            anchors.centerIn: parent
            spacing: 1
            MicroRow { glyph: "\u{f4bc}"; accent: root.mauve; percent: root.num(cpu.value) }
            MicroRow { glyph: "\u{efc5}"; accent: root.blue; percent: root.num(ram.value) }
        }

        RowLayout {
            id: pills
            visible: !root.onDesktop && !area.compact
            anchors.verticalCenter: parent.verticalCenter
            spacing: Kirigami.Units.smallSpacing

            Pill { glyph: "";     accent: root.mauve;   value: root.pct(cpu.value); visible: Plasmoid.configuration.showCpu }
            Pill { glyph: "\u{efc5}";  accent: root.blue;    value: root.pct(ram.value); visible: Plasmoid.configuration.showRam }
            Pill {
                glyph: "\u{f08ae}"
                accent: root.teal
                value: root.pct(gpu.value)
                visible: Plasmoid.configuration.showGpu && !isNaN(root.num(gpu.value))
            }
            Pill {
                visible: Plasmoid.configuration.showNet
                glyph: "\u{f06f3}"
                accent: root.subtext
                value: "↓" + root.rate(down.value) + " ↑" + root.rate(up.value)
            }
        }
    }

    // one desktop meter: glyph + label on the left, value on the right, thin bar underneath
    // network activity as 0..1 on a log scale in KB/s: 25 KB/s is about a quarter, 1 MB/s
    // over half, 100 MB/s fills the bar
    function activity(d, u) {
        const b = Math.max(0, num(d) || 0) + Math.max(0, num(u) || 0);
        return Math.min(1, Math.log10(1 + b / 1000) / 5);
    }

    component Meter: ColumnLayout {
        id: meter
        property string glyph
        property string label
        property color accent
        property real percent: NaN
        property string value: isNaN(percent) ? "--" : Math.round(percent) + "%"
        property real fraction: isNaN(percent) ? 0 : percent / 100
        Layout.fillWidth: true
        spacing: Math.round(Kirigami.Units.smallSpacing * 0.75)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.ceil(Kirigami.Units.gridUnit * 1.15)
            spacing: Kirigami.Units.smallSpacing * 1.5
            Text { text: meter.glyph; color: meter.accent; font.family: root.mono; font.pointSize: Kirigami.Theme.defaultFont.pointSize }
            Text { text: meter.label; color: root.subtext; font.pointSize: Kirigami.Theme.smallFont.pointSize; font.weight: Font.DemiBold; font.letterSpacing: 0.6 }
            Item { Layout.fillWidth: true }
            Text {
                text: meter.value
                color: root.text
                font.pointSize: meter.label === "NET" ? Kirigami.Theme.smallFont.pointSize + 0.5 : Kirigami.Theme.defaultFont.pointSize + 1
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
        Rectangle {   // bar track; every meter has one, so the rows line up
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.08)
            Rectangle {
                height: parent.height
                radius: 2
                width: parent.width * Math.max(0, Math.min(1, meter.fraction))
                color: meter.accent
                Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
        }
    }

    // one line of the compact panel meters: glyph, a short bar, the value
    component MicroRow: Row {
        id: mr
        property string glyph
        property color accent
        property real percent: NaN
        spacing: Kirigami.Units.smallSpacing
        Text {
            text: mr.glyph
            color: Qt.rgba(mr.accent.r, mr.accent.g, mr.accent.b, 0.9)
            font.family: root.mono
            font.pixelSize: 10
            anchors.verticalCenter: parent.verticalCenter
        }
        Rectangle {   // track
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(Kirigami.Units.gridUnit * 1.1)
            height: 3
            radius: 1.5
            color: Qt.rgba(1, 1, 1, 0.10)
            Rectangle {
                height: parent.height
                radius: 1.5
                width: parent.width * (isNaN(mr.percent) ? 0 : Math.max(0, Math.min(1, mr.percent / 100)))
                color: mr.accent
                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            id: v
            // room for "99%", right-aligned so the two lines' % signs line up; grows only at 100%
            width: Math.max(fit.width, implicitWidth)
            horizontalAlignment: Text.AlignRight
            anchors.verticalCenter: parent.verticalCenter
            text: isNaN(mr.percent) ? "--%" : Math.round(mr.percent) + "%"
            color: root.text
            font.family: root.mono
            font.pixelSize: 10
            font.features: { "tnum": 1 }
            TextMetrics { id: fit; font: v.font; text: "00%" }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string glyph
        property color accent
        property string value

        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.25)
        implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
        radius: height / 2
        // "graphite" (Mocha Islands panel theme): neutral glass; "tinted": each pill's accent
        readonly property bool graphite: Plasmoid.configuration.style === "graphite"
        color: graphite ? Qt.rgba(1, 1, 1, area.containsMouse ? 0.11 : 0.06)
                        : Qt.rgba(accent.r, accent.g, accent.b, area.containsMouse ? 0.20 : 0.12)
        border.width: 1
        border.color: graphite ? Qt.rgba(1, 1, 1, pal.borderAlpha) : Qt.rgba(accent.r, accent.g, accent.b, 0.28)
        Behavior on color { ColorAnimation { duration: 150 } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Math.round(Kirigami.Units.smallSpacing * 1.5)

            Text {
                text: pill.glyph
                color: pill.graphite ? root.subtext : pill.accent
                font.family: root.mono
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: pill.value
                color: root.text
                font.family: root.mono
                font.pointSize: Kirigami.Theme.smallFont.pointSize + 0.5
                font.features: { "tnum": 1 }
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
