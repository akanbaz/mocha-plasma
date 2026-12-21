# Wallpaper Sync (`wallpaper-sync`)

User-level wallpaper synchronisation for KDE Plasma 6. Keeps the same picture
wallpaper across every monitor and updates the lock screen (`kscreenlockerrc`)
to match.

## What it does

- Watches Plasma's `org.kde.PlasmaShell.wallpaperChanged` D-Bus signal (with
  `--watch`) or runs once (`--once`, `--from <image>`).
- Applies the chosen image across all Plasma desktop screens.
- Prefers the Variety wallpaper plugin (`org.variety.image`) when
  `$XDG_DATA_HOME/plasma/wallpapers/org.variety.image/metadata.json` (default:
  `$HOME/.local/share/plasma/wallpapers/org.variety.image/metadata.json`) is
  present, otherwise uses `org.kde.image`.
- **Non-image plugin guard:** if screen 0 reports a wallpaper plugin other than
  `org.kde.image` or `org.variety.image` (for example a slideshow or shader
  plugin), image syncing is skipped so it does not overwrite your plugin choice.
- Rewrites only `Image=`, `PreviewImage=`, and `FillMode=2` inside
  `[Greeter][Wallpaper][org.kde.image][General]` in
  `$XDG_CONFIG_HOME/kscreenlockerrc` (default `$HOME/.config/kscreenlockerrc`),
  leaving all other sections and keys intact, then reloads `org.kde.screensaver`.
- Tracks the last synced image under
  `$XDG_STATE_HOME/mocha-plasma/wallpaper-sync/last-wallpaper` (default
  `$HOME/.local/state/mocha-plasma/wallpaper-sync/last-wallpaper`) to avoid
  redundant writes.

## What it does not touch

- Does **not** touch the login greeter (SDDM or Plasma Login Manager) or any
  system-wide directories or files.
- Requires **no** elevated privileges.
- Does **not** enable or start systemd units during installation.
- Does **not** overwrite other sections of `kscreenlockerrc` or any other
  desktop configuration file.

## Requirements

- **Required:** KDE Plasma 6 (`plasma-workspace`), `qdbus6` (provided by
  `qt6-tools` on Arch/CachyOS), and `python` (Python 3).
- **Optional:**
  - `python-gobject` (PyGObject) for `--watch` mode (`--once` and `--from` work
    without it).
  - `variety` (with the `org.variety.image` Plasma wallpaper plugin) if you want
    Variety's desktop plugin preserved.

## Network use

None (`"network": false`). All operations are local.

## Files managed

| Installed path | Purpose |
|---|---|
| `$HOME/.local/bin/mocha-wallpaper-sync` | Wallpaper sync CLI (`--watch`, `--once`, `--from <image>`, `--help`) |
| `${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/mocha-wallpaper-sync.service` | User systemd unit running `mocha-wallpaper-sync --watch` |

Runtime state and installer records:

- `${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/modules/wallpaper-sync/` —
  install manifest (`manifest.tsv`) and backups of any replaced files.
- `${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/wallpaper-sync/last-wallpaper` —
  last synced wallpaper path written at runtime.

## Install and enable

```bash
./install.sh --dry-run   # preview changes without modifying anything
./install.sh             # install script and user unit
```

`install.sh` does not run `systemctl`. To enable and start the background
watcher in your Plasma session:

```bash
systemctl --user daemon-reload && systemctl --user enable --now mocha-wallpaper-sync.service
```

Manual usage:

```bash
mocha-wallpaper-sync --once              # sync current desktop wallpaper now
mocha-wallpaper-sync --from /path/img.jpg
mocha-wallpaper-sync --watch             # run watcher in the foreground
mocha-wallpaper-sync --help
```

## How to undo

If you enabled the systemd user unit, stop and disable it first:

```bash
systemctl --user disable --now mocha-wallpaper-sync.service
```

Then run the uninstaller:

```bash
./uninstall.sh
```

`uninstall.sh` removes every file added by `install.sh`, restores any
pre-existing files byte-for-byte from backup, and removes the module's install
manifest and backup directory. To also remove the runtime last-wallpaper cache:

```bash
rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/wallpaper-sync"
```
