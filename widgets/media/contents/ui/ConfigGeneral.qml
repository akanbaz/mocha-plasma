import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_maxTitleWidth: maxTitleWidth.value
    property alias cfg_spinArt: spinArt.checked
    property string cfg_style

    Kirigami.FormLayout {
        QQC2.ComboBox {
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Kirigami.FormData.label: "Pill style:"
            model: [{ id: "tinted", label: "Tinted by the album art" }, { id: "graphite", label: "Graphite (neutral)" }]
            textRole: "label"; valueRole: "id"
            currentIndex: cfg_style === "graphite" ? 1 : 0
            onActivated: cfg_style = currentValue
        }
        QQC2.SpinBox {
            id: maxTitleWidth
            Kirigami.FormData.label: "Title width (grid units):"
            from: 6; to: 30
        }
        QQC2.Label {
            Kirigami.FormData.label: ""
            text: "1 unit ≈ 18 px"
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
        QQC2.CheckBox { id: spinArt; text: "Spin the album art while playing" }
    }
}
