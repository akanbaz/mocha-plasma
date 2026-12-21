# Changelog

## 0.2.0

cachyos-rice, glossy-dock and the reinstall kit join this project: the Glossy Dock, KWin add-ons,
opt-in modules for dotfiles, a config file, migration from the rice's widgets, and how-tos for the
system-level parts. Widgets and styles are now 0.2.0, the dock 1.1.0.


### Added

- **Glossy Dock** joins the project as `dock`, with its **Glossy Glass** panel style and "Glossy Dock" panel
  template. It came from [akanbaz/glossy-dock](https://github.com/akanbaz/glossy-dock) at `d5a3644`; its own
  changelog is in [dock/CHANGELOG.md](dock/CHANGELOG.md). Plugin IDs are unchanged, so existing installs keep working.
- `mocha-plasma add-dock` adds a dock to every screen that has none.
- **Modules**: opt-in pieces that change dotfiles, each backing up what it replaces so
  `mocha-plasma remove <module>` puts your files back. `mocha-plasma modules` lists them.
  - `terminal`: the Mocha Starship prompt, Alacritty and Konsole look, fish hook, a generic fastfetch layout.
  - `panel-layouts`: Mocha Islands, Mocha Surf and Mocha Surf Grouped top bars as Add Panel templates.
    They replace cachyos-rice's `mocha-panel-theme`, which stopped Plasma and swapped config sections;
    the templates only add a panel while Plasma runs, and leave out widgets that aren't installed.
  - `wallpaper-sync`: one wallpaper on every screen and the lock screen (Variety-aware), as a user service.
  - `external-display`: at login, a connected monitor becomes the primary display (user-level, via
    `kscreen-doctor`). Ported from the reinstall kit, which only moved the screens: this one also makes
    the monitor primary, and allows for scale and rotation.
  - `spicetify`: the Catppuccin Spotify theme in your flavour, fetched from upstream at a pinned commit
    and checksum-verified per file; you apply it to Spotify yourself.
  - `easyeffects`: six of JackHack96's EasyEffects output presets, fetched the same way. The presets
    that need impulse-response files are left out.
- **`mocha-plasma apply`** sets up everything listed in `~/.config/mocha-plasma/config.toml` (see
  `config.example.toml`): widgets, dock, styles, modules, flavour and accent, active style, colour
  scheme and switcher options. Rerunning it is safe.
- [docs/system-tuning.md](docs/system-tuning.md): sched-ext scheduler, `thermald` (Intel only), power
  profile, BORE kernel, login screen on a docked monitor and faster boot, each with a check and an undo.
  Root changes stay manual: nothing runs them for you.
- [docs/fingerprint.md](docs/fingerprint.md): fingerprint for `sudo`, admin prompts and the login screen,
  password always still working; Broadcom ControlVault 3 readers via the AUR driver; undo steps.
- `--dry-run` for `install`, `remove` (also with `--purge`), `apply` and `migrate`: shows what would
  change, changes nothing. Commands that act on the desktop at once (`theme`, `colors`, `switcher`,
  `add-dock`) refuse it rather than ignore it.
- Modules replace a symlinked dotfile instead of writing through it into your dotfiles repository,
  and `update` keeps a copy of any installed file you had edited.
- `tools/check.sh` runs every check that needs no running Plasma (also in CI); `tools/test-cli.sh`
  tests the CLI with stubbed Plasma tools.
- CI: shellcheck for `mocha-plasma`, the widget build, the dock's lint and QML type-check, and a headless
  Plasma smoke test.

- Mocha Stats: choose which GPU to show, for computers with more than one.
- `mocha-plasma remove --purge …` also deletes calendar links and caches.
- `mocha-plasma theme <flavour> auto` sets widgets back to following the desktop accent.
- Glossy Dock settings for the glass bar's accent tint and corners, and the launcher button's icon.
- `mocha-plasma colors <flavour> <accent>`: a generated Catppuccin colour scheme for the whole
  desktop (and the matching Kvantum theme if installed); `colors off` restores your previous one.
- KWin add-ons from cachyos-rice: **Spring Scale** window animation and the **Mocha Glass** Alt+Tab
  switcher (`mocha-plasma install springscale switcher`; options with `mocha-plasma switcher set …`).
- A release workflow: pushing a `v*` tag publishes every widget, the dock and SHA256SUMS.
- **Mocha Well**, a new panel widget: one glass backdrop behind the widgets after it, so a group
  reads as one. VPN has a matching "no pill while off" setting.
- Mocha Stats: a compact panel style, CPU over memory as two small meters.
- Mocha Calendar: "Look ahead" days and "Group events by day", which replace the separate
  Agenda card from cachyos-rice.
- `mocha-plasma migrate [--apply]`: swaps older copies of the widgets (cachyos-rice's
  `org.cachyos.mocha*`) for these in place, keeping each one's panel slot or desktop spot, its
  settings and its global shortcut, with a backup of what it replaced. Items in the system tray
  (the clipboard) are swapped too; their settings and shortcut apply after the next login.
  `tools/test-migrate.sh` tests it in a throwaway Plasma session.

### Changed

- **"Play here" is simpler and safer.** It no longer closes minimised windows, launches a specific
  browser's web app or scrapes YouTube's search page. It opens the exact video when KDE Connect
  provides it, otherwise a YouTube search, in your default browser.
- **Mocha VPN** no longer contacts Cloudflare by default. The exit-country check is a setting
  ("Check where traffic really exits, online"); otherwise the country comes from the connection's
  name, now with 69 countries and server-style names like `nl-ams`.
- Media title cleanup works for any common browser, not only one.
- The media helpers ship once in `common/code` instead of twice.
- **One panel-style generator**, `tools/gen-style.py`, replaces three near-copies (Glossy Glass,
  Mocha Islands, Mocha Surf). It takes an output folder (it no longer writes into your home by
  default) and `--accent`, `--radius`, `--card-radius`, `--fill`, `--opacity`, `--border-alpha` and
  `--flavour`; `--check` keeps the committed SVGs equal to its output, for every style.
- `mocha-plasma theme <flavour> <accent>` also redraws the installed Mocha Islands and Mocha Surf
  styles with that accent, and updates keep the choice.

### Fixed

- Mocha Islands and Mocha Surf ship a Catppuccin `colors` file, so their text stays readable on the
  dark glass under a light colour scheme.
- Mocha Clipboard pastes on any keyboard layout (Dvorak and others sent the wrong key), and
  no longer assumes a 1920×1080 screen when KWin can't say which screen the pointer is on.
- Mocha Calendar: one malformed event no longer hides the whole calendar, and feeds must be
  http(s) links.
- Helpers no longer fall back to shared files in `/tmp` when `XDG_RUNTIME_DIR` is unset.
- `mocha-plasma` works from a read-only checkout, and doesn't install a home-folder copy over a
  widget a system package already provides.
- Glossy Dock: "Use these settings on all docks" now really is per dock. A dock with it off
  neither sends nor receives shared settings, and the option itself is no longer copied.
- Glossy Dock: uninstalling switches back to the Plasma style you had before, not always Breeze;
  installing waits for Plasma to restart instead of a fixed pause; one icon that never loads no
  longer stops the others from being sized; turning the glass bar off restores the panel exactly.
- Glossy Dock: right-click actions run correctly for launchers with escaped characters or several
  field codes in their command, and are found for apps in nested folders.
- Building no longer leaves old versions in `dist/`, and the command picks the newest widget file by
  version instead of by name (0.10.0 now sorts after 0.9.0).
- The AUR package now depends on everything the widgets call: `qt6-tools`, `python-dbus`, `libksysguard`,
  `libnotify` and `iputils`. `pkgver()` falls back to the release version when there are no tags.
- `LICENSE` is now the exact FSF GPL-2.0 text, so tools (and GitHub) recognise it. Third-party notices
  moved to `NOTICE`.

## 0.1.0 (first release)

Glass widgets and panel styles for KDE Plasma 6 in Catppuccin colours. Each one installs on its own.

### Widgets

- **Mocha Calendar:** a month calendar with the time and your next events, from private iCal links
  (Google Calendar, Nextcloud, Outlook). Today follows your accent.
- **Mocha Weather:** a weather card with a short forecast, using KDE's weather sources
  (BBC, DWD, Environment Canada, NOAA).
- **Mocha Now Playing:** a now-playing card for the desktop that fades away when nothing plays.
- **Mocha Media:** a now-playing pill for a panel. Long titles end in "…" and scroll on hover; scroll
  to change the volume, Shift+scroll to seek. "Play here" carries on a song from your phone through KDE Connect.
- **Mocha Stats:** CPU, memory, GPU and network. Pills in a panel, or a card of meters on the desktop.
- **Mocha VPN:** a pill showing the country your VPN exits in, with a list to switch or disconnect.
  Quiet grey when off, green when on.
- **Mocha Launcher:** a centred app grid with search and favourites. Tiles tilt with scroll speed.
- **Mocha Clipboard:** a centred clipboard history that pastes into the app you were in.
  Pin items with the heart; hold Clear to empty it.
- **Mocha Power:** a ⏻ button that opens KDE's Leave screen.

### Stacked card

Calendar, Weather and Stats can join into one glass card: place them edge to edge and set each one's
**Stack position** (Top, Middle or Bottom).

### Panel styles

- **Mocha Islands:** graphite capsule panels with a fine rim.
- **Mocha Surf:** liquid-glass panels made to match the Surfboard dock, with a soft 1 px edge.

### Colours

Every widget has its own flavour (Frappé, Macchiato, Mocha) and accent. **Follow desktop** (the default)
takes your Plasma accent colour and uses the nearest Catppuccin accent. `mocha-plasma theme` recolours
them all at once.

### Installing

- The `mocha-plasma` command: a checklist to install, remove, update and recolour the widgets and styles.
- `.plasmoid` files for each widget, attached to this release.
- A PKGBUILD for Arch Linux in `packaging/aur`.

### Known limits

- Latte (the light flavour) isn't supported: the glass is designed for dark colours.
- The panel styles install through `mocha-plasma` only, not as separate downloads.
