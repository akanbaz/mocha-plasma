import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import QtQuick.Controls as QQC2
import org.kde.coreaddons as KCoreAddons

FocusScope {
    id: content

    property var favoritesModel
    property var allAppsModel
    property var runnerModel
    property var systemModel
    property int columns: 7

    signal launchRequested(var model, int index)
    signal closeRequested()

    readonly property real cellSize: Kirigami.Units.gridUnit * 6
    readonly property bool searching: searchField.text.length > 0
    readonly property var resultsModel: (runnerModel && runnerModel.count > 0) ? runnerModel.modelForRow(0) : null

    // extra gutter on the right keeps the scrollbar off the last column
    implicitWidth: columns * cellSize + Kirigami.Units.gridUnit * 2.8
    implicitHeight: Kirigami.Units.gridUnit * 34

    property real cardScale: 1
    property real cardOpacity: 1

    function reset() {
        searchField.text = "";
        favoritesGrid.currentIndex = 0;
        allGrid.currentIndex = 0;
        allGrid.positionViewAtBeginning();
        cardOpacity = 0;
        cardScale = 0.96;
    }

    function opened() {
        searchField.forceActiveFocus();
        openAnim.restart();
    }

    function typeIntoSearch(event) {
        if (event.text.length > 0 && event.text.charCodeAt(0) >= 32 && !(event.modifiers & Qt.ControlModifier)) {
            searchField.forceActiveFocus();
            searchField.text += event.text;
            event.accepted = true;
        }
    }

    function showContextMenu(model, index, item, favoriteId) {
        if (!favoriteId) {
            return;
        }
        contextMenu.favoriteId = favoriteId;
        contextMenu.isFavorite = favoritesModel.isFavorite(favoriteId);
        contextMenu.popup(item, item.width / 2, item.height / 2);
    }

    Keys.onEscapePressed: {
        if (searching) {
            searchField.text = "";
            searchField.forceActiveFocus();
        } else {
            closeRequested();
        }
    }

    ParallelAnimation {
        id: openAnim
        readonly property bool animate: Kirigami.Units.longDuration > 1
        NumberAnimation { target: content; property: "cardOpacity"; from: 0; to: 1; duration: openAnim.animate ? 180 : 0; easing.type: Easing.OutCubic }
        NumberAnimation { target: content; property: "cardScale"; from: 0.96; to: 1; duration: openAnim.animate ? 320 : 0; easing.type: Easing.OutBack }
    }

    KCoreAddons.KUser { id: kuser }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit
        spacing: Kirigami.Units.largeSpacing

        // ---- search ----
        PC3.TextField {
            id: searchField
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2.4
            placeholderText: "Search apps, settings, calculations…"
            leftPadding: Kirigami.Units.gridUnit * 2
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.1
            focus: true
            onTextChanged: runnerModel.query = text

            Kirigami.Icon {
                anchors.left: parent.left
                anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.small
                height: width
                source: "search"
                color: Kirigami.Theme.disabledTextColor
            }

            Keys.onDownPressed: (searching ? resultsGrid : (favoritesGrid.count > 0 ? favoritesGrid : allGrid)).forceActiveFocus()
            function submit() {
                if (content.searching && content.resultsModel && content.resultsModel.count > 0) {
                    content.launchRequested(content.resultsModel, 0);
                }
            }
            Keys.onReturnPressed: submit()
            Keys.onEnterPressed: submit()
        }

        // ---- browse (no search) ----
        ColumnLayout {
            visible: !content.searching
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.smallSpacing

            SectionLabel {
                text: "Favorites"
                visible: favoritesGrid.count > 0
            }
            AppGrid {
                id: favoritesGrid
                visible: count > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(2, Math.ceil(count / content.columns)) * content.cellSize
                cellSize: content.cellSize
                columns: content.columns
                model: content.favoritesModel
                interactive: Math.ceil(count / content.columns) > 2
                downTarget: allGrid
                upTarget: searchField
                onLaunch: index => content.launchRequested(model, index)
                onMenu: (index, item, favoriteId) => content.showContextMenu(model, index, item, favoriteId)
                Keys.onPressed: event => content.typeIntoSearch(event)
            }

            SectionLabel { text: "All Applications" }
            AppGrid {
                id: allGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                cellSize: content.cellSize
                columns: content.columns
                model: content.allAppsModel
                upTarget: favoritesGrid.count > 0 ? favoritesGrid : searchField
                onLaunch: index => content.launchRequested(model, index)
                onMenu: (index, item, favoriteId) => content.showContextMenu(model, index, item, favoriteId)
                Keys.onPressed: event => content.typeIntoSearch(event)
            }
        }

        // ---- search results ----
        ColumnLayout {
            visible: content.searching
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.smallSpacing

            SectionLabel { text: "Results" }
            AppGrid {
                id: resultsGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                cellSize: content.cellSize
                columns: content.columns
                model: content.resultsModel
                upTarget: searchField
                onLaunch: index => content.launchRequested(model, index)
                onMenu: (index, item, favoriteId) => content.showContextMenu(model, index, item, favoriteId)
                Keys.onPressed: event => content.typeIntoSearch(event)
            }
            PC3.Label {
                visible: content.searching && resultsGrid.count === 0 && !(runnerModel && runnerModel.querying)
                Layout.alignment: Qt.AlignHCenter
                text: "No results"
                color: Kirigami.Theme.disabledTextColor
            }
        }

        // ---- footer: user + power ----
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Kirigami.Theme.textColor
            opacity: 0.08
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Kirigami.Avatar {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                source: kuser.faceIconUrl
                name: kuser.fullName || kuser.loginName
            }
            PC3.Label {
                Layout.fillWidth: true
                text: kuser.fullName || kuser.loginName
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Repeater {
                model: content.systemModel
                delegate: PC3.ToolButton {
                    required property int index
                    required property var model
                    text: model.display
                    contentItem: Kirigami.Icon {
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: implicitWidth
                        source: model.decoration
                        active: parent.hovered
                    }
                    QQC2.ToolTip.text: model.display
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: content.launchRequested(content.systemModel, index)
                }
            }
        }
    }

    PC3.Menu {
        id: contextMenu
        property string favoriteId
        property bool isFavorite

        PC3.MenuItem {
            text: contextMenu.isFavorite ? "Remove from Favorites" : "Add to Favorites"
            icon.name: contextMenu.isFavorite ? "bookmark-remove" : "bookmark-new"
            onTriggered: {
                if (contextMenu.isFavorite) {
                    content.favoritesModel.removeFavorite(contextMenu.favoriteId);
                } else {
                    content.favoritesModel.addFavorite(contextMenu.favoriteId, -1);
                }
            }
        }
    }

    component SectionLabel: PC3.Label {
        Layout.leftMargin: Kirigami.Units.smallSpacing
        font.weight: Font.DemiBold
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        color: Kirigami.Theme.disabledTextColor
    }
}
