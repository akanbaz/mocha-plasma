import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

FocusScope {
    id: content

    property var model
    property string pasteHint: ""
    signal activateRequested(string uuid, bool paste)
    signal closeRequested()
    signal pasteHintDismissed()

    readonly property int textItemType: 2   // Klipper HistoryItemType::Text
    readonly property color mauve: pal.accentColor
    readonly property color blue: pal.blue
    readonly property color teal: pal.teal
    readonly property color peach: pal.peach
    readonly property color subtext: pal.subtext0
    readonly property color red: pal.red
    readonly property string mono: "JetBrainsMono Nerd Font"

    property real cardScale: 1
    property real cardOpacity: 1
    property bool confirmClear: false

    // size in grid units; set from ~/.config/mochatweaksrc each time the popup opens
    property int popupWidth: 26
    property int popupHeight: 25
    implicitWidth: Kirigami.Units.gridUnit * popupWidth
    implicitHeight: Kirigami.Units.gridUnit * popupHeight
    width: implicitWidth
    height: implicitHeight

    function reset() {
        search.text = "";
        confirmClear = false;
        list.currentIndex = 0;
        list.positionViewAtBeginning();
        cardOpacity = 0;
        cardScale = 0.96;
    }
    function opened() {
        search.forceActiveFocus();
        openAnim.restart();
    }
    function typeIntoSearch(event) {
        if (event.text.length > 0 && event.text.charCodeAt(0) >= 32 && !(event.modifiers & Qt.ControlModifier)) {
            search.forceActiveFocus();
            search.text += event.text;
            event.accepted = true;
        }
    }
    function kindOf(type, imageSize, text) {
        if (imageSize && imageSize.width > 0) return "image";
        if (type === textItemType) return "text";
        return /^[a-z][a-z0-9+.-]*:\/\//i.test(text || "") ? "url" : "text";
    }
    // Monospace only when the text clearly looks like code or a command.
    function isCode(text) {
        const t = text || "";
        if (/^\s*(\$ |#!|sudo |paru |pacman |git |cd |ls |systemctl |cat |echo |export |npm |python3? )/.test(t)) return true;
        const lines = t.split("\n").filter(l => l.trim().length > 0);
        if (lines.length === 0) return false;
        const codeish = lines.filter(l => /^(\s{2,}|\t)|[{};]\s*$|^\s*(def|function|class|import|from|const|let|var|return|if|for|while)\b|=>|::|\$\(/.test(l)).length;
        return codeish / lines.length >= 0.4;
    }

    Keys.onEscapePressed: {
        if (search.text.length > 0) {
            search.text = "";
            search.forceActiveFocus();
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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.largeSpacing

        // ---- header ----
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PC3.TextField {
                id: search
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.4
                placeholderText: "Search clipboard…"
                leftPadding: Kirigami.Units.gridUnit * 2
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.1
                focus: true
                onTextChanged: {
                    content.model.setFilterFixedString(text);
                    list.currentIndex = 0;
                }
                Kirigami.Icon {
                    anchors.left: parent.left
                    anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: "search"
                    color: Kirigami.Theme.disabledTextColor
                }
                Keys.onDownPressed: list.forceActiveFocus()
                Keys.onReturnPressed: event => list.activateCurrent(event.modifiers & Qt.ControlModifier)
                Keys.onEnterPressed: event => list.activateCurrent(event.modifiers & Qt.ControlModifier)
            }

            // All / Pinned filter
            Rectangle {
                Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
                Layout.preferredWidth: chipRow.implicitWidth + Kirigami.Units.smallSpacing * 2
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: pal.borderColor
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 2
                    Repeater {
                        model: [{ label: "All", starred: false }, { label: "Pinned", starred: true }]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool on: content.model.starredOnly === modelData.starred
                            width: chipText.implicitWidth + Kirigami.Units.largeSpacing * 2
                            height: Kirigami.Units.gridUnit * 1.4
                            radius: height / 2
                            color: on ? Qt.rgba(content.mauve.r, content.mauve.g, content.mauve.b, 0.25) : "transparent"
                            Behavior on color { ColorAnimation { duration: 150 } }
                            PC3.Label {
                                id: chipText
                                anchors.centerIn: parent
                                text: modelData.label
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: on ? Font.DemiBold : Font.Normal
                                color: on ? content.mauve : Kirigami.Theme.textColor
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { content.model.starredOnly = modelData.starred; list.currentIndex = 0; }
                            }
                        }
                    }
                }
            }
        }

        // ---- history ----
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: content.model
            spacing: Kirigami.Units.smallSpacing
            keyNavigationEnabled: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            currentIndex: 0
            PC3.ScrollBar.vertical: PC3.ScrollBar {}

            function activateCurrent(copyOnly) {
                const item = currentItem;
                if (item) {
                    content.activateRequested(item.uuid, !copyOnly);
                }
            }

            Keys.onReturnPressed: event => activateCurrent(event.modifiers & Qt.ControlModifier)
            Keys.onEnterPressed: event => activateCurrent(event.modifiers & Qt.ControlModifier)
            Keys.onDeletePressed: if (currentItem) content.model.remove(currentItem.uuid)
            Keys.onUpPressed: event => {
                if (currentIndex <= 0) search.forceActiveFocus();
                else decrementCurrentIndex();
            }
            Keys.onPressed: event => content.typeIntoSearch(event)

            delegate: Item {
                id: row
                required property int index
                required property var model
                readonly property string uuid: model.uuid
                readonly property string text: model.display || ""
                readonly property string kind: content.kindOf(model.type, model.imageSize, text)
                readonly property bool selected: ListView.isCurrentItem && list.activeFocus
                readonly property bool isCurrent: index === 0 && search.text.length === 0 && !content.model.starredOnly

                width: ListView.view.width - Kirigami.Units.largeSpacing
                height: kind === "image" ? Kirigami.Units.gridUnit * 5 : Kirigami.Units.gridUnit * 3.2

                Rectangle {
                    anchors.fill: parent
                    radius: pal.windowRadius
                    color: pal.accentColor
                    opacity: row.selected ? 0.26 : (hover.hovered ? 0.14 : 0.04)
                    border.width: row.selected ? 1 : 0
                    border.color: pal.accentColor
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.largeSpacing
                    anchors.rightMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.largeSpacing

                    // kind badge / thumbnail
                    Rectangle {
                        Layout.preferredWidth: row.kind === "image" ? Kirigami.Units.gridUnit * 6 : Kirigami.Units.gridUnit * 1.9
                        Layout.preferredHeight: row.kind === "image" ? row.height - Kirigami.Units.largeSpacing * 2 : Kirigami.Units.gridUnit * 1.9
                        radius: Math.max(4, pal.windowRadius / 2)
                        color: {
                            const c = row.kind === "url" ? content.blue : row.kind === "image" ? content.teal : content.mauve;
                            return Qt.rgba(c.r, c.g, c.b, 0.14);
                        }
                        clip: true
                        Text {
                            anchors.centerIn: parent
                            visible: row.kind !== "image" || !thumb.valid
                            font.family: content.mono
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1
                            color: row.kind === "url" ? content.blue : row.kind === "image" ? content.teal : content.mauve
                            text: row.kind === "url" ? "\u{f0337}" : row.kind === "image" ? "\u{f02e9}"
                                  : (content.isCode(row.text) ? "\u{f0169}" : "\u{f09ee}")
                        }
                        Kirigami.Icon {
                            id: thumb
                            anchors.fill: parent
                            anchors.margins: 2
                            visible: row.kind === "image"
                            source: row.kind === "image" ? row.model.decoration : ""
                            roundToIconSize: false
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        PC3.Label {
                            Layout.fillWidth: true
                            text: row.kind === "image"
                                  ? (row.model.imageSize ? "Image · " + row.model.imageSize.width + " × " + row.model.imageSize.height : "Image")
                                  : row.text.replace(/\s+/g, " ").trim()
                            font.family: row.kind === "text" && content.isCode(row.text) ? content.mono : Kirigami.Theme.defaultFont.family
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * (row.kind === "text" && content.isCode(row.text) ? 0.92 : 1)
                            color: row.kind === "url" ? content.blue : Kirigami.Theme.textColor
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                        }
                        PC3.Label {
                            Layout.fillWidth: true
                            visible: row.isCurrent || row.model.starred || (row.kind === "text" && row.text.indexOf("\n") >= 0)
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            color: content.subtext
                            text: [row.isCurrent ? "Current" : "",
                                   row.model.starred ? "Pinned" : "",
                                   (row.kind === "text" && row.text.indexOf("\n") >= 0) ? (row.text.split("\n").length + " lines") : ""]
                                  .filter(s => s).join("  ·  ")
                        }
                    }

                    // pin: a heart that fills with liquid; always shown once pinned
                    LiquidHeart {
                        Layout.alignment: Qt.AlignVCenter
                        visible: hover.hovered || row.selected || row.model.starred
                        on: !!row.model.starred
                        fill: content.red
                        onToggled: row.model.starred = !row.model.starred
                        QQC2.ToolTip.text: row.model.starred ? "Unpin" : "Pin"
                        QQC2.ToolTip.visible: hoverHeart.hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                        HoverHandler { id: hoverHeart }
                    }

                    // hover actions
                    PC3.ToolButton {
                        visible: hover.hovered || row.selected
                        icon.name: "edit-copy"
                        display: QQC2.AbstractButton.IconOnly
                        text: "Copy only"
                        QQC2.ToolTip.text: "Copy only (Ctrl+click)"
                        QQC2.ToolTip.visible: hovered
                        onClicked: content.activateRequested(row.uuid, false)
                    }
                    PC3.ToolButton {
                        visible: hover.hovered || row.selected
                        icon.name: "edit-delete-remove"
                        display: QQC2.AbstractButton.IconOnly
                        text: "Remove"
                        QQC2.ToolTip.text: "Remove (Del)"
                        QQC2.ToolTip.visible: hovered
                        onClicked: content.model.remove(row.uuid)
                    }
                }

                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: (eventPoint, button) => {
                        list.currentIndex = row.index;
                        content.activateRequested(row.uuid, !(point.modifiers & Qt.ControlModifier));
                    }
                }
            }

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: list.count === 0
                icon.name: content.model.starredOnly ? "starred-symbolic" : "edit-paste"
                text: search.text.length > 0 ? "No matches"
                      : content.model.starredOnly ? "No pinned items" : "Clipboard is empty"
            }
        }

        Rectangle {
            visible: content.pasteHint !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: hintLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: pal.windowRadius
            color: Qt.rgba(content.peach.r, content.peach.g, content.peach.b, 0.16)
            border.width: 1
            border.color: Qt.rgba(content.peach.r, content.peach.g, content.peach.b, 0.35)
            PC3.Label {
                id: hintLabel
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                wrapMode: Text.Wrap
                text: content.pasteHint
                color: content.peach
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: content.pasteHintDismissed()
            }
        }

        // ---- footer ----
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Kirigami.Theme.textColor
            opacity: 0.08
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            PC3.Label {
                text: list.count + (list.count === 1 ? " item" : " items")
                font.weight: Font.DemiBold
            }
            PC3.Label {
                Layout.fillWidth: true
                text: "⏎ paste   ·   Ctrl+⏎ copy   ·   Del remove   ·   Esc close"
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                color: content.subtext
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
            }
            // Hold to clear: red fill sweeps across while held, drains if let go early.
            PC3.ToolButton {
                id: clearBtn
                text: progress > 0 ? "Hold to clear" : "Clear"
                icon.name: "edit-clear-history"
                property real progress: 0
                NumberAnimation on progress {
                    id: holdFill
                    running: false
                    to: 1
                    duration: 900 * (1 - clearBtn.progress)
                    onFinished: if (clearBtn.progress >= 1) { content.model.clearHistory(); drainClear.restart(); }
                }
                NumberAnimation on progress {
                    id: drainClear
                    running: false
                    to: 0
                    duration: 240
                    easing.type: Easing.OutCubic
                }
                onPressedChanged: {
                    if (pressed) { drainClear.stop(); holdFill.restart(); }
                    else { holdFill.stop(); drainClear.restart(); }
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * clearBtn.progress
                    radius: Math.max(3, pal.windowRadius / 4)
                    color: Qt.rgba(content.red.r, content.red.g, content.red.b, 0.35)
                    visible: clearBtn.progress > 0
                }
                QQC2.ToolTip.text: "Press and hold to clear the history"
                QQC2.ToolTip.visible: hovered && !pressed
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }
}
