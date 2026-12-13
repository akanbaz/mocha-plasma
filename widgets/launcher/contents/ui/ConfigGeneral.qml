import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes

KCM.SimpleKCM {
    property string cfg_icon
    property alias cfg_columns: columns.value

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: name => { if (name) cfg_icon = name; }
    }

    Kirigami.FormLayout {
        QQC2.Button {
            Kirigami.FormData.label: "Icon:"
            implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
            implicitHeight: implicitWidth
            onClicked: iconDialog.open()
            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.large; height: width
                source: cfg_icon || "start-here-kde-symbolic"
            }
            QQC2.ToolTip.text: "Choose an icon"
            QQC2.ToolTip.visible: hovered
        }
        QQC2.Button {
            text: "Default icon"
            enabled: cfg_icon !== "start-here-kde-symbolic"
            onClicked: cfg_icon = "start-here-kde-symbolic"
        }
        QQC2.SpinBox {
            id: columns
            Kirigami.FormData.label: "App grid columns:"
            from: 4; to: 12
        }
    }
}
