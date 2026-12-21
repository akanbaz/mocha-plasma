import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    Kirigami.FormLayout {
        QQC2.Label {
            Kirigami.FormData.label: "Mocha Well:"
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            text: "Mocha Well works in horizontal panels only. Place it right before the first widget of the group; the glass backdrop then runs from the Well to the end of the panel."
        }
        QQC2.Label {
            Kirigami.FormData.label: ""
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: "Pairs well with Mocha VPN's \"No pill background while off\" setting, so an idle VPN pill does not sit on its own tile inside the group."
        }
    }
}
