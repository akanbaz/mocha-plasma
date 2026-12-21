import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import QtQuick.Layouts
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showWhenOff: showWhenOff.checked
    property alias cfg_showFlag: showFlag.checked
    property int cfg_interval
    property alias cfg_checkExit: checkExit.checked
    property alias cfg_flat: flat.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showWhenOff; Kirigami.FormData.label: "Pill:"; text: "Show \"VPN off\" when disconnected" }
        QQC2.CheckBox { id: showFlag; text: "Show the country flag" }
        QQC2.CheckBox { id: flat; text: "No pill background while off (for a Mocha Well group)" }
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
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            text: "When Plasma NetworkManagement is active, changes update immediately and this interval is only a slow fallback."
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
        QQC2.CheckBox {
            id: checkExit
            Kirigami.FormData.label: "Country:"
            text: "Check where traffic really exits, online"
        }
        QQC2.Label {
            Kirigami.FormData.label: ""
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            text: checkExit.checked
                ? "Asks Cloudflare's trace page (cloudflare.com/cdn-cgi/trace) when the connection changes and every 10 minutes. Cloudflare sees your VPN's exit address."
                : "Off: the country is guessed from the connection's name (\"MyVPN Germany\" → Germany). Nothing is sent anywhere."
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
        QQC2.Label {
            Kirigami.FormData.label: ""
            text: "Lists the WireGuard and VPN connections saved in NetworkManager."
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
    }
}
