// Switcher settings. "mocha-plasma switcher set key=value …" rewrites this file in your
// installed copy (~/.local/share/kwin/tabbox/mocha_glass); see "mocha-plasma switcher".
import QtQuick
QtObject {
    readonly property string style: "icons"        // icons | previews
    readonly property string size: "medium"        // small | medium | large
    readonly property color accent: "#cba6f7"      // the selected window's outline
    readonly property int maxColumns: 8
    readonly property bool showTitle: true         // the selected window's full title under the icons
    readonly property real cardRadius: 16
    readonly property real windowRadius: 12
    readonly property real dockRadius: 22
    readonly property real borderAlpha: 0.12
    readonly property var appIcons: ({})           // window class -> icon, for apps whose own icon is missing
    readonly property var appNames: ({})           // window class -> name to show
}
