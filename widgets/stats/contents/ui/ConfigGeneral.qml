import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showCpu: cpu.checked
    property alias cfg_showRam: ram.checked
    property alias cfg_showGpu: gpu.checked
    property alias cfg_showNet: net.checked
    property int cfg_interval
    property string cfg_style

    Kirigami.FormLayout {
        QQC2.CheckBox { id: cpu; Kirigami.FormData.label: "Show:"; text: "CPU" }
        QQC2.CheckBox { id: ram; text: "Memory" }
        QQC2.CheckBox { id: gpu; text: "GPU" }
        QQC2.CheckBox { id: net; text: "Network speed" }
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
            model: [{ id: "tinted", label: "Tinted" }, { id: "graphite", label: "Graphite (neutral)" }]
            textRole: "label"; valueRole: "id"
            currentIndex: cfg_style === "graphite" ? 1 : 0
            onActivated: cfg_style = currentValue
        }
    }
}
