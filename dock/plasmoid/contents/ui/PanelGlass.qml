/*
    SPDX-FileCopyrightText: 2026 Anand Kumar Anbazhagan
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The dock's own glass bar ("glassBar" setting), drawn inside the panel where the Plasma
// style's background would be. A flat pane: one even tint of the colour scheme's background,
// optionally mixed with the accent colour ("glassTint"), a neutral rim, and a crisp gloss
// line along the top edge. Plasma's blur still shows through, because the panel's (faded
// out) background keeps setting the blur region.

import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: glass

    // The panel background item to cover; the glass takes its position and size.
    property Item target
    // The dock (main.qml's root), for its glassTint and glassRadius settings.
    property var dock

    readonly property int radiusSetting: dock ? dock.glassRadius : -1
    readonly property real radius: radiusSetting >= 0
        ? Math.min(radiusSetting, Math.floor(Math.min(width, height) / 2))
        : Math.round(Math.min(width, height) * 0.26)
    readonly property real tint: dock ? Math.max(0, Math.min(100, dock.glassTint)) / 100 : 0

    readonly property color base: Kirigami.Theme.backgroundColor
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(base) === Kirigami.ColorUtils.Dark
    // The pane's colour before transparency: the background (deepened on dark schemes),
    // mixed with the accent by `tint`.
    readonly property real deepen: dark ? 0.62 : 1
    function mix(a, b) {
        return a * (1 - glass.tint) + b * glass.tint
    }
    readonly property color pane: Qt.rgba(mix(base.r * deepen, accent.r * deepen),
                                          mix(base.g * deepen, accent.g * deepen),
                                          mix(base.b * deepen, accent.b * deepen), dark ? 0.76 : 0.70)

    x: target ? target.x : 0
    y: target ? target.y : 0
    width: target ? target.width : 0
    height: target ? target.height : 0
    z: -1 // under the applets, which the panel adds before this item

    // The pane: one flat tint, no gradient.
    Rectangle {
        anchors.fill: parent
        radius: glass.radius
        color: glass.pane
    }

    // Rim: a dark outer line keeps the edge clean over any wallpaper, a faint light inner
    // line (warmed by the tint) gives it the glass edge.
    Rectangle {
        anchors.fill: parent
        radius: glass.radius
        color: "transparent"
        border.width: 1
        border.color: glass.dark ? Qt.rgba(0, 0, 0, 0.38) : Qt.rgba(0, 0, 0, 0.14)
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, glass.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(glass.mix(1, glass.accent.r), glass.mix(1, glass.accent.g), glass.mix(1, glass.accent.b),
                              glass.dark ? 0.08 : 0.30)
    }

    // Gloss: a crisp bright line along the top edge, and a flat, barely lighter upper band
    // with a hard lower edge, like light on a sheet of glass.
    Rectangle {
        x: Math.max(1, glass.radius)
        y: 1
        width: Math.max(0, parent.width - 2 * x)
        height: 1
        color: Qt.rgba(1, 1, 1, glass.dark ? 0.20 : 0.55)
    }
    // (Clipped so the rounded top follows the corners and the lower edge is one straight line.)
    Item {
        x: 2
        y: 2
        width: parent.width - 4
        height: Math.round(parent.height * 0.42) - 2
        clip: true
        Rectangle {
            width: parent.width
            height: parent.height + radius
            radius: Math.max(0, glass.radius - 2)
            color: Qt.rgba(1, 1, 1, glass.dark ? 0.035 : 0.12)
        }
    }
}
