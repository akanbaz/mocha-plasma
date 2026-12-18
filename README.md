# Mocha for Plasma

Glass widgets and panel styles for **KDE Plasma 6**, in [Catppuccin](https://catppuccin.com) colours.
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
| `clock` · Mocha Calendar | Glass month calendar with the time and your next events | `python-icalendar`, `python-recurring-ical-events` for events |
| `weather` · Mocha Weather | Glass weather card with a short forecast | `kdeplasma-addons` (KDE's weather sources) |
| `nowplaying` · Mocha Now Playing | Glass now-playing card for the desktop; fades away when nothing plays | — |
| `media` · Mocha Media | Now-playing pill for a panel, with controls | — |
| `stats` · Mocha Stats | CPU, memory, GPU and network: pills in a panel, a card of meters on the desktop | — |
| `vpn` · Mocha VPN | Pill showing which country your VPN exits in; click to switch | NetworkManager |
| `launcher` · Mocha Launcher | Centred app grid with search and favourites | — |
| `clip` · Mocha Clipboard | Centred clipboard history that pastes into the app you were in | `ydotool` for pasting |
| `power` · Mocha Power | A ⏻ button that opens KDE's Leave screen | — |
| `mocha-islands` | Panel style: graphite capsule panels with a fine rim | — |
| `mocha-surf` | Panel style: liquid-glass panels made to match the [Surfboard](https://github.com/Rudraksh88/surfboard) dock | Surfboard (optional) |

All widgets use **JetBrainsMono Nerd Font** for icons (`ttf-jetbrains-mono-nerd`) and **Noto Color Emoji** for flags.

"Play here" in the two media widgets uses **KDE Connect** to carry on a song from your phone on the computer (optional).

## Install

### One widget at a time

Download the `.plasmoid` files you want from the [latest release](https://github.com/akanbaz/mocha-plasma/releases/latest),
then either right-click the desktop → **Add Widgets… → Get New Widgets… → Install Widget From Local File…**, or:

```bash
kpackagetool6 -t Plasma/Applet -i io.github.akanbaz.mocha.clock-0.1.0.plasmoid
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
mocha-plasma install clock vpn     install just these
mocha-plasma remove vpn            uninstall
mocha-plasma list                  what's available, ✓ = installed
mocha-plasma update                update what you installed
mocha-plasma theme macchiato blue  recolour every Mocha widget you've placed
```

Installing a widget doesn't put it anywhere: right-click the desktop or a panel → **Add Widgets…** and
place the ones you want. Panel styles are chosen in **System Settings → Colours & Themes → Plasma Style**.

## Colours

Every widget has an **Appearance** page in its settings (right-click → Configure…):

- **Flavour:** Frappé, Macchiato or Mocha
- **Accent:** any of the 14 Catppuccin accents, or **Follow desktop** (the default), which takes your
  Plasma accent colour and uses the nearest Catppuccin accent

Each widget keeps its own choice, so you can mix them. To set all of them at once:

```bash
mocha-plasma theme mocha lavender
```

Latte (the light flavour) isn't supported yet: the glass cards are designed for dark colours.

## Widget settings

The other options are on each widget's **General** page:

- **Calendar:** 12/24-hour time, seconds, and how many events to show.
  Its **Private links…** button opens a file for secret iCal addresses (Google Calendar, Nextcloud, Outlook).
  The file is created readable only by you, in `~/.config/mocha-calendar/`.
- **Weather:** provider (BBC, DWD, Environment Canada, NOAA), place search, forecast days.
- **Stats:** which pills to show, update rate, tinted or graphite style.
- **VPN:** show when off, flag, check interval.
- **Launcher:** icon and grid columns.
- **Clipboard:** popup size.

### One stacked card

Calendar, Weather and Stats have a **Stack position** setting (On its own / Top / Middle / Bottom).
Place them edge to edge on the desktop, one above another, and give each its position:
they join into a single glass card with rounded outer corners and a thin line between sections.

## Building the .plasmoid files

```bash
python3 tools/build.py        # → dist/io.github.akanbaz.mocha.<name>-<version>.plasmoid
```

The shared files in `common/` (the colour palette and the Appearance page) are copied into each widget
during the build. Edit them there, not in the widgets.

Panel style generators: `tools/styles/gen-islands-style.py` and `gen-surf-style.py` (pass an output folder).

## Credits

- Colours: [Catppuccin](https://github.com/catppuccin/catppuccin) (MIT)
- The Mocha Surf style is made to match [Surfboard](https://github.com/Rudraksh88/surfboard) by Rudraksh88

Licence: GPL-2.0-or-later.
