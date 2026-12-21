import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.core as PlasmaCore

KCM.SimpleKCM {
    id: page
    property string cfg_railPosition
    property alias cfg_showCpu: cpu.checked
    property alias cfg_showRam: ram.checked
    property alias cfg_showGpu: gpu.checked
    property alias cfg_showNet: net.checked
    property int cfg_interval
    property string cfg_style
    property alias cfg_gpuIndex: gpuIndex.value

    readonly property bool inPanel: {
        try {
            const ff = plasmoid.formFactor;
            return ff === PlasmaCore.Types.Horizontal || ff === PlasmaCore.Types.Vertical;
        } catch (e) {
            return false;
        }
    }

    Kirigami.FormLayout {
        QQC2.CheckBox { id: cpu; Kirigami.FormData.label: "Show:"; text: "CPU" }
        QQC2.CheckBox { id: ram; text: "Memory" }
        QQC2.CheckBox { id: gpu; text: "GPU" }
        QQC2.CheckBox { id: net; text: "Network speed" }
        QQC2.SpinBox {
            id: gpuIndex
            Kirigami.FormData.label: "GPU:"
            enabled: gpu.checked
            from: 0; to: 7
            textFromValue: v => "GPU " + (v + 1)
            valueFromText: t => Math.max(0, parseInt(t.replace(/\D/g, "")) - 1)
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.text: "For computers with more than one graphics card. GPU 1 is the first one System Monitor lists."
        }
        QQC2.SpinBox {
            Kirigami.FormData.label: "Update every:"
            from: 5; to: 100; stepSize: 5   // tenths of a second
            value: Math.round(cfg_interval / 100)
            onValueModified: cfg_interval = value * 100
            textFromValue: v => (v / 10).toFixed(1) + " s"
            valueFromText: t => Math.round(parseFloat(t) * 10)
        }
        QQC2.ComboBox {
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Kirigami.FormData.label: "Pill style:"
            model: [{ id: "tinted", label: "Tinted" }, { id: "graphite", label: "Graphite (neutral)" },
                    { id: "compact", label: "Compact meters (CPU and memory)" }]
            textRole: "label"; valueRole: "id"
            currentIndex: Math.max(0, ["tinted", "graphite", "compact"].indexOf(cfg_style))
            onActivated: cfg_style = currentValue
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
