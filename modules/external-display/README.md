# External display

At every login, a connected external monitor becomes the **primary display** (where the panel,
new windows and notifications go), with the laptop screen to its right. Laptop-only logins are left
alone, and so is a layout that's already that way.

Installing it changes no screen. The first time it acts is your next login; to apply it straight away,
run the command the installer prints.

## How it decides

- Laptop screens are outputs named `eDP…`, `LVDS…` or `DSI…`; everything else is external.
- Only screens that are on are arranged: one switched off (a closed lid, or turned off in Display
  Configuration) stays off.
- The first connected external monitor (in the order Plasma lists them) becomes primary at the left;
  any further external monitors follow it, then the laptop screen. Scale and rotation are taken into
  account, so the screens line up with no gap.
- It uses `kscreen-doctor` (part of Plasma), the same tool as System Settings → Display Configuration.
  If you rearrange the screens yourself, the next login puts them back this way: uninstall the module
  if you'd rather keep your own arrangement.

## Requirements

- KDE Plasma 6 with `kscreen-doctor` (package `libkscreen`). Without it the helper does nothing.
- `python`.

## Files it writes

- `~/.local/share/mocha-plasma/external-display/prefer_external_display.py`: the helper
- `~/.config/autostart/mocha-prefer-external-display.desktop`: runs it at login

What it added or replaced is recorded in `~/.local/state/mocha-plasma/modules/external-display/`.

## Undo

```bash
mocha-plasma remove external-display      # or: ./uninstall.sh
```

Your screens stay as they are; nothing rearranges them at login any more.

## Network

None.

## The login screen

Making the **login screen** (greeter) wait for a docked monitor needs root, so it isn't part of this
module. See [System tuning](../../docs/system-tuning.md#login-screen-on-the-external-monitor).
