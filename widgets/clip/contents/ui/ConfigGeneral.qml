import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_popupWidth: w.value
    property alias cfg_popupHeight: h.value

    Kirigami.FormLayout {
        QQC2.SpinBox { id: w; Kirigami.FormData.label: "Popup width (grid units):"; from: 16; to: 48 }
        QQC2.SpinBox { id: h; Kirigami.FormData.label: "Popup height (grid units):"; from: 12; to: 48 }
        QQC2.Label {
            text: "Grid units (1 unit ≈ 18 px)."
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
        QQC2.Label {
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            text: "Pasting into the previous app needs ydotool, ydotoold, and write access to /dev/uinput:\nsystemctl --user enable --now ydotool.service"
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
    }
}
