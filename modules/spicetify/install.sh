#!/usr/bin/env bash
# Install the Catppuccin theme for Spotify (Spicetify), from upstream at a pinned commit.
# Usage: install.sh [--dry-run]
# Flavour: MOCHA_FLAVOUR, else "flavour" in ~/.config/mocha-plasma/config.toml, else mocha.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dry_run=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=1 ;;
        -h | --help) echo "Usage: $0 [--dry-run]"; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; echo "Usage: $0 [--dry-run]" >&2; exit 2 ;;
    esac
done
: "${HOME:?HOME is not set}"

module=spicetify
commit=1ec645c4cf7f42f9792b9eeb1bb7930f94593277
archive_url="https://codeload.github.com/catppuccin/spicetify/tar.gz/$commit"
# shellcheck disable=SC2034  # read by pinned.sh
archive_prefix="spicetify-$commit"
# shellcheck disable=SC2034  # read by pinned.sh
sources="${MOCHA_MODULE_SOURCES:-$ROOT/sources.tsv}"   # tests may point at their own list
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
# shellcheck disable=SC2034  # read by pinned.sh
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/modules/$module"
# shellcheck source=pinned.sh
. "$ROOT/pinned.sh"

if ! command -v spicetify >/dev/null 2>&1; then
    note "skip: spicetify not found (package: spicetify-cli); nothing installed"
    exit 0
fi

flavour=${MOCHA_FLAVOUR:-}
if [ -z "$flavour" ] && [ -f "$config_home/mocha-plasma/config.toml" ]; then
    flavour=$(python3 -c 'import sys, tomllib
try: print(tomllib.load(open(sys.argv[1], "rb")).get("flavour", ""))
except Exception: print("")' "$config_home/mocha-plasma/config.toml" 2>/dev/null || true)
fi
case "${flavour:-mocha}" in
    latte | frappe | macchiato | mocha) flavour=${flavour:-mocha} ;;
    *) note "unknown flavour '$flavour'; using mocha"; flavour=mocha ;;
esac

spice="$config_home/spicetify"
theme="$spice/Themes/catppuccin"
settings=(current_theme catppuccin color_scheme "$flavour" inject_css 1 inject_theme_js 1 replace_colors 1 overwrite_assets 1)

if [ "$dry_run" -eq 1 ]; then
    note "dry-run: no files will be changed"
    note "would download $archive_url and check $(source_paths | wc -l) files against their checksums"
    while IFS= read -r path; do place "" "$theme/${path#catppuccin/}"; done < <(source_paths)
    note "would set in $spice/config-xpui.ini: ${settings[*]}"
    note "dry-run complete"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
dir=$(fetch_verified "$work") || exit 1
while IFS= read -r path; do place "$dir/$path" "$theme/${path#catppuccin/}"; done < <(source_paths)
note "installed the Catppuccin theme in $theme"

record_edit "$spice/config-xpui.ini"
if spicetify config "${settings[@]}" >/dev/null 2>&1; then
    note "set Spicetify to the Catppuccin theme, $flavour flavour"
else
    note "Spicetify could not save its settings (is Spotify installed?). Once it can, run:"
    note "  spicetify config ${settings[*]}"
fi
note "To see it: close Spotify, then run 'spicetify backup apply' (or 'spicetify apply' if you have applied before)."
note "Pick an accent colour in Spotify: Settings → Catppuccin."
