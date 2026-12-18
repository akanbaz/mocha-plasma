/*
    The "Appearance" settings page every Mocha widget shares: Catppuccin flavour and
    accent colour, with a live swatch row. The build copies it into each widget.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property string cfg_flavour
    property string cfg_accent
    property string cfg_flavourDefault
    property string cfg_accentDefault

    MochaPalette {
        id: pal
        flavour: page.cfg_flavour
        accent: page.cfg_accent
    }

    readonly property var flavourList: [
        { id: "frappe", label: "Frappé" },
        { id: "macchiato", label: "Macchiato" },
        { id: "mocha", label: "Mocha" }
    ]
    readonly property bool followsDesktop: page.cfg_accent === "" || page.cfg_accent === "auto"
                                           || page.cfg_accent === "desktop"

    Kirigami.FormLayout {
        QQC2.ComboBox {
            implicitContentWidthPolicy: QQC2.ComboBox.WidestText
            Kirigami.FormData.label: "Flavour:"
            model: page.flavourList
            textRole: "label"
            valueRole: "id"
            currentIndex: Math.max(0, page.flavourList.findIndex(f => f.id === page.cfg_flavour))
            onActivated: page.cfg_flavour = currentValue
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: "Accent:"
            text: "Follow desktop (" + pal.desktopAccentName + ")"
            checked: page.followsDesktop
            onToggled: {
                if (checked)
                    page.cfg_accent = "auto";
                else if (page.followsDesktop)
                    page.cfg_accent = pal.desktopAccentName;
            }
        }

        GridLayout {
            Kirigami.FormData.label: " "
            columns: 7
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing
            Repeater {
                model: pal.accents
                delegate: QQC2.AbstractButton {
                    required property string modelData
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.6
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 1.6
                    checkable: true
                    checked: !page.followsDesktop && page.cfg_accent === modelData
                    onClicked: page.cfg_accent = modelData
                    QQC2.ToolTip.text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    Accessible.name: modelData
                    contentItem: Item {}
                    background: Rectangle {
                        radius: width / 2
                        color: pal.c[modelData]
                        border.width: parent.checked ? 3 : 1
                        border.color: parent.checked ? Kirigami.Theme.textColor : Qt.rgba(0, 0, 0, 0.25)
                    }
                }
            }
        }

        // preview: a tiny glass card in the chosen colours
        Rectangle {
            Kirigami.FormData.label: "Preview:"
            implicitWidth: Kirigami.Units.gridUnit * 14
            implicitHeight: Kirigami.Units.gridUnit * 3
            radius: pal.cardRadius
            color: pal.glass(0.95)
            border.width: 1
            border.color: pal.borderColor
            RowLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.largeSpacing
                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 1.25
                    radius: height / 2
                    color: pal.alpha(pal.accentColor, 0.18)
                    border.width: 1
                    border.color: pal.alpha(pal.accentColor, 0.4)
                    QQC2.Label {
                        anchors.centerIn: parent
                        text: "Accent"
                        color: pal.accentColor
                    }
                }
                QQC2.Label { text: "Text"; color: pal.text }
                QQC2.Label { text: "Subtext"; color: pal.subtext0 }
                Item { Layout.fillWidth: true }
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 18
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: "\"Follow desktop\" uses your Plasma accent colour (System Settings → Colours & Themes), matched to the nearest Catppuccin accent. To change all widgets at once, run: mocha-plasma theme <flavour> <accent>"
        }
    }
}
