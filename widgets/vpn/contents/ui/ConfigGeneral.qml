import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showWhenOff: showWhenOff.checked
    property alias cfg_showFlag: showFlag.checked
    property int cfg_interval

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showWhenOff; Kirigami.FormData.label: "Pill:"; text: "Show \"VPN off\" when disconnected" }
        QQC2.CheckBox { id: showFlag; text: "Show the country flag" }
        QQC2.SpinBox {
            Kirigami.FormData.label: "Check every:"
            from: 2; to: 120
            value: Math.round(cfg_interval / 1000)
            onValueModified: cfg_interval = value * 1000
            textFromValue: v => v + " s"
            valueFromText: t => parseInt(t)
        }
        QQC2.Label {
            Kirigami.FormData.label: ""
            text: "Lists the WireGuard and VPN connections saved in NetworkManager."
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
    }
}
