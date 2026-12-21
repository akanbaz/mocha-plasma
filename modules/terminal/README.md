# Terminal

Catppuccin Mocha look for the prompt and terminals: Starship, Alacritty, a fish
hook that loads Starship, a Konsole Fish profile and colour scheme, and a
fastfetch layout. The personal initials logo from the original rice is not
included; fastfetch uses its built-in logo and does not print a user name or
host name.

## Requirements

Needed for the configs to take effect:

- `starship`
- `fish`
- `fastfetch`
- `alacritty`
- `konsole`
- `ttf-jetbrains-mono-nerd` (JetBrainsMono Nerd Font)

Missing programs are reported and skipped. The config files are still installed.

No root, and no network.

## Files it writes

Default locations (`XDG_CONFIG_HOME`, `XDG_DATA_HOME` and `XDG_STATE_HOME` are
honoured when set):

- `$HOME/.config/starship.toml`
- `$HOME/.config/alacritty/alacritty.toml`
- `$HOME/.config/fish/conf.d/starship.fish`
- `$HOME/.local/share/konsole/Fish.profile`
- `$HOME/.local/share/konsole/CatppuccinMocha.colorscheme`
- `$HOME/.config/fastfetch/config.jsonc`

Install records what it did under
`$XDG_STATE_HOME/mocha-plasma/modules/terminal/` (`manifest.tsv` and `backup/`).

It does not change the live desktop, the default shell, or the default Konsole
profile.

## Install and undo

```bash
bash modules/terminal/install.sh --dry-run
bash modules/terminal/install.sh
bash modules/terminal/uninstall.sh
```

`--dry-run` prints the planned actions and writes nothing. Uninstall restores
files that were replaced (from the first backup) and deletes files that were
added. Running uninstall twice is safe.

Open a new terminal after installing so Starship and fastfetch pick up the new
files. In Konsole, choose the Fish profile if you want that look.

## Network

None. This module does not download anything.
