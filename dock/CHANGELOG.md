# Glossy Dock changelog (before joining mocha-plasma)

Glossy Dock's history as a separate project, up to its import at akanbaz/glossy-dock d5a3644.
Newer changes are in the project's [CHANGELOG.md](../CHANGELOG.md).

## Unreleased at the import

- Optional glass bar ("Draw the dock's own glass bar", off by default): the dock draws its own
  flat glass bar in the colour scheme's colours, with a neutral rim and a crisp gloss along
  its top edge, instead of the Plasma style's panel background. Plasma's blur and shadow
  stay. "glassTint" mixes in the accent colour and "glassRadius" sets its corners
  (automatic by default). On the bar the open-app marks are rounded and kept off its edge,
  and the focused app's mark is an accent pill. Turning it off brings the panel's own
  background back at once.
- Optional launcher button ("Show a launcher button before the apps", off by default): opens
  the desktop's app launcher, like Meta, and is set off from the apps by a thin divider.
- Drag icons to reorder them; drag an open, unpinned app onto the pinned icons to pin it
  there. The dock stays visible while dragging, and a drag is never taken as a click.
- Fixed: pin changes made from the dock itself (Pin to Dock, Unpin from Dock, and now
  dragging) were kept only in memory and lost at the next Plasma restart; they are saved now.
- Fixed: settings-page controls stopped following their setting once clicked, so "Defaults"
  or another dock's shared change could be overwritten on Apply.
- Fixed: preview cards could act on the wrong window if windows opened or closed meanwhile.
- Fixed: app actions were missing for launchers in folders with spaces or non-ASCII names,
  and the helper now works with any POSIX `sh` (e.g. dash).
- A clear warning is logged when an optional feature's module is missing.
- Hover zoom stays sharp: icons are rendered at their zoomed size and scaled down at rest,
  instead of being stretched (and blurred) when hovered.
- "Use these settings on all docks" (on by default): changing size, spacing,
  magnification, names or behaviour on one dock applies it to every Glossy Dock. Pins and
  "Show open apps" stay per dock.
- The right-click menu ends with "Configure Glossy Dock…" and "Edit Panel…": the dock fills
  its panel, so there was no other place to right-click for them.
- Settings: dock height (sets the panel's thickness), separate magnification for the icons
  next to the hovered one, and app names off / on hover / always under the icons.
- Icons are drawn at the dock's real icon size (they were rounded down to the nearest
  standard size, e.g. 29px icons drawn at 22px).
- "Even out icon sizes" (on by default): icons whose artwork has built-in empty space are
  measured once and drawn larger (up to 1.3x), so all icons look the same size and hover
  zoom looks the same on all of them.
- Glossy Glass: tight ends on every edge at any panel height (they used to grow on taller
  top, left and right panels), and fixed dark-glass colours so text and indicators stay
  readable with a light colour scheme.

## 1.0.0

First public release.

- Dock widget with fixed pinned slots, open-app slots, hover magnification, open/focused/minimized
  indicators, window previews with peek, and a right-click menu with app actions, window
  controls and pin/unpin.
- Works on bottom, top, left and right panels; icon size follows the panel by default.
- Settings page for pins, icon size, gap, magnification and behaviour.
- Pins whose app isn't installed are skipped instead of showing an empty slot.
- Optional features (thumbnails, peek, app actions) load separately and switch off cleanly
  when their system component is missing.
- Glossy Glass Plasma style and a "Glossy Dock" panel template.
- Right-click menu items, previews and app actions follow the app (and window) they were
  opened for, even if apps open or close while the menu is up.
- Panels stay free to auto-hide after moving between previews and name tooltips.
- The 4px end-gap compensation only applies when the dock is alone in its panel.
- Unpinning removes every pin entry for that app.
- install.sh / uninstall.sh, lint, isolated Plasma smoke test that measures the real dock
  windows through apps opening/closing and pin changes, reproducible release builds.
