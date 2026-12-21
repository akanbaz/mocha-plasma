# Panel layouts

Three Mocha top bars as **Add Panel** templates. Installing them adds nothing to your desktop:
right-click the desktop (or an empty spot on a panel) → **Add Panel** and pick one, on whichever
screen you like. Your existing panels are never read, changed or replaced.

| Template | What you get |
|---|---|
| **Mocha Islands** | One floating top bar: Mocha Launcher on the left; Mocha Media and Mocha Stats in graphite, Mocha VPN, the system tray, show desktop, the clock (`Mon 21 Dec •` style date) and Mocha Power on the right |
| **Mocha Surf** | The same bar, getting out of the way of windows like a dock (made for the Mocha Surf panel style) |
| **Mocha Surf Grouped** | Launcher and what's playing on the left, the clock in the middle, and on the right compact meters, a flat VPN pill, the tray and power sharing one glass backdrop (Mocha Well) |

The bar goes to the top of the screen, or to the bottom if that screen already has a top panel.
It is 36 px tall at the default font size and scales with it.

## Requirements

- KDE Plasma 6 (`plasma-workspace`)
- The Mocha widgets the bars use: `mocha-plasma install launcher media stats vpn well power`.
  A widget that isn't installed is simply left out of the bar (no error placeholder). The installer
  tells you which ones are missing.
- For the look: pick **Mocha Islands** or **Mocha Surf** in System Settings → Colours & Themes →
  Plasma Style, or `style = "mocha-surf"` in `mocha-plasma apply`'s config.

## Files it writes

Under `${XDG_DATA_HOME:-~/.local/share}/plasma/layout-templates/`:

- `io.github.akanbaz.mocha.panel.islands/{metadata.json,contents/layout.js}`
- `io.github.akanbaz.mocha.panel.surf/{metadata.json,contents/layout.js}`
- `io.github.akanbaz.mocha.panel.surf-grouped/{metadata.json,contents/layout.js}`

What it added or replaced is recorded in `~/.local/state/mocha-plasma/modules/panel-layouts/`.

## Undo

```bash
mocha-plasma remove panel-layouts      # or: ./uninstall.sh
```

This removes the templates (and puts back any template of the same name it replaced). Panels you
already added from them stay: remove those like any panel (right-click → Show Panel Configuration →
More Options → Remove Panel).

## Network

None.

## Compared with cachyos-rice's `mocha-panel-theme`

That tool switched looks by stopping Plasma and swapping whole sections of
`plasma-org.kde.plasma.desktop-appletsrc` and `plasmashellrc`; an error in between could leave you
without panels. These templates only *add* a panel through Plasma's own scripting, while Plasma runs,
so there is nothing to restore. To switch looks, add the new bar and remove the old one.
