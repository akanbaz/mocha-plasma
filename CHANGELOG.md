# Changelog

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
