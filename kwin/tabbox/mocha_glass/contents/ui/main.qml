// Mocha Glass window switcher: the KWin side (KWin's model and window previews).
// The look lives in SwitcherView.qml, which can also be rendered outside KWin.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            backgroundHints: PlasmaCore.Dialog.NoBackground
            visible: true
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - view.width) / 2
            y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - view.height) / 2

            mainItem: SwitcherView {
                id: view
                focus: true
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                screenWidth: tabBox.screenGeometry.width
                screenHeight: tabBox.screenGeometry.height
                canClose: typeof tabBox.model.close !== "undefined"
                windowLookup: function(winId) {
                    const list = KWin.Workspace.windows || [];
                    const norm = v => String(v || "").replace(/[{}]/g, "").toLowerCase();
                    const needle = norm(winId);
                    if (!needle) return null;
                    for (let i = 0; i < list.length; i++) {
                        const w = list[i];
                        if (w && (w.internalId === winId || norm(w.internalId) === needle)) {
                            return {
                                df: String(w.desktopFileName || ""),
                                cls: String(w.resourceClass || "")
                            };
                        }
                    }
                    return null;
                }
                thumbnail: Component {
                    KWin.WindowThumbnail { wId: parent ? parent.windowId : null }
                }
                onSelected: index => tabBox.currentIndex = index
                onActivated: index => tabBox.model.activate(index)
                onCloseRequested: index => tabBox.model.close(index)
            }

            onSceneGraphError: () => {}   // ignore graphics resets instead of aborting
        }
    }
}
