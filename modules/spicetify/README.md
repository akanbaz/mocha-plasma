# Spicetify

The [Catppuccin theme for Spotify](https://github.com/catppuccin/spicetify), set up through
[Spicetify](https://spicetify.app) in your Catppuccin flavour.

## What it does

1. Downloads the theme from GitHub at a pinned commit (`1ec645c`), checks every file it uses against
   the SHA-256 in `sources.tsv`, and installs nothing at all if a single file doesn't match.
2. Copies the theme into `~/.config/spicetify/Themes/catppuccin/`.
3. Sets Spicetify to use it: `current_theme catppuccin`, `color_scheme <flavour>`, and the
   `inject_css`, `inject_theme_js`, `replace_colors` and `overwrite_assets` options the theme needs.

It does **not** apply the theme to Spotify for you, because applying patches Spotify's own files. When
you're ready, close Spotify and run:

```bash
spicetify backup apply      # the first time; afterwards just: spicetify apply
```

Pick an accent colour in Spotify → **Settings → Catppuccin**. After Spotify updates itself, run
`spicetify backup apply` again.

The flavour comes from `MOCHA_FLAVOUR`, else `flavour` in `~/.config/mocha-plasma/config.toml`,
else `mocha`. Rerun `mocha-plasma install spicetify` after changing it.

## Requirements

- `spicetify-cli` (AUR). Without it the module skips cleanly and installs nothing.
- Spotify, for example `spotify-launcher`. Without it Spicetify can't save its settings; the module
  still installs the theme and prints the one command to run later.
- `curl`.

## Files it writes

- `~/.config/spicetify/Themes/catppuccin/`: `color.ini`, `user.css`, `theme.js`, `LICENSE` and
  `assets/<flavour>/*.gif`
- `~/.config/spicetify/config-xpui.ini`: changed by `spicetify config`; backed up first

What it added or replaced is recorded in `~/.local/state/mocha-plasma/modules/spicetify/`.

## Undo

```bash
mocha-plasma remove spicetify      # or: ./uninstall.sh
```

This removes the theme and restores your `config-xpui.ini` byte for byte. Spotify keeps the look it
was last patched with until you run `spicetify restore` (or apply another theme).

## Network

At install time only: one HTTPS download from `codeload.github.com` (GitHub's archive host) of
`catppuccin/spicetify` at the pinned commit. Nothing runs in the background. The theme loads its
equalizer animation from the installed files; only when Spicetify Marketplace is installed does it
fetch that animation from `github.com` instead.

## Updating the pin

Change `commit=` in `install.sh`, then regenerate `sources.tsv` from the new archive
(`path<TAB>sha256` for each file used), and run `./test.sh` and `MOCHA_TEST_NETWORK=1 ./test.sh`.

## Licence

The theme is MIT-licensed by Catppuccin; its `LICENSE` is installed with it. Rice's private
`mocha-handoff` Spotify extension (phone hand-off) is not part of this module.
