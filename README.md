# Mocha for Plasma

Glass widgets, a frosted-glass dock and panel styles for **KDE Plasma 6**, in [Catppuccin](https://catppuccin.com) colours.
Take only the pieces you like: every widget is its own package, and every widget has its own
flavour and accent colour.

<p align="center">
  <img src="docs/stacked-card.png" width="320" alt="Calendar, Weather and Stats joined into one stacked glass card on the desktop">
</p>
<p align="center">
  <img src="docs/top-bar.png" width="460" alt="A top bar in the Mocha Surf style with the Mocha VPN pill and the Mocha Power button">
</p>
<p align="center"><sub>Calendar, Weather and Stats as one stacked card · the Mocha Surf panel style with Mocha VPN and Mocha Power</sub></p>

## What's in it

| Name | What it is | Needs |
|---|---|---|
| `clock` · Mocha Calendar | Glass month calendar with the time and your next events, optionally grouped by day | `python-icalendar`, `python-recurring-ical-events` for events |
| `weather` · Mocha Weather | Glass weather card with a short forecast | `kdeplasma-addons` (KDE's weather sources) |
| `nowplaying` · Mocha Now Playing | Glass now-playing card for the desktop; fades away when nothing plays | — |
| `media` · Mocha Media | Now-playing pill for a panel, with controls | — |
| `stats` · Mocha Stats | CPU, memory, GPU and network: pills or compact meters in a panel, a card of meters on the desktop | — |
| `vpn` · Mocha VPN | Pill showing which country your VPN exits in; click to switch | NetworkManager |
| `launcher` · Mocha Launcher | Centred app grid with search and favourites | — |
| `clip` · Mocha Clipboard | Centred clipboard history that pastes into the app you were in | `ydotool` for pasting |
| `power` · Mocha Power | A ⏻ button that opens KDE's Leave screen | — |
| `well` · Mocha Well | A soft glass backdrop behind the widgets after it in a panel, so a group reads as one | — |
| `dock` · Glossy Dock | Centred frosted-glass app dock with hover magnification, window previews and peek ([details](dock/README.md)) | `kpipewire` for live thumbnails (optional) |
| `mocha-islands` | Panel style: graphite capsule panels with a fine rim | — |
| `mocha-surf` | Panel style: liquid-glass panels made to match the [Surfboard](https://github.com/Rudraksh88/surfboard) dock | Surfboard (optional) |
| `glossy-glass` | Panel style: Breeze with dark frosted-glass panels, made for the Glossy Dock | — |
| `springscale` | KWin window animation: windows spring open and closed | — |
| `switcher` · Mocha Glass | KWin Alt+Tab switcher in glass, icons or previews (`mocha-plasma switcher set …`) | — |

**Modules** are opt-in and change dotfiles in your home folder. Each one backs up the files it replaces,
and `mocha-plasma remove <module>` puts them back exactly ([details](#modules)):

| Module | What it sets up | Needs |
|---|---|---|
| `terminal` | Catppuccin Mocha Starship prompt, Alacritty and Konsole look, fish hook, a fastfetch layout ([details](modules/terminal/README.md)) | `starship`, `fish`, `alacritty` or `konsole`, `fastfetch`, `ttf-jetbrains-mono-nerd` |
| `external-display` | At login, a connected monitor becomes the primary display, laptop screen to its right ([details](modules/external-display/README.md)) | `libkscreen` (part of Plasma) |
| `easyeffects` | Six EasyEffects output presets (Perfect EQ, Boosted, Dolby Atmos, laptop-speaker ones); never selects one for you ([details](modules/easyeffects/README.md)) | `easyeffects`, `curl` |
| `panel-layouts` | Mocha Islands, Mocha Surf and Mocha Surf Grouped top bars in **Add Panel**; never touches your existing panels ([details](modules/panel-layouts/README.md)) | the Mocha widgets they use |
| `spicetify` | The Catppuccin theme for Spotify in your flavour; you apply it with `spicetify backup apply` ([details](modules/spicetify/README.md)) | `spicetify-cli`, `curl` |
| `wallpaper-sync` | One wallpaper on every screen and the lock screen, Variety-aware, as a user service ([details](modules/wallpaper-sync/README.md)) | `qdbus6`; `python-gobject` to follow changes live |

All widgets use **JetBrainsMono Nerd Font** for icons (`ttf-jetbrains-mono-nerd`) and **Noto Color Emoji** for flags.

"Play here" in the two media widgets uses **KDE Connect** to carry on a song from your phone on the computer (optional).

## Quick start on CachyOS

```bash
git clone https://github.com/akanbaz/mocha-plasma
cd mocha-plasma/packaging/aur && makepkg -si     # runtime deps; optional extras are optdepends
mocha-plasma                                      # tick what you want
```

`makepkg -si` installs the required packages. Optional extras such as `kdeplasma-addons` (weather),
`python-icalendar` (calendar events) and `ydotool` (clipboard paste) are listed as `optdepends` and
are not pulled in automatically. `mocha-plasma status` reports which of those are missing.

Then right-click the desktop or a panel → **Add Widgets…** to place them. To set up a whole desktop
from one file instead, see [Your setup in one file](#your-setup-in-one-file).

**Works with** KDE Plasma 6 (tested on 6.8) on Wayland or X11, on CachyOS, Arch and other distributions
that ship Plasma 6. Nothing needs root except installing the package.

**What goes online, and when:** Weather asks the provider you pick (through KDE's own weather
sources). Calendar fetches only the iCal links you add. VPN asks Cloudflare where your traffic exits
only if you turn that setting on. "Play here" opens YouTube in your browser only when you click it.
The `spicetify` and `easyeffects` modules each download one archive from GitHub when you install
them (pinned to a commit, every file checksum-checked). Nothing else in this project uses the
network: not the other widgets, not `mocha-plasma`, and no other module.

## Install

### One widget at a time

Download the `.plasmoid` files you want from the [latest release](https://github.com/akanbaz/mocha-plasma/releases/latest),
then either right-click the desktop → **Add Widgets… → Get New Widgets… → Install Widget From Local File…**, or:

```bash
kpackagetool6 -t Plasma/Applet -i io.github.akanbaz.mocha.clock-0.2.0.plasmoid
```

The panel styles aren't packaged on their own yet: use `mocha-plasma` (below) for those.

### From source (any distribution)

```bash
git clone https://github.com/akanbaz/mocha-plasma
cd mocha-plasma
./mocha-plasma
```

### Arch Linux

A PKGBUILD is in [`packaging/aur`](packaging/aur) (not on the AUR yet):

```bash
cd packaging/aur && makepkg -si
mocha-plasma
```

The package only installs the `mocha-plasma` command and the files. Each user then runs `mocha-plasma`
and ticks what they want.

## Choosing what you want

`mocha-plasma` with no arguments opens a checklist. Tick what you want; untick something installed to
remove it. Everything goes into your home folder, so no root is needed.

```text
mocha-plasma                       checklist (KDE dialog, or in the terminal)
mocha-plasma install clock vpn     install just these (`calendar` is an alias for `clock`)
mocha-plasma remove vpn            uninstall (remove --purge … also deletes calendar links and caches)
mocha-plasma list                  what's available, ✓ = installed (CLI id and display name)
mocha-plasma status                what's installed, the active style and switcher, missing extras
mocha-plasma setup                 guided looks: desktop-card, surf-bar, surf-grouped, dock, full
mocha-plasma update                update what you installed
mocha-plasma theme macchiato blue  recolour every Mocha widget you've placed
mocha-plasma add-dock              add a Glossy Dock to every screen that has none
mocha-plasma migrate               swap older copies of these widgets for the current ones
mocha-plasma colors mocha mauve    Catppuccin colour scheme for the whole desktop (colors off: undo)
mocha-plasma modules               the opt-in modules, ✓ = installed
mocha-plasma apply                 set up everything in ~/.config/mocha-plasma/config.toml
```

Add `--dry-run` to `install`, `remove`, `apply`, `setup` or `migrate` to see what would change without changing anything.

Installing a widget doesn't put it anywhere: right-click the desktop or a panel → **Add Widgets…** and
place the ones you want. Panel styles are chosen in **System Settings → Colours & Themes → Plasma Style**.
`mocha-plasma add-dock` puts the dock on the bottom edge when that edge is free; if Plasma's default
panel already occupies the bottom, the dock goes on the next free edge and the command prints a note.

### Guided setup

`mocha-plasma setup` lists the presets. `mocha-plasma setup desktop-card` (or `surf-bar`, `surf-grouped`,
`dock`, `full`) installs the pieces and places them. Existing stock panels are never deleted or replaced.
`mocha-plasma setup --dry-run full` prints every step and changes nothing. After the stacked card is
placed, pick a Weather place and add Calendar links from each widget's settings.

### Status

`mocha-plasma status` is read-only: installed widgets, dock, styles, KWin add-ons and modules; the
active Plasma style and Alt+Tab switcher; and optional extras (Nerd Font, emoji, weather sources,
iCal Python packages, clipboard paste, VPN, dock live previews) with a hint when something is missing.

### Your setup in one file

To rebuild your desktop after a reinstall, or keep two machines alike, list what you want in
`~/.config/mocha-plasma/config.toml` and run `mocha-plasma apply`:

```bash
mkdir -p ~/.config/mocha-plasma
cp /usr/share/mocha-plasma/config.example.toml ~/.config/mocha-plasma/config.toml   # or from a checkout
mocha-plasma apply --dry-run
mocha-plasma apply
```

It installs what's listed, recolours with your flavour and accent, and can make a panel style active,
set the colour scheme and set the switcher's options. Running it again is safe. It never removes
anything; use `mocha-plasma remove` for that. See [`config.example.toml`](config.example.toml) for
every key.

### Modules

`mocha-plasma install terminal` runs the module's installer. Before replacing a file, it copies the
original to `~/.local/state/mocha-plasma/modules/<module>/backup/` and writes down what it added and
what it replaced. `mocha-plasma remove terminal` reads that record: it deletes what was added and
restores what was replaced, byte for byte. A file that is a symlink (from a dotfile manager) is replaced,
never written through, and comes back as the same symlink. If you edit a file a module installed,
`mocha-plasma update` keeps a copy of your version in `~/.local/state/mocha-plasma/edited/` before
refreshing it. Modules never use root and never need the network, unless
their README says otherwise. `install all` doesn't include modules; `remove all` undoes them too.

### System tuning

The things that need root (a sched-ext CPU scheduler, `thermald`, the power profile, the BORE kernel,
the login screen on a docked monitor, faster boot) are written up step by step, each with a check and
an undo, in [docs/system-tuning.md](docs/system-tuning.md). Fingerprint login for `sudo`, admin prompts and
the login screen (including Broadcom readers that need an AUR driver) is in [docs/fingerprint.md](docs/fingerprint.md).
Nothing in this project runs them for you.

### Coming from older copies of the widgets

If your panels use older copies of these widgets under another id (cachyos-rice shipped them as
`org.cachyos.mocha*`), `mocha-plasma migrate` (or `migrate --dry-run`) lists what it would swap; `mocha-plasma migrate --apply`
replaces each one in the same panel slot or desktop spot with the same settings and shortcut, and saves what
it replaced in `~/.local/state/mocha-plasma/`. System tray items (the clipboard) are swapped too; their
settings and shortcut apply after you next log in. An old Agenda card becomes a Calendar card grouped by day.
Use `--from <id-prefix>` for copies under another id.

The cachyos-rice **Mocha Tweaks** window isn't part of this project. Most of its pages adjust apps this
project doesn't install (the Klassy window decoration, Surfboard, terminal profiles, custom KWin effects).
The rest is here in other forms: `mocha-plasma theme` and `colors` for the accent and colours,
`mocha-plasma switcher` for Alt+Tab, and each widget's own settings (right-click → Configure) for the
widget and dock options.

## Colours

Every widget has an **Appearance** page in its settings (right-click → Configure…):

- **Flavour:** Frappé, Macchiato or Mocha
- **Accent:** any of the 14 Catppuccin accents, or **Follow desktop** (the default), which takes your
  Plasma accent colour and uses the nearest Catppuccin accent

Each widget keeps its own choice, so you can mix them. To set all of them at once:

```bash
mocha-plasma theme mocha lavender
```

`mocha-plasma colors mocha mauve` also gives the rest of the desktop a matching colour scheme (and
sets Kvantum's Catppuccin theme, when you have it installed); `mocha-plasma colors off` puts back the
scheme you had.

Latte (the light flavour) isn't supported yet: the glass cards are designed for dark colours.

## Widget settings

The other options are on each widget's **General** page:

- **Calendar:** 12/24-hour time, seconds, how many events to show, how many days ahead, and
  whether to group them by day (Today, Tomorrow, …).
  Its **Private links…** button opens a file for secret iCal addresses (Google Calendar, Nextcloud, Outlook).
  The file is created readable only by you, in `~/.config/mocha-calendar/`.
- **Weather:** provider (BBC, DWD, Environment Canada, NOAA), place search, forecast days.
- **Stats:** which pills to show, which GPU, update rate, and tinted, graphite or compact-meter style.
- **VPN:** show when off, flag, no pill while off (for a Well group), check interval, and an optional
  online check of where your traffic really exits (off by default; it asks Cloudflare).
- **Launcher:** icon and grid columns.
- **Clipboard:** popup size.

### A group of panel widgets

Put **Mocha Well** in a panel right before the first widget of a group: it draws one glass backdrop
from there to the end of the panel's widgets. Turn on VPN's "no pill while off" so it sits flat inside.

### One stacked card

Calendar, Weather and Stats have a **Stack position** setting (On its own / Top / Middle / Bottom).
Place them edge to edge on the desktop, one above another, and give each its position:
they join into a single glass card with rounded outer corners and a thin line between sections.
`mocha-plasma setup desktop-card` places that stack for you.

## Reproduce the screenshots

The pictures at the top of this page are the stacked desktop card and a Mocha Surf top bar:

```bash
mocha-plasma setup --dry-run full          # see every step first
mocha-plasma setup desktop-card            # Calendar, Weather, Stats as one glass card
mocha-plasma setup surf-bar                # Mocha Surf top bar; existing panels stay
mocha-plasma colors mocha mauve
```

Or apply the screenshot recipe in [`config.example.toml`](config.example.toml), then place the card
and the Surf bar (`setup desktop-card` / `setup surf-bar`, or Add Widgets / Add Panel). Pick a
Weather place and add Calendar links so those cards fill in. If the dock should sit on the bottom,
remove or move Plasma's default bottom panel, then run `mocha-plasma add-dock`.

## Building the .plasmoid files

```bash
python3 tools/build.py        # → dist/io.github.akanbaz.mocha.<name>-<version>.plasmoid
```

The shared files in `common/` (the colour palette and the Appearance page) are copied into each widget
during the build. Edit them there, not in the widgets.

Panel styles come from one generator, `tools/gen-style.py`. To make your own variant:

```bash
tools/gen-style.py mocha-surf ~/.local/share/plasma/desktoptheme/my-surf --accent peach --radius 12
```

`--accent`, `--radius`, `--card-radius`, `--fill`, `--opacity` and `--border-alpha` change the look;
`tools/gen-style.py --all` rewrites the styles kept in this repository, and `--check` (run by CI)
fails if they're out of date. (Change the `Id` and `Name` in the copy's `metadata.json` so it doesn't
clash with the installed style.)

## Credits

- Colours: [Catppuccin](https://github.com/catppuccin/catppuccin) (MIT)
- The Glossy Glass style's colour file comes from KDE's Breeze Dark (LGPL-2.1-or-later)
- The Mocha Surf style is made to match [Surfboard](https://github.com/Rudraksh88/surfboard) by Rudraksh88

Licence: GPL-2.0-or-later. Third-party notices are in [NOTICE](NOTICE).
