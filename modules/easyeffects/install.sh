#!/usr/bin/env bash
# Install JackHack96's EasyEffects output presets (the ones that need no impulse files), from
# upstream at a pinned commit. Never selects a preset: pick one in EasyEffects.
# Usage: install.sh [--dry-run]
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

module=easyeffects
commit=1ac92c9be57bdfccec3fb9820924f9a870a9d56f
archive_url="https://codeload.github.com/JackHack96/EasyEffects-Presets/tar.gz/$commit"
# shellcheck disable=SC2034  # read by pinned.sh
archive_prefix="EasyEffects-Presets-$commit"
# shellcheck disable=SC2034  # read by pinned.sh
sources="${MOCHA_MODULE_SOURCES:-$ROOT/sources.tsv}"   # tests may point at their own list
# shellcheck disable=SC2034  # read by pinned.sh
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/modules/$module"
# shellcheck source=pinned.sh
. "$ROOT/pinned.sh"

flatpak_id=com.github.wwmm.easyeffects
major() { grep -oE '[0-9]+(\.[0-9]+)+' | head -n1 | cut -d. -f1; }
# EasyEffects 8 and later keep presets in the data folder, older versions in the config folder
pick() {
    local data=$1 config=$2 version=$3
    if [ -n "$version" ]; then
        if [ "$version" -ge 8 ]; then echo "$data"; else echo "$config"; fi
    elif [ -d "$data" ] || [ ! -d "$config" ]; then
        echo "$data"
    else
        echo "$config"
    fi
}
if command -v easyeffects >/dev/null 2>&1; then
    dest=$(pick "${XDG_DATA_HOME:-$HOME/.local/share}/easyeffects" "${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects" \
        "$(timeout 5 easyeffects --version 2>/dev/null | major || true)")
elif command -v flatpak >/dev/null 2>&1 && flatpak info "$flatpak_id" >/dev/null 2>&1; then
    dest=$(pick "$HOME/.var/app/$flatpak_id/data/easyeffects" "$HOME/.var/app/$flatpak_id/config/easyeffects" \
        "$(flatpak info "$flatpak_id" 2>/dev/null | grep -i '^ *version:' | major || true)")
else
    note "skip: EasyEffects not found (package: easyeffects, or the Flatpak $flatpak_id); nothing installed"
    exit 0
fi

target() {   # where one verified file goes
    case "$1" in
        LICENSE) echo "$dest/JackHack96-presets-LICENSE" ;;
        *) echo "$dest/output/$1" ;;
    esac
}

if [ "$dry_run" -eq 1 ]; then
    note "dry-run: no files will be changed"
    note "would download $archive_url and check $(source_paths | wc -l) files against their checksums"
    while IFS= read -r path; do place "" "$(target "$path")"; done < <(source_paths)
    note "dry-run complete"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
dir=$(fetch_verified "$work") || exit 1
while IFS= read -r path; do place "$dir/$path" "$(target "$path")"; done < <(source_paths)
note "installed $(source_paths | grep -c '\.json$') EasyEffects presets in $dest/output"
note "Pick one in EasyEffects → Presets (it never switches preset by itself)."
