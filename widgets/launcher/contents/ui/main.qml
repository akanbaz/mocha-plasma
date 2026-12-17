/*
    Mocha Launcher: a centered grid launcher for Plasma 6.
    Uses Plasma's own launcher backend (org.kde.plasma.private.kicker),
    the same one Kicker, Kickoff and the Application Dashboard use.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker

PlasmoidItem {
    id: root

    // Catppuccin colours: flavour and accent come from the widget's Appearance settings
    MochaPalette {
        id: pal
        flavour: Plasmoid.configuration.flavour
        accent: Plasmoid.configuration.accent
    }

    Plasmoid.icon: Plasmoid.configuration.icon || "start-here-kde-symbolic"
    preferredRepresentation: compactRepresentation
    activationTogglesExpanded: false
    fullRepresentation: Item {}

    // Meta key / global shortcut. Plasma also tries to expand the normal
    // applet popup; keep it closed so it can't steal focus.
    Plasmoid.onActivated: toggleLauncher()
    onExpandedChanged: function () {
        if (root.expanded) {
            root.expanded = false;
        }
    }

    // ---------- models ----------
    Kicker.RootModel {
        id: rootModel
        autoPopulate: false
        appletInterface: root
        flat: true
        sorted: true
        showSeparators: false
        showAllApps: true
        showAllAppsCategorized: false
        showTopLevelItems: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false

        Component.onCompleted: {
            // Same client id Kickoff used, so existing favorites carry over.
            favoritesModel.initForClient("org.kde.plasma.kickoff.favorites.instance-" + Plasmoid.id);
            rootModel.refresh();
            root.setupPowerButtons();
        }
    }

    // Power buttons (lock, log out, sleep, restart, shut down). The system
    // favourites model can appear after start-up, so fill it whenever it does,
    // with a short retry as a fallback.
    readonly property var systemModel: rootModel.systemFavoritesModel
    onSystemModelChanged: setupPowerButtons()
    function setupPowerButtons() {
        const m = rootModel.systemFavoritesModel;
        if (!m) {
            powerRetry.start();
            return;
        }
        if (m.count === 0) {
            m.favorites = ["lock-screen", "logout", "suspend", "reboot", "shutdown"];
        }
    }
    Timer {
        id: powerRetry
        interval: 500
        repeat: true
        property int tries: 0
        onTriggered: {
            tries++;
            const m = rootModel.systemFavoritesModel;
            if ((m && m.count > 0) || tries > 20) {
                stop();
                return;
            }
            root.setupPowerButtons();
        }
    }

    Kicker.RunnerModel {
        id: runnerModel
        appletInterface: root
        favoritesModel: rootModel.favoritesModel
        mergeResults: true
        runners: ["krunner_services", "krunner_systemsettings", "calculator",
                  "krunner_sessions", "krunner_powerdevil", "unitconverter"]
    }

    // Row 0 of the root model is the flat, sorted "All Applications" list
    // (recent apps/docs are disabled, so nothing is prepended before it).
    readonly property var allAppsModel: rootModel.count > 0 ? rootModel.modelForRow(0) : null

    // ---------- open / close ----------
    function toggleLauncher() {
        if (launcher.visible) {
            launcher.visible = false;
            return;
        }
        content.reset();
        launcher.toggle();
        content.opened();
        focusTimer.tries = 0;
        focusTimer.restart();
    }

    // The window may not exist yet right after toggle(): take keyboard focus a
    // moment later, and retry a few times if it didn't stick.
    Timer {
        id: focusTimer
        interval: 30
        property int tries: 0
        onTriggered: {
            windowSystem.forceActive(content);
            if (!launcher.active && launcher.visible && tries < 5) {
                tries++;
                restart();
            }
        }
    }

    Kicker.WindowSystem { id: windowSystem }

    function launch(model, index) {
        if (!model) {
            return;
        }
        model.trigger(index, "", null);
        launcher.visible = false;
    }

    compactRepresentation: Item {
        id: compact
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

        Layout.preferredWidth: vertical ? -1 : height
        Layout.preferredHeight: vertical ? width : -1
        Layout.minimumWidth: Kirigami.Units.iconSizes.small
        Layout.minimumHeight: Kirigami.Units.iconSizes.small

        Kirigami.Icon {
            anchors.fill: parent
            source: Plasmoid.icon
            active: mouse.containsMouse || launcher.visible
            scale: mouse.pressed ? 0.88 : 1
            Behavior on scale {
                NumberAnimation { duration: 150; easing.type: Easing.OutBack }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.toggleLauncher()
        }
    }

    Kicker.DashboardWindow {
        id: launcher
        visible: false
        visualParent: root.compactRepresentationItem
        backgroundColor: pal.glass(0.40)   // Mocha crust, dimmed
        onKeyEscapePressed: launcher.visible = false
        onActiveChanged: {
            if (!active && visible) {
                launcher.visible = false;
            }
        }

        mainItem: Item {
            width: launcher.width
            height: launcher.height

            // Click outside the card closes the launcher.
            MouseArea {
                anchors.fill: parent
                onClicked: launcher.visible = false
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: content.implicitWidth
                height: content.implicitHeight
                radius: pal.cardRadius
                color: pal.alpha(pal.base, 0.95)
                border.width: 1
                border.color: pal.alpha(pal.crust, 0.85)
                scale: content.cardScale
                opacity: content.cardOpacity

                // Surfboard-style luminous accent inner rim + top catch-light
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.max(0, parent.radius - 1)
                    color: "transparent"
                    border.width: 1
                    border.color: pal.alpha(pal.accentColor, Math.min(0.42, pal.borderAlpha * 2.2))
                }
                Rectangle {
                    x: parent.radius
                    y: 1
                    width: parent.width - 2 * parent.radius
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                        GradientStop { position: 0.5; color: pal.alpha(pal.text, 0.22) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                    }
                }

                // Swallow clicks so they don't reach the close-on-click area.
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

                LauncherContent {
                    id: content
                    anchors.fill: parent
                    favoritesModel: rootModel.favoritesModel
                    allAppsModel: root.allAppsModel
                    runnerModel: runnerModel
                    systemModel: rootModel.systemFavoritesModel
                    columns: Math.max(4, Plasmoid.configuration.columns)
                    onLaunchRequested: (model, index) => root.launch(model, index)
                    onCloseRequested: launcher.visible = false
                }
            }
        }
    }
}
