/*
    Mocha Power: a ⏻ button for the panel. Opens KDE's own Leave screen, which asks before
    shutting down, restarting, logging out or sleeping.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Catppuccin colours: flavour and accent come from the widget\'s Appearance settings
    MochaPalette {
        id: pal
        flavour: Plasmoid.configuration.flavour
        accent: Plasmoid.configuration.accent
    }
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: "Power"
    toolTipSubText: "Shut down, restart, log out or sleep"

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
    }
    property int seq: 0
    function leave() {
        seq++;
        exec.connectSource("qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptAll # " + seq);
    }

    fullRepresentation: MouseArea {
        id: area
        Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 1.5)
        Layout.minimumWidth: Layout.preferredWidth
        Layout.fillHeight: true
        hoverEnabled: true
        onClicked: root.leave()
        Rectangle {
            anchors.centerIn: parent
            width: Math.round(Kirigami.Units.gridUnit * 1.4); height: width; radius: width / 2
            color: Qt.rgba(1, 1, 1, area.containsMouse ? 0.10 : 0)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Text {
            anchors.centerIn: parent
            text: "\u{f0425}"   // power
            color: area.containsMouse ? pal.red : pal.text
            font.family: "JetBrainsMono Nerd Font"
            font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1
        }
    }
}
