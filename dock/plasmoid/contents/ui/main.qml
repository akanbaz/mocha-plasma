/*
    SPDX-FileCopyrightText: 2026 Anand Kumar Anbazhagan
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    // An auto-hiding or dodge-windows panel hides as soon as the pointer leaves it, which
    // would take the menu or the window previews down with it. Ask the panel to stay up.
    Plasmoid.status: menu.visible || previewShown || dragKey !== ""
        ? PlasmaCore.Types.RequiresAttentionStatus
        : PlasmaCore.Types.ActiveStatus

    // ---------------------------------------------------------------- settings

    readonly property var pins: String(Plasmoid.configuration.launchers || "")
        .split(",").map(s => s.trim()).filter(s => s.length > 0)
    readonly property bool showOpenApps: Plasmoid.configuration.showOpenApps
    readonly property bool showPreviews: Plasmoid.configuration.showPreviews
    readonly property bool peekWindows: Plasmoid.configuration.peekWindows
    readonly property bool showNames: Plasmoid.configuration.showNameTooltips
    readonly property bool showLabels: Plasmoid.configuration.showLabels
    readonly property bool dimMinimized: Plasmoid.configuration.dimMinimized
    readonly property bool evenIconSizes: Plasmoid.configuration.evenIconSizes
    readonly property bool glassBar: Plasmoid.configuration.glassBar && inPanel
    readonly property int glassTint: Plasmoid.configuration.glassTint
    readonly property int glassRadius: Plasmoid.configuration.glassRadius
    readonly property bool launcherButton: Plasmoid.configuration.launcherButton && inPanel

    // ---------------------------------------------------------------- geometry

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool inPanel: vertical || Plasmoid.formFactor === PlasmaCore.Types.Horizontal
    // Size across the dock: the panel's thickness.
    readonly property real thickness: vertical ? width : height

    // App names under the icons. On a horizontal dock they share the panel's thickness
    // with the icon; on a vertical dock they make each slot longer instead.
    TextMetrics {
        id: labelMetrics
        font: Kirigami.Theme.smallFont
        text: "Hg"
    }
    readonly property int labelGap: 1
    readonly property int labelBlock: showLabels ? Math.ceil(labelMetrics.height) + labelGap : 0
    readonly property int crossLabel: vertical ? 0 : labelBlock

    readonly property int iconSize: {
        const fit = Math.max(16, Math.floor(thickness) - crossLabel - 2)
        if (Plasmoid.configuration.iconSize > 0) {
            return inPanel ? Math.min(Plasmoid.configuration.iconSize, fit) : Plasmoid.configuration.iconSize
        }
        if (!inPanel) {
            return Kirigami.Units.iconSizes.large
        }
        return Math.max(16, Math.round((thickness - crossLabel) * (crossLabel > 0 ? 0.78 : 0.69)))
    }
    // Where the icon starts across the dock: icon and name centered together.
    readonly property int iconCrossStart: Math.floor((thickness - iconSize - crossLabel) / 2)
    readonly property int gap: Math.max(0, Plasmoid.configuration.iconSpacing)
    // Length of one slot along the dock (icon, plus its name on a vertical dock).
    readonly property int itemLength: iconSize + (vertical ? labelBlock : 0)
    readonly property int pitch: itemLength + gap
    readonly property int slotCount: slots.length
    // The launcher button and its divider come before the first slot: the button, then the
    // divider centred in a gap a little narrower than the gap between icons.
    readonly property int dividerGap: Math.max(2, Math.round(gap * 0.7))
    readonly property int lead: launcherButton ? iconSize + 2 * dividerGap + 1 : 0
    // Length along the dock: launcher, slots and the gaps between them, nothing else.
    readonly property int dockLength: lead + (slotCount > 0 ? slotCount * itemLength + (slotCount - 1) * gap : (launcherButton ? -dividerGap * 2 - 1 : itemLength))

    // Hover magnification, capped so a grown icon never pokes out of the panel. With names
    // shown under the icons, icons grow upward from their bottom edge instead of the middle.
    readonly property real zoomCap: {
        if (!inPanel) {
            return 2
        }
        if (crossLabel > 0) {
            return (iconCrossStart + iconSize - 1) / iconSize
        }
        return (thickness - 2) / iconSize
    }
    readonly property real hoverScale: Math.max(1, Math.min(1 + Plasmoid.configuration.zoomPercent / 100, zoomCap))
    readonly property real neighbourScale: Math.max(1, Math.min(1 + Plasmoid.configuration.neighbourZoomPercent / 100, hoverScale))

    // The panel puts one grid spacing between its last applet and a hidden trailing
    // spacer. When the dock is the panel's only widget, report that much less length and
    // draw into it, so both rounded ends get the same inset and the background hugs the
    // icons. Next to other widgets that spacing separates the dock from them; leave it.
    readonly property bool aloneInPanel: inPanel && !!Plasmoid.containment
        && Plasmoid.containment.applets.length === 1
    readonly property int trailingGap: aloneInPanel ? Kirigami.Units.smallSpacing : 0
    readonly property int reportedLength: Math.max(1, dockLength - trailingGap)

    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical
    Layout.minimumWidth: vertical ? 0 : reportedLength
    Layout.preferredWidth: vertical ? -1 : reportedLength
    Layout.maximumWidth: vertical ? Number.POSITIVE_INFINITY : reportedLength
    Layout.minimumHeight: vertical ? reportedLength : 0
    Layout.preferredHeight: vertical ? reportedLength : -1
    Layout.maximumHeight: vertical ? reportedLength : Number.POSITIVE_INFINITY

    // Which way popups open, away from the screen edge the panel sits on.
    readonly property int popupEdge: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.TopEdge: return Qt.BottomEdge
        case PlasmaCore.Types.LeftEdge: return Qt.RightEdge
        case PlasmaCore.Types.RightEdge: return Qt.LeftEdge
        default: return Qt.TopEdge
        }
    }

    property int hoverIndex: -1
    property int tick: 0
    // Model changes come in bursts (a window title ticking, several rows at once): coalesce them
    // into one rebuild of the slots per event-loop pass instead of one per change.
    function bump() {
        if (!tickTimer.running) {
            tickTimer.start()
        }
    }
    Timer {
        id: tickTimer
        interval: 0
        onTriggered: root.tick++
    }

    // ---------------------------------------------------------------- models

    // One launcher model per pin. Windows are filtered out (bogus screen) so they never
    // replace the launcher. A starting app briefly swaps its launcher for a startup row;
    // that row has the same icon and app id, and the last known icon is kept regardless.
    Instantiator {
        id: pinModels
        model: root.pins
        // A pin's first refresh runs while it's still being created, when objectAt() can't
        // return it yet; rebuild the slots once it has actually been added (or removed).
        onObjectAdded: root.tick++
        onObjectRemoved: root.tick++

        delegate: QtObject {
            id: pinModel
            required property string modelData
            property int launcher: -1
            property int anyRow: -1
            property var icon: ""
            property string name: ""
            property string appId: ""
            property string url: ""
            // False for a pin whose app isn't installed; the dock leaves it out. Plasma still
            // makes a placeholder row for a missing .desktop file, but it has no app id.
            readonly property bool available: appId.length > 0

            function refresh() {
                const A = TaskManager.AbstractTasksModel
                let l = -1
                let any = -1
                for (let r = 0; r < pinTasks.count; r++) {
                    if (root.role(pinTasks, r, A.IsLauncher) === true) {
                        l = r
                    } else if (any < 0 && root.role(pinTasks, r, A.IsStartup) === true) {
                        any = r
                    }
                }
                launcher = l
                anyRow = l >= 0 ? l : any
                if (anyRow >= 0) {
                    const ic = root.role(pinTasks, anyRow, Qt.DecorationRole)
                    if (ic) {
                        icon = ic
                    }
                    const n = String(root.role(pinTasks, anyRow, Qt.DisplayRole) || "")
                    if (n.length > 0) {
                        name = n
                    }
                    const id = String(root.role(pinTasks, anyRow, A.AppId) || "").toLowerCase()
                    if (id.length > 0) {
                        appId = id
                    }
                    const u = root.plainUrl(root.role(pinTasks, anyRow, A.LauncherUrlWithoutIcon))
                    if (u.length > 0 && u !== url) {
                        url = u
                        root.requestActions(u)
                    }
                }
                root.bump()
            }

            property TaskManager.TasksModel tasks: TaskManager.TasksModel {
                id: pinTasks
                sortMode: TaskManager.TasksModel.SortManual
                groupMode: TaskManager.TasksModel.GroupDisabled
                separateLaunchers: true
                launchInPlace: false
                taskReorderingEnabled: false
                filterByVirtualDesktop: false
                filterByActivity: false
                filterByScreen: true
                screenGeometry: Qt.rect(-100000, -100000, 1, 1)
            }

            property Connections watcher: Connections {
                target: pinTasks
                function onCountChanged() { pinModel.refresh() }
                function onDataChanged() { pinModel.refresh() }
                function onModelReset() { pinModel.refresh() }
                function onRowsInserted() { pinModel.refresh() }
                function onRowsRemoved() { pinModel.refresh() }
            }

            Component.onCompleted: {
                pinTasks.launcherList = [pinModel.modelData]
                pinModel.refresh()
            }
        }
    }

    // Windows only, from every screen, so open/focused state is the same on every dock.
    TaskManager.TasksModel {
        id: tasksModel
        sortMode: TaskManager.TasksModel.SortDisabled
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
    }
    readonly property var windowsModel: tasksModel

    Connections {
        target: tasksModel
        function onCountChanged() { root.bump() }
        function onDataChanged() { root.bump() }
        function onModelReset() { root.bump() }
        function onRowsInserted() { root.bump() }
        function onRowsRemoved() { root.bump() }
        function onRowsMoved() { root.bump() }
    }

    function role(model, row, r) {
        return model.data(model.index(row, 0), r)
    }

    function plainUrl(url) {
        return String(url || "").split("?")[0]
    }

    // The task model sometimes reports no icon for a window even though the app is
    // installed (KWin maps the window to its .desktop file, but the app data lookup can
    // miss). It may also hand over a generic platform mark instead; those are not the
    // app's icon. Most desktop files name their icon after the app id without the
    // .desktop suffix (ai.opencode.desktop -> ai.opencode), so try that next.
    function iconFor(icon, appId) {
        const generic = ["wayland", "x11", "xorg", "application-x-executable"]
        if (typeof icon === "string") {
            const ic = icon.trim()
            if (ic.length > 0 && generic.indexOf(ic.toLowerCase()) === -1) {
                return ic
            }
        } else if (icon) {
            const desc = String(icon)
            if (desc.indexOf("QIcon(null)") === -1) {
                const m = desc.match(/QIcon\("([^"]+)"/)
                if (!m || generic.indexOf(m[1].toLowerCase()) === -1) {
                    return icon
                }
            }
        }
        return String(appId || "").replace(/\.desktop$/, "")
    }

    // Same idea for the name: when all the model offers is the raw app id, prefer the
    // window title and finally the id without its .desktop suffix.
    function nameFor(name, title, appId) {
        const n = String(name || "")
        const id = String(appId || "")
        if (n.length > 0 && n.toLowerCase() !== id.toLowerCase()) {
            return n
        }
        const t = String(title || "")
        if (t.length > 0) {
            return t
        }
        return id.replace(/\.desktop$/, "")
    }

    function windowId(row) {
        return String((role(tasksModel, row, TaskManager.AbstractTasksModel.WinIdList) || [])[0] || "")
    }

    // Slots and window rows shift whenever an app opens or closes, so anything that acts
    // later (menu items, previews) remembers a stable key and looks the position up then.
    function slotIndex(key) {
        return key ? slots.findIndex(s => s.key === key) : -1
    }

    function windowRow(id) {
        if (!id) {
            return -1
        }
        for (let r = 0; r < tasksModel.count; r++) {
            if (windowId(r) === id) {
                return r
            }
        }
        return -1
    }

    // Per slot: launcher row, icon, name, app id, and the window rows with their state.
    // Installed pins come first in their fixed order; unpinned open apps follow, one each.
    readonly property var slots: {
        if (tick < 0) { // never true; makes the list rebuild whenever tick changes
            return []
        }
        const A = TaskManager.AbstractTasksModel
        const out = []
        for (let i = 0; i < pins.length; i++) {
            const pm = pinModels.objectAt(i)
            if (!pm || !pm.available || (pm.appId && out.some(s => s.appId === pm.appId))) {
                continue
            }
            out.push({ key: pm.appId, pinIndex: i, pinned: true, launcher: pm.launcher,
                       icon: iconFor(pm.icon, pm.appId), name: nameFor(pm.name, "", pm.appId),
                       appId: pm.appId, url: pm.url || pins[i], windows: [], active: -1, visible: -1, minimized: -1 })
        }
        for (let r = 0; r < tasksModel.count; r++) {
            if (role(tasksModel, r, A.IsWindow) !== true) {
                continue
            }
            const appId = String(role(tasksModel, r, A.AppId) || "").toLowerCase()
            let pos = appId.length > 0 ? out.findIndex(s => s.appId === appId) : -1
            if (pos < 0) {
                if (!showOpenApps) {
                    continue
                }
                out.push({ key: appId || ("window:" + windowId(r)), pinIndex: -1, pinned: false, launcher: -1,
                           icon: iconFor(role(tasksModel, r, Qt.DecorationRole), appId),
                           name: nameFor(role(tasksModel, r, A.AppName), role(tasksModel, r, Qt.DisplayRole), appId),
                           appId: appId || ("window:" + windowId(r)),
                           url: plainUrl(role(tasksModel, r, A.LauncherUrlWithoutIcon)),
                           windows: [], active: -1, visible: -1, minimized: -1 })
                pos = out.length - 1
            }
            const s = out[pos]
            s.windows.push(r)
            if (role(tasksModel, r, A.IsActive) === true) {
                s.active = r
            } else if (role(tasksModel, r, A.IsMinimized) === true) {
                if (s.minimized < 0) {
                    s.minimized = r
                }
            } else if (s.visible < 0) {
                s.visible = r
            }
        }
        return out
    }

    // Troubleshooting and tests: log the apps the dock shows, in order ("+" = not pinned).
    readonly property bool debugLog: Plasmoid.configuration.debugLog
    function logSlots() {
        if (debugLog) {
            console.info("glossydock-slots:", Plasmoid.id, slots.map(s => (s.pinned ? "" : "+") + (s.name || s.appId)).join(" | "))
        }
    }
    onSlotsChanged: {
        logSlots()
        logDrawn()
        measureIcons()
    }

    // Layout decisions and optional features, for troubleshooting and tests.
    readonly property string layoutState: "alone=" + aloneInPanel + " iconSize=" + iconSize
        + " trailingGap=" + trailingGap + " vertical=" + vertical
        + " configure=" + (Plasmoid.internalAction("configure") !== null)
        + " editPanel=" + (!!Plasmoid.containment && Plasmoid.containment.internalAction("configure") !== null)
        + " dbus=" + (kwin.status === Loader.Ready) + " actions=" + (actionRunner.status === Loader.Ready)
    onLayoutStateChanged: {
        if (debugLog) {
            console.info("glossydock-layout:", Plasmoid.id, layoutState)
        }
    }

    // The size each icon is drawn at (after evening out built-in padding).
    function logDrawn() {
        if (debugLog) {
            console.info("glossydock-drawn:", Plasmoid.id, slots.map(s => (s.name || s.appId) + "=" + drawnSize(s)).join(" | "))
        }
    }
    onFillTickChanged: logDrawn()
    onEvenIconSizesChanged: {
        measureIcons()
        logDrawn()
    }

    // Test hook (debugLog only): open a slot's menu or preview, set hover, or close popups.
    readonly property string debugAction: Plasmoid.configuration.debugAction
    onDebugActionChanged: {
        if (!debugLog || !debugAction) {
            return
        }
        const [verb, arg, arg2] = debugAction.split("#")[0].split(":")
        const i = parseInt(arg)
        const cell = repeater.itemAt(i)
        if (verb === "menu" && cell) {
            openMenu(i, cell)
        } else if (verb === "preview" && cell) {
            cell.showToolTip()
        } else if (verb === "drag" && slots[i]) {
            // The same path as a real drag, from slot i to slot arg2.
            dragKey = slots[i].key
            dragOffset = (parseInt(arg2) - i) * pitch
            finishDrag()
        } else if ((verb === "pin" || verb === "unpin") && slots[i]) {
            setPinned(i, verb === "pin") // the menu's Pin to Dock / Unpin from Dock
        } else if (verb === "hover") {
            hoverIndex = isNaN(i) ? -1 : i
        } else if (verb === "close") {
            menu.visible = false
            hoverIndex = -1
            for (let j = 0; j < repeater.count; j++) {
                repeater.itemAt(j).hideImmediately()
            }
        }
        console.info("glossydock-debug:", Plasmoid.id, debugAction)
    }
    onSlotCountChanged: hoverIndex = -1

    // ---------------------------------------------------------------- even icon sizes

    // How much of its box each icon's artwork fills, per app and size ("key@size" -> 0..1].
    // Icons with built-in transparent padding are drawn larger so all icons look alike.
    property var iconFill: ({})
    property int fillTick: 0
    readonly property real maxIconBoost: 1.3

    IconFitter {
        id: fitter
        onMeasured: (key, fill) => {
            root.iconFill[key] = fill
            root.fillTick++
            if (root.debugLog) {
                console.info("glossydock-fit:", Plasmoid.id, key.split("@")[0], fill.toFixed(3))
            }
        }
    }

    function fillKey(s) {
        return s.key + "@" + iconSize
    }

    function measureIcons() {
        if (!evenIconSizes) {
            return
        }
        for (const s of slots) {
            const k = fillKey(s)
            if (s.icon && iconFill[k] === undefined) {
                iconFill[k] = -1 // queued
                fitter.measure(k, s.icon, iconSize)
            }
        }
    }
    onIconSizeChanged: {
        measureIcons()
        logDrawn()
    }

    // Size to draw an icon at so its artwork matches a full-bleed icon of iconSize.
    function drawnSize(s) {
        if (fillTick < 0 || !evenIconSizes || !s || !s.key) {
            return iconSize
        }
        const fill = iconFill[fillKey(s)]
        if (!(fill > 0) || fill >= 0.98) {
            return iconSize
        }
        return Math.round(iconSize * Math.min(maxIconBoost, 1 / fill))
    }
    onDebugLogChanged: logSlots()

    // ---------------------------------------------------------------- actions

    function scaleFor(i) {
        if (dragIndex >= 0) {
            return i === dragIndex ? hoverScale : 1 // the dragged icon stays "lifted"
        }
        if (hoverIndex < 0) {
            return 1
        }
        const d = Math.abs(hoverIndex - i)
        return d === 0 ? hoverScale : d === 1 ? neighbourScale : 1
    }

    // Tell KWin where each window's icon is, for the minimize animation.
    function publishGeometry(i) {
        const s = slots[i]
        const cell = repeater.itemAt(i)
        if (!s || !cell) {
            return
        }
        const p = cell.iconItem.mapToGlobal(0, 0)
        const rect = Qt.rect(p.x, p.y, iconSize, iconSize)
        for (const r of s.windows) {
            tasksModel.requestPublishDelegateGeometry(tasksModel.index(r, 0), rect, cell.iconItem)
        }
    }

    function pinModelFor(s) {
        return s && s.pinIndex >= 0 ? pinModels.objectAt(s.pinIndex) : null
    }

    function launch(i) {
        const s = slots[i]
        const pm = pinModelFor(s)
        if (pm && pm.launcher >= 0) {
            pm.tasks.requestActivate(pm.tasks.index(pm.launcher, 0))
        }
    }

    // Left click: closed -> launch, background -> raise, focused -> minimize, minimized -> restore.
    function toggle(i) {
        const s = slots[i]
        if (!s) {
            return
        }
        publishGeometry(i)
        if (s.active >= 0) {
            tasksModel.requestToggleMinimized(tasksModel.index(s.active, 0))
        } else if (s.visible >= 0) {
            tasksModel.requestActivate(tasksModel.index(s.visible, 0))
        } else if (s.minimized >= 0) {
            tasksModel.requestActivate(tasksModel.index(s.minimized, 0))
        } else {
            launch(i)
        }
    }

    // Menu "Open": launch when closed, otherwise bring it forward.
    function open(i) {
        const s = slots[i]
        if (!s) {
            return
        }
        publishGeometry(i)
        const r = s.active >= 0 ? s.active : s.visible >= 0 ? s.visible : s.minimized
        if (r >= 0) {
            tasksModel.requestActivate(tasksModel.index(r, 0))
        } else {
            launch(i)
        }
    }

    function newWindow(i) {
        const s = slots[i]
        const pm = pinModelFor(s)
        if (pm && pm.anyRow >= 0) {
            pm.tasks.requestNewInstance(pm.tasks.index(pm.anyRow, 0))
        } else if (s && s.windows.length > 0) {
            tasksModel.requestNewInstance(tasksModel.index(s.windows[0], 0))
        }
    }

    function closeAll(i) {
        const s = slots[i]
        if (!s) {
            return
        }
        const indexes = s.windows.map(r => tasksModel.index(r, 0))
        for (const idx of indexes) {
            tasksModel.requestClose(idx)
        }
    }

    // Preview cards act later (on click), so they name windows by id, not by row.
    function activateWindowById(id) {
        const r = windowRow(id)
        if (r >= 0) {
            tasksModel.requestActivate(tasksModel.index(r, 0))
        }
    }

    function closeWindowById(id) {
        const r = windowRow(id)
        if (r >= 0) {
            tasksModel.requestClose(tasksModel.index(r, 0))
        }
    }

    // Assigning to Plasmoid.configuration only changes it in memory: without writeConfig()
    // the change is lost at the next Plasma restart. (The settings window saves on its own.)
    function savePins(list) {
        Plasmoid.configuration.launchers = list.join(",")
        Plasmoid.configuration.writeConfig()
    }

    function setPinned(i, pinned) {
        const s = slots[i]
        if (!s) {
            return
        }
        const list = pins.slice()
        if (pinned) {
            if (!s.url || list.indexOf(s.url) >= 0) {
                return
            }
            list.push(s.url)
        } else if (s.pinIndex >= 0) {
            // Also drop other entries for the same app (e.g. "Browser" and the browser's own
            // launcher), which the dock shows only once.
            const keep = pins.filter((pin, k) => {
                const pm = pinModels.objectAt(k)
                return k !== s.pinIndex && !(pm && pm.appId && pm.appId === s.appId)
            })
            list.splice(0, list.length, ...keep)
        }
        savePins(list)
    }

    // ---------------------------------------------------------------- optional services
    // Each of these imports a module some systems may lack. Loading them separately means
    // a missing module only disables that feature instead of breaking the whole dock.

    Loader {
        id: kwin
        source: "DBusBridge.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("Glossy Dock: the Plasma D-Bus QML module is missing; window peek, Show all windows, dock height and shared settings are off")
            }
        }
    }

    // ---------------------------------------------------------------- drag to reorder
    // Dragging a pinned icon moves it among the pins; dragging an open, unpinned app onto the
    // pins pins it there. The drag remembers the app by key (slots shift as apps open and
    // close) and changes the pin list only on release; until then icons just move on screen.

    property string dragKey: ""
    property real dragOffset: 0 // pointer travel along the dock since the drag started
    readonly property int dragIndex: slotIndex(dragKey)
    readonly property int pinnedCount: slots.filter(s => s.pinned).length
    // Where the dragged icon would land: a slot index, or -1 for "back where it was".
    readonly property int dropIndex: {
        if (dragIndex < 0) {
            return -1
        }
        const raw = Math.round(dragIndex + dragOffset / pitch)
        if (slots[dragIndex].pinned) {
            return Math.max(0, Math.min(pinnedCount - 1, raw))
        }
        return raw >= 0 && raw < pinnedCount ? raw : -1 // open apps pin only when dropped on the pins
    }

    function canDrag(s) {
        return !!s && (s.pinned || !!s.url)
    }

    // How far a slot moves aside while another icon is dragged over it.
    function dragShift(i) {
        if (dragIndex < 0 || dropIndex < 0 || i === dragIndex) {
            return 0
        }
        if (slots[dragIndex].pinned) {
            if (dragIndex < dropIndex && i > dragIndex && i <= dropIndex) {
                return -pitch
            }
            if (dragIndex > dropIndex && i >= dropIndex && i < dragIndex) {
                return pitch
            }
            return 0
        }
        return i >= dropIndex && i < pinnedCount ? pitch : 0
    }

    function cancelDrag() {
        dragKey = ""
        dragOffset = 0
    }

    function finishDrag() {
        const from = dragIndex
        const to = dropIndex
        const s = slots[from]
        cancelDrag()
        if (!s || to < 0 || (s.pinned && to === from)) {
            return
        }
        const list = pins.slice()
        if (s.pinned) {
            const moved = list.splice(s.pinIndex, 1)[0]
            list.splice(slots[to].pinIndex, 0, moved)
        } else {
            if (!s.url || list.indexOf(s.url) >= 0) {
                return
            }
            list.splice(slots[to].pinIndex, 0, s.url)
        }
        savePins(list)
    }

    // ---------------------------------------------------------------- shared settings
    // With "Use these settings on all docks" on, a change to any look-and-size setting is
    // copied to every other Glossy Dock that has the option on too; a dock with it off neither
    // sends nor receives. Pins, "show open apps" and the option itself stay per dock. Docks that
    // already have the value are left alone, so the copy doesn't bounce back and forth.

    readonly property var sharedKeys: ["iconSize", "evenIconSizes", "iconSpacing", "zoomPercent",
        "neighbourZoomPercent", "dockHeight", "showLabels", "showNameTooltips", "showPreviews",
        "peekWindows", "dimMinimized", "glassBar", "glassTint", "glassRadius", "launcherButton",
        "launcherIcon"]

    function shareSettings(keys) {
        if (!Plasmoid.configuration.syncAllDocks || !kwin.item || !inPanel) {
            return
        }
        const values = {}
        for (const key of keys) {
            values[key] = Plasmoid.configuration[key]
        }
        kwin.item.evaluateScript(
            "var values = " + JSON.stringify(values) + ";\n"
            + "panels().forEach(function (p) {\n"
            + "  p.widgets('" + Plasmoid.pluginName + "').forEach(function (w) {\n"
            + "    if (w.id == " + Plasmoid.id + ") { return; }\n"
            + "    w.currentConfigGroup = ['General'];\n"
            + "    if (String(w.readConfig('syncAllDocks', true)) === 'false') { return; }\n"
            + "    for (var key in values) {\n"
            + "      if (String(w.readConfig(key)) !== String(values[key])) { w.writeConfig(key, values[key]); }\n"
            + "    }\n"
            + "  });\n"
            + "});")
    }

    // One watcher per shared setting (changes from the settings page, scripts, or another dock).
    Instantiator {
        model: root.sharedKeys.concat(["syncAllDocks"])
        delegate: QtObject {
            id: watch
            required property string modelData
            readonly property var value: Plasmoid.configuration[modelData]
            onValueChanged: {
                // Turning sharing on copies everything; any other change copies just itself.
                root.shareSettings(watch.modelData === "syncAllDocks" ? root.sharedKeys : [watch.modelData])
            }
        }
    }

    // "Dock height" setting: resize this dock's panel when the setting changes (not at
    // start-up, so a height changed later in Plasma's own panel editor is left alone).
    readonly property int dockHeight: Plasmoid.configuration.dockHeight
    onDockHeightChanged: {
        if (dockHeight > 0 && inPanel && kwin.item) {
            kwin.item.setPanelThickness(Plasmoid.id, dockHeight)
        }
    }

    // Window peek: KWin hides every other window while a preview is hovered.
    function highlight(ids) {
        if (kwin.item && (peekWindows || ids.length === 0)) {
            kwin.item.highlightWindows(ids)
        }
    }

    function windowView(ids) {
        if (kwin.item) {
            kwin.item.showWindows(ids)
        }
    }

    function openLauncher() {
        if (kwin.item) {
            kwin.item.activateLauncherMenu()
        }
    }

    // ---------------------------------------------------------------- glass bar
    // With "glassBar" on, the dock draws its own frosted bar in its panel. The panel's
    // background images (from the Plasma style) are faded out but stay in place: their
    // shape still sets the panel's blur region and shadow, and Plasma positions the
    // applets inside them. The glass follows the floating background's geometry, so it
    // moves with the panel when it floats or docks. Turning the setting off, or removing
    // the dock, puts the panel's own background back.
    //
    // This reaches into Plasma's panel view (views/Panel.qml), which isn't public API; if
    // a future Plasma changes it, the panel is simply left with its normal background.

    property Item panelView: null
    property Item glassItem: null
    // each frame's own opacity before the glass bar faded it, so turning it off restores that
    property var savedFrameOpacity: []

    function findPanelView() {
        for (let p = root.parent; p; p = p.parent) {
            if (p.panelMask !== undefined && p.floatingness !== undefined) {
                return p
            }
        }
        return null
    }

    function panelFrames(view) {
        const out = []
        for (const c of view.children) {
            if (c.imagePath !== undefined && String(c.imagePath).indexOf("panel-background") >= 0) {
                out.push(c)
            }
        }
        return out
    }

    function applyGlass() {
        if (!inPanel) {
            return
        }
        if (!panelView) {
            panelView = findPanelView()
            if (!panelView) {
                if (glassBar) {
                    glassRetry.restart() // the panel view isn't attached yet at start-up
                }
                return
            }
        }
        const frames = panelFrames(panelView)
        if (glassBar) {
            // The floating background is the one the others (and the applets) anchor to;
            // it's the largest, as the two hidden measuring frames have no size.
            let target = null
            for (const f of frames) {
                if (!target || f.width * f.height > target.width * target.height) {
                    target = f
                }
                if (!savedFrameOpacity.some(e => e.frame === f)) {
                    savedFrameOpacity.push({ frame: f, opacity: f.opacity })
                }
                f.opacity = 0
            }
            if (!glassItem && target) {
                glassItem = glassComponent.createObject(panelView, { target: target, dock: root })
            }
        } else {
            restoreGlass(frames)
        }
        logGlass()
    }

    function restoreGlass(frames) {
        const view = panelView
        for (const f of frames || []) {
            // The opaque backgrounds fade in and out with the panel's opacity (re-bound when this
            // Plasma still has that property); everything else gets back the opacity it had.
            const saved = savedFrameOpacity.find(e => e.frame === f)
            if (String(f.imagePath).indexOf("solid/") === 0 && view && view.panelOpacity !== undefined) {
                f.opacity = Qt.binding(() => view.panelOpacity)
            } else {
                f.opacity = saved ? saved.opacity : 1
            }
        }
        savedFrameOpacity = []
        if (glassItem) {
            glassItem.destroy()
            glassItem = null
        }
    }

    function logGlass() {
        if (debugLog) {
            console.info("glossydock-glass:", Plasmoid.id, "on=" + glassBar, "panel=" + !!panelView,
                         "drawn=" + !!glassItem, glassItem ? (glassItem.width + "x" + glassItem.height + " r=" + glassItem.radius) : "")
        }
    }

    onGlassBarChanged: applyGlass()
    Component.onCompleted: applyGlass()
    Component.onDestruction: {
        highlight([])
        if (panelView) {
            restoreGlass(panelFrames(panelView))
        }
    }

    Timer {
        id: glassRetry
        interval: 500
        property int tries: 0
        onTriggered: {
            if (++tries <= 20) {
                root.applyGlass()
            }
        }
    }

    Component {
        id: glassComponent
        PanelGlass {}
    }

    Loader {
        id: actionRunner
        source: "ActionRunner.qml"
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("Glossy Dock: the Plasma5Support QML module is missing; apps' own actions won't be in the menu")
            }
        }
    }

    Connections {
        target: actionRunner.item
        function onListed(url, actions) {
            root.actionCache[url] = actions
            const p = root.pendingMenu
            if (p && p.url === url) {
                root.pendingMenu = null
                pendingMenuTimer.stop()
                root.showMenu(root.slotIndex(p.key), p.parent)
            }
        }
    }

    // App actions ("Desktop Action" entries of the .desktop file), cached per launcher.
    property var actionCache: ({})
    property var pendingMenu: null

    function requestActions(url) {
        if (url && actionRunner.item && actionCache[url] === undefined) {
            actionRunner.item.list(url)
        }
    }

    function runAction(url, actionId) {
        if (actionRunner.item) {
            actionRunner.item.run(url, actionId)
        }
    }

    // Never leave the user waiting: open the menu without app actions if they're slow.
    Timer {
        id: pendingMenuTimer
        interval: 300
        onTriggered: {
            const p = root.pendingMenu
            root.pendingMenu = null
            if (p) {
                root.showMenu(root.slotIndex(p.key), p.parent)
            }
        }
    }

    // ---------------------------------------------------------------- window previews

    // Which app the preview popup belongs to, and how many slots currently show it (the
    // shared popup can briefly be "shown" by two slots while moving between icons).
    property string previewKey: ""
    property int previewsShowing: 0
    readonly property bool previewShown: previewsShowing > 0
    readonly property int previewIndex: tick >= 0 ? slotIndex(previewKey) : -1
    readonly property var previewWindows: {
        if (tick < 0) { // never true; recompute whenever tick changes
            return []
        }
        const A = TaskManager.AbstractTasksModel
        const s = slots[previewIndex]
        if (!s) {
            return []
        }
        return s.windows.map(r => ({
            row: r,
            uuid: windowId(r),
            title: String(role(tasksModel, r, Qt.DisplayRole) || ""),
            minimized: role(tasksModel, r, A.IsMinimized) === true,
            active: role(tasksModel, r, A.IsActive) === true
        }))
    }
    readonly property var previewIcon: (slots[previewIndex] || { icon: "" }).icon

    function closePreview() {
        highlight([])
        const cell = repeater.itemAt(previewIndex)
        if (cell) {
            cell.hideImmediately()
        }
    }

    // One preview body shared by every slot; the tooltip reparents it into its popup.
    property Item previewPanel: WindowPreviews {
        dock: root
    }


    // ---------------------------------------------------------------- the dock

    // Shown only when there is nothing to show yet, so the dock never collapses to nothing.
    Kirigami.Icon {
        visible: root.slotCount === 0 && !root.launcherButton
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        source: Plasmoid.icon
        opacity: 0.4
    }

    // Launcher button: opens the desktop's app launcher (whatever Meta opens), followed by a
    // divider that sets it off from the apps.
    PlasmaCore.ToolTipArea {
        id: launcherCell
        visible: root.launcherButton
        readonly property bool hovered: launcherMouse.containsMouse
        x: 0
        y: 0
        width: root.vertical ? root.width : root.iconSize + (root.slotCount > 0 ? root.dividerGap : 0)
        height: root.vertical ? root.iconSize + (root.slotCount > 0 ? root.dividerGap : 0) : root.height
        location: Plasmoid.location
        mainText: i18n("Applications")
        active: !menu.visible && root.dragKey === ""

        Accessible.role: Accessible.Button
        Accessible.name: i18n("Applications")
        Accessible.onPressAction: root.openLauncher()

        Kirigami.Icon {
            // Rendered at the zoomed size and scaled down at rest, like the app icons.
            // Launcher logos are usually flat glyphs, which look smaller than app tiles of the
            // same box; draw them at the full icon size.
            readonly property int drawn: root.iconSize
            readonly property int full: Math.ceil(drawn * root.hoverScale)
            width: full
            height: full
            x: root.vertical ? Math.round((parent.width - full) / 2) : Math.round((root.iconSize - full) / 2)
            y: root.vertical ? Math.round((root.iconSize - full) / 2) : root.iconCrossStart + Math.round((root.iconSize - full) / 2)
            source: Plasmoid.configuration.launcherIcon || "start-here-kde-symbolic"
            roundToIconSize: false
            animated: false
            smooth: true
            scale: (launcherCell.hovered ? root.hoverScale : 1) * drawn / full
            Behavior on scale {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
        }

        MouseArea {
            id: launcherMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                launcherCell.hideImmediately()
                root.openLauncher()
            }
        }
    }

    Rectangle {
        visible: root.launcherButton && root.slotCount > 0
        readonly property int length: Math.round(root.iconSize * 0.62)
        width: root.vertical ? length : 1
        height: root.vertical ? 1 : length
        x: root.vertical ? Math.round((root.width - length) / 2) : root.iconSize + root.dividerGap
        y: root.vertical ? root.iconSize + root.dividerGap : root.iconCrossStart + Math.round((root.iconSize - length) / 2)
        color: Kirigami.Theme.textColor
        opacity: 0.22
    }

    Repeater {
        id: repeater
        model: root.slotCount

        // Each slot covers its icon plus half the gap on either side, so hover and clicks
        // have no dead space between icons.
        delegate: PlasmaCore.ToolTipArea {
            id: cell
            required property int index

            readonly property var st: root.slots[index] || ({ windows: [], active: -1, visible: -1, icon: "", name: "" })
            readonly property bool isOpen: st.windows.length > 0
            readonly property bool isActive: st.active >= 0
            readonly property bool isMinimized: isOpen && st.active < 0 && st.visible < 0
            readonly property bool usePreview: isOpen && root.showPreviews
            readonly property bool isDragged: root.dragIndex === index
            readonly property real slotStart: index === 0 ? root.lead : root.lead + index * root.pitch - root.gap / 2
            readonly property real slotEnd: index === root.slotCount - 1 ? root.dockLength : root.lead + index * root.pitch + root.itemLength + root.gap / 2
            // The icon's box: where the icon sits, what names, indicators and the minimize
            // animation line up with. The drawn icon may be larger (see drawnSize).
            property alias iconItem: iconBox

            x: root.vertical ? 0 : slotStart
            y: root.vertical ? slotStart : 0
            width: root.vertical ? root.width : slotEnd - slotStart
            height: root.vertical ? slotEnd - slotStart : root.height

            // While dragging, the dragged icon follows the pointer and the others slide aside.
            z: isDragged ? 10 : 0
            transform: Translate {
                readonly property real shift: cell.isDragged ? root.dragOffset : root.dragShift(cell.index)
                x: root.vertical ? 0 : shift
                y: root.vertical ? shift : 0
                Behavior on x {
                    enabled: !cell.isDragged
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
                Behavior on y {
                    enabled: !cell.isDragged
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
            }

            Accessible.role: Accessible.Button
            Accessible.name: st.name
            Accessible.onPressAction: root.toggle(index)

            location: Plasmoid.location
            interactive: usePreview
            timeout: usePreview ? -1 : 4000
            active: !menu.visible && root.dragKey === "" && (usePreview || (root.showNames && !root.showLabels && st.name.length > 0))
            mainItem: usePreview ? root.previewPanel : null
            mainText: usePreview ? "" : st.name
            property bool showingPreview: false
            onAboutToShow: {
                if (usePreview) {
                    root.previewKey = st.key
                }
            }
            onToolTipVisibleChanged: toolTipVisible => {
                const now = toolTipVisible && usePreview
                if (now !== showingPreview) {
                    showingPreview = now
                    root.previewsShowing += now ? 1 : -1
                }
                if (!toolTipVisible) {
                    root.highlight([])
                }
            }
            Component.onDestruction: {
                if (showingPreview) {
                    root.previewsShowing -= 1
                }
            }

            onXChanged: root.publishGeometry(index)
            onYChanged: root.publishGeometry(index)

            Item {
                id: iconBox
                readonly property real along: root.lead + cell.index * root.pitch - cell.slotStart
                x: root.vertical ? Math.round((parent.width - width) / 2) : along
                y: root.vertical ? along : root.iconCrossStart
                width: root.iconSize
                height: root.iconSize
            }

            Kirigami.Icon {
                id: icon
                // Size the icon appears at when not hovered (larger than the box for icons
                // with built-in padding, see drawnSize).
                readonly property int drawn: root.drawnSize(cell.st)
                // Rendered at its fully zoomed size and scaled down when not hovered:
                // shrinking a sharp image stays sharp, while stretching a small one for the
                // zoom made hovered icons look blurry.
                readonly property int full: Math.ceil(drawn * root.hoverScale)
                width: full
                height: full
                x: iconBox.x + Math.round((root.iconSize - full) / 2)
                // With names under the icons they grow upward from their bottom edge, so keep
                // that edge where an unscaled icon of size `drawn` would have it.
                y: root.showLabels
                    ? iconBox.y + Math.round((root.iconSize + drawn) / 2) - full
                    : iconBox.y + Math.round((root.iconSize - full) / 2)
                source: cell.st.icon
                // Draw at the real size; rounding to a standard icon size (22, 32...) would
                // shrink a 29px icon to 22.
                roundToIconSize: false
                animated: false
                smooth: true
                opacity: root.dimMinimized && cell.isMinimized ? 0.5 : 1
                transformOrigin: root.showLabels ? Item.Bottom : Item.Center
                scale: root.scaleFor(cell.index) * drawn / full
                Behavior on scale {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
            }

            PlasmaComponents3.Label {
                visible: root.showLabels
                width: root.vertical ? parent.width - 4 : root.pitch - 2
                x: root.vertical ? 2 : Math.round(iconBox.x + (root.iconSize - width) / 2)
                y: iconBox.y + root.iconSize + root.labelGap
                height: root.labelBlock - root.labelGap
                text: cell.st.name
                font: Kirigami.Theme.smallFont
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                maximumLineCount: 1
                opacity: root.dimMinimized && cell.isMinimized ? 0.5 : 0.9
            }

            // Open indicator, on the side of the icon that faces the screen edge:
            // short = open, long and bright = focused, faint = minimized.
            // On the glass bar: rounded marks, 3px thick, kept at least 3px off the bar's edge,
            // and the focused app's mark is an accent-coloured pill.
            Rectangle {
                readonly property int thick: root.glassBar ? 3 : 2
                readonly property int edgeRoom: root.glassBar ? 3 : 0
                property real length: cell.isActive
                    ? Math.round(root.iconSize * (root.glassBar ? 0.38 : 0.48))
                    : (root.glassBar ? 5 : Math.max(4, Math.round(root.iconSize * 0.17)))
                readonly property int edge: Plasmoid.location
                visible: cell.isOpen
                width: root.vertical ? thick : length
                height: root.vertical ? length : thick
                x: root.vertical
                    ? (edge === PlasmaCore.Types.LeftEdge
                        ? Math.max(edgeRoom, iconBox.x - thick - 2)
                        : Math.min(parent.width - thick - edgeRoom, iconBox.x + root.iconSize + 2))
                    : Math.round(iconBox.x + (root.iconSize - width) / 2)
                y: root.vertical
                    ? Math.round(iconBox.y + (root.iconSize - height) / 2)
                    : (edge === PlasmaCore.Types.TopEdge
                        ? Math.max(edgeRoom, iconBox.y - thick - 2)
                        : Math.min(parent.height - thick - edgeRoom, iconBox.y + root.iconSize + root.crossLabel + 2))
                radius: root.glassBar ? thick / 2 : 1
                color: root.glassBar && cell.isActive ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                opacity: cell.isActive ? 1 : cell.isMinimized ? 0.35 : (root.glassBar ? 0.5 : 0.6)
                Behavior on length {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                // Keep the drag even when the pointer leaves the panel.
                preventStealing: true
                property point pressPoint
                property bool dragging: false
                property bool suppressClick: false

                onPressed: mouse => {
                    pressPoint = mapToItem(root, mouse.x, mouse.y)
                    suppressClick = false
                }
                onPositionChanged: mouse => {
                    if (!pressed || !(mouse.buttons & Qt.LeftButton)) {
                        return
                    }
                    // In dock coordinates, so moving the dragged icon doesn't feed back.
                    const p = mapToItem(root, mouse.x, mouse.y)
                    const travel = root.vertical ? p.y - pressPoint.y : p.x - pressPoint.x
                    if (!dragging && Math.abs(travel) >= Qt.styleHints.startDragDistance && root.canDrag(cell.st)) {
                        dragging = true
                        cell.hideImmediately()
                        root.hoverIndex = -1
                        root.dragKey = cell.st.key
                    }
                    if (dragging) {
                        root.dragOffset = travel
                    }
                }
                onReleased: {
                    if (dragging) {
                        dragging = false
                        suppressClick = true // a drag is not a click
                        root.finishDrag()
                    }
                }
                onCanceled: {
                    if (dragging) {
                        dragging = false
                        root.cancelDrag()
                    }
                }
                onEntered: root.hoverIndex = cell.index
                onExited: {
                    if (root.hoverIndex === cell.index) {
                        root.hoverIndex = -1
                    }
                }
                onClicked: mouse => {
                    if (suppressClick) {
                        suppressClick = false
                        return
                    }
                    cell.hideImmediately()
                    if (mouse.button === Qt.RightButton) {
                        root.openMenu(cell.index, cell)
                    } else if (mouse.button === Qt.MiddleButton) {
                        root.newWindow(cell.index)
                    } else {
                        root.toggle(cell.index)
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- right-click menu

    DockMenu {
        id: menu
        popupDirection: root.popupEdge
    }

    function openMenu(i, parent) {
        const s = slots[i]
        if (!s) {
            return
        }
        if (s.url && actionRunner.item && actionCache[s.url] === undefined) {
            pendingMenu = { key: s.key, url: s.url, parent: parent }
            requestActions(s.url)
            pendingMenuTimer.restart()
            return
        }
        showMenu(i, parent)
    }

    function showMenu(i, parent) {
        const s = slots[i]
        if (!s) {
            return
        }
        const A = TaskManager.AbstractTasksModel
        const isOpen = s.windows.length > 0
        const rep = s.active >= 0 ? s.active : s.visible >= 0 ? s.visible : s.minimized
        const url = s.url
        const key = s.key
        const repId = rep >= 0 ? windowId(rep) : ""
        const entries = []
        const item = (text, icon, run) => entries.push({ text: text, icon: icon || "", run: run, separator: false })
        const separator = () => entries.push({ text: "", icon: "", run: null, separator: true })
        // Menu items run later; find the app and window again then, by key and window id.
        const forSlot = action => () => {
            const j = root.slotIndex(key)
            if (j >= 0) {
                action(j)
            }
        }
        const forWindow = action => () => {
            const r = root.windowRow(repId)
            if (r >= 0) {
                action(tasksModel.index(r, 0))
            }
        }

        item(i18n("Open"), "", forSlot(j => root.open(j)))
        if (s.pinned || isOpen) {
            item(i18n("New window"), "window-new", forSlot(j => root.newWindow(j)))
        }

        const actions = actionCache[url] || []
        if (actions.length > 0) {
            separator()
            for (const a of actions) {
                item(a.name, a.icon, () => root.runAction(url, a.id))
            }
        }

        if (isOpen && rep >= 0) {
            separator()
            const minimized = role(tasksModel, rep, A.IsMinimized) === true
            const maximized = role(tasksModel, rep, A.IsMaximized) === true
            item(minimized ? i18n("Restore") : i18n("Minimize"), minimized ? "window-restore" : "window-minimize",
                 forWindow(idx => minimized ? tasksModel.requestActivate(idx) : tasksModel.requestToggleMinimized(idx)))
            item(maximized ? i18n("Restore size") : i18n("Maximize"), maximized ? "window-restore" : "window-maximize",
                 forWindow(idx => tasksModel.requestToggleMaximized(idx)))
            if (s.windows.length > 1 && kwin.item) {
                const ids = s.windows.map(r => windowId(r)).filter(id => id.length > 0)
                item(i18n("Show all windows"), "window", () => root.windowView(ids))
            }
        }

        if (s.pinned || url) {
            separator()
            if (s.pinned) {
                item(i18n("Unpin from Dock"), "window-unpin", forSlot(j => root.setPinned(j, false)))
            } else {
                item(i18n("Pin to Dock"), "window-pin", forSlot(j => root.setPinned(j, true)))
            }
        }

        if (isOpen) {
            separator()
            item(s.windows.length > 1 ? i18n("Close all %1 windows", s.windows.length) : i18n("Close"),
                 "window-close", forSlot(j => root.closeAll(j)))
        }

        // The dock fills its whole panel and its menu replaces Plasma's, so offer Plasma's
        // own "configure this widget" and "edit this panel" here.
        const configure = Plasmoid.internalAction("configure")
        const editPanel = Plasmoid.containment ? Plasmoid.containment.internalAction("configure") : null
        if (configure || editPanel) {
            separator()
            if (configure) {
                item(i18n("Configure Glossy Dock…"), "configure", () => configure.trigger())
            }
            if (editPanel) {
                item(i18n("Edit Panel…"), "document-edit", () => editPanel.trigger())
            }
        }

        menu.popup(parent, entries)
    }
}


