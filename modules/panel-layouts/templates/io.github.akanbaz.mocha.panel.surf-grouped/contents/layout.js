// SPDX-FileCopyrightText: 2026 Anand Kumar Anbazhagan
// SPDX-License-Identifier: GPL-2.0-or-later
//
// "Mocha Surf Grouped" in Add Panel: Mocha Surf with what's playing next to the launcher, the clock
// in the middle, and compact meters, VPN, tray and power sharing one glass well on the right.
// Added to the screen it was picked on, at the top (or the bottom when the top is taken).
// Widgets that aren't installed are left out; install them with "mocha-plasma install …".

var panel = new Panel
var taken = {}
for (var i = 0; i < panelIds.length; ++i) {
    var other = panelById(panelIds[i])
    if (other.screen == panel.screen && other.id != panel.id) {
        taken[other.location] = true
    }
}
panel.location = (taken["top"] && !taken["bottom"]) ? "bottom" : "top"
panel.height = Math.round(gridUnit * 36 / 18)   // 36 px at the default font size
panel.floating = true
panel.lengthMode = "fill"
panel.alignment = "center"
panel.opacity = "translucent"
panel.hiding = "dodgewindows"

var M = "io.github.akanbaz.mocha."
var missing = []

// add(plugin, {group: {key: value}}): add a widget and write its settings. A plugin that isn't
// installed comes back as an error placeholder with no version: take it out again.
// (knownWidgetTypes alone won't do: Plasma fills it at login, so it misses widgets installed since.)
function add(plugin, config) {
    var w = panel.addWidget(plugin)
    if (!w.version && knownWidgetTypes.indexOf(plugin) < 0) {
        w.remove()
        missing.push(plugin)
        return null
    }
    for (var group in config) {
        w.currentConfigGroup = [group]
        for (var key in config[group]) {
            w.writeConfig(key, config[group][key])
        }
    }
    return w
}

add(M + "launcher")
add(M + "media", {General: {style: "graphite"}})
add("org.kde.plasma.panelspacer")
add("org.kde.plasma.digitalclock")
add("org.kde.plasma.panelspacer")
add(M + "well")                                   // one backdrop under everything after it
add(M + "stats", {General: {style: "compact"}})
add(M + "vpn", {General: {flat: true}})
add("org.kde.plasma.systemtray")
add(M + "power")

if (missing.length) {
    print("left out (not installed): " + missing.join(", ") + "\n")
}
