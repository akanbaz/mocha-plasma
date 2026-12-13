/*
    MochaPalette: Catppuccin colours for the Mocha widgets.
    The build copies this file into every widget, so each one can do

        MochaPalette {
            id: pal
            flavour: Plasmoid.configuration.flavour   // "frappe", "macchiato", "mocha"
            accent: Plasmoid.configuration.accent     // "mauve", "blue", "lavender", …
        }

    and use pal.text, pal.green, pal.accent, pal.glass(0.92) …
    Colours: Catppuccin (https://catppuccin.com), MIT licence.
*/
import QtQuick

QtObject {
    id: pal
    property string flavour: "mocha"
    property string accent: "mauve"

    readonly property var flavours: ({
        frappe: {
            rosewater: "#f2d5cf", flamingo: "#eebebe", pink: "#f4b8e4", mauve: "#ca9ee6",
            red: "#e78284", maroon: "#ea999c", peach: "#ef9f76", yellow: "#e5c890",
            green: "#a6d189", teal: "#81c8be", sky: "#99d1db", sapphire: "#85c1dc",
            blue: "#8caaee", lavender: "#babbf1", text: "#c6d0f5", subtext1: "#b5bfe2",
            subtext0: "#a5adce", overlay2: "#949cbb", overlay1: "#838ba7", overlay0: "#737994",
            surface2: "#626880", surface1: "#51576d", surface0: "#414559", base: "#303446",
            mantle: "#292c3c", crust: "#232634"
        },
        macchiato: {
            rosewater: "#f4dbd6", flamingo: "#f0c6c6", pink: "#f5bde6", mauve: "#c6a0f6",
            red: "#ed8796", maroon: "#ee99a0", peach: "#f5a97f", yellow: "#eed49f",
            green: "#a6da95", teal: "#8bd5ca", sky: "#91d7e3", sapphire: "#7dc4e4",
            blue: "#8aadf4", lavender: "#b7bdf8", text: "#cad3f5", subtext1: "#b8c0e0",
            subtext0: "#a5adcb", overlay2: "#939ab7", overlay1: "#8087a2", overlay0: "#6e738d",
            surface2: "#5b6078", surface1: "#494d64", surface0: "#363a4f", base: "#24273a",
            mantle: "#1e2030", crust: "#181926"
        },
        mocha: {
            rosewater: "#f5e0dc", flamingo: "#f2cdcd", pink: "#f5c2e7", mauve: "#cba6f7",
            red: "#f38ba8", maroon: "#eba0ac", peach: "#fab387", yellow: "#f9e2af",
            green: "#a6e3a1", teal: "#94e2d5", sky: "#89dceb", sapphire: "#74c7ec",
            blue: "#89b4fa", lavender: "#b4befe", text: "#cdd6f4", subtext1: "#bac2de",
            subtext0: "#a6adc8", overlay2: "#9399b2", overlay1: "#7f849c", overlay0: "#6c7086",
            surface2: "#585b70", surface1: "#45475a", surface0: "#313244", base: "#1e1e2e",
            mantle: "#181825", crust: "#11111b"
        }
    })
    readonly property var accents: ["rosewater", "flamingo", "pink", "mauve", "red", "maroon", "peach",
                                    "yellow", "green", "teal", "sky", "sapphire", "blue", "lavender"]

    readonly property var c: flavours[flavour] || flavours.mocha

    readonly property color rosewater: c.rosewater
    readonly property color flamingo: c.flamingo
    readonly property color pink: c.pink
    readonly property color mauve: c.mauve
    readonly property color red: c.red
    readonly property color maroon: c.maroon
    readonly property color peach: c.peach
    readonly property color yellow: c.yellow
    readonly property color green: c.green
    readonly property color teal: c.teal
    readonly property color sky: c.sky
    readonly property color sapphire: c.sapphire
    readonly property color blue: c.blue
    readonly property color lavender: c.lavender
    readonly property color text: c.text
    readonly property color subtext1: c.subtext1
    readonly property color subtext0: c.subtext0
    readonly property color overlay2: c.overlay2
    readonly property color overlay1: c.overlay1
    readonly property color overlay0: c.overlay0
    readonly property color surface2: c.surface2
    readonly property color surface1: c.surface1
    readonly property color surface0: c.surface0
    readonly property color base: c.base
    readonly property color mantle: c.mantle
    readonly property color crust: c.crust

    // the chosen accent colour
    readonly property color accentColor: c[accents.indexOf(accent) >= 0 ? accent : "mauve"]

    // a colour at some opacity: pal.alpha(pal.green, 0.2)
    function alpha(col, a) {
        return Qt.rgba(col.r, col.g, col.b, a);
    }
    // the glass card fill
    function glass(a) {
        return alpha(crust, a === undefined ? 0.92 : a);
    }
}
