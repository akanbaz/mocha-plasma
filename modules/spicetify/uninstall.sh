#!/usr/bin/env bash
# Undo the spicetify module: restore replaced files, remove added ones.
# Usage: uninstall.sh [--dry-run]
set -euo pipefail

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
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/modules/$module"
manifest="$state_dir/manifest.tsv"
theme="${XDG_CONFIG_HOME:-$HOME/.config}/spicetify/Themes/catppuccin"
note() { printf '%s\n' "$*"; }

if [ ! -f "$manifest" ]; then
    note "$module module is not installed; nothing to undo"
    exit 0
fi
[ "$dry_run" -eq 0 ] || note "dry-run: no files will be changed"

while IFS=$'\t' read -r action dest backup || [ -n "${action:-}" ]; do
    [ -n "${action:-}" ] || continue
    case "$action" in
        added)
            if [ "$dry_run" -eq 1 ]; then note "would remove $dest"; else rm -f "$dest"; note "removed $dest"; fi ;;
        replaced)
            if [ -z "${backup:-}" ] || { [ ! -e "$backup" ] && [ ! -L "$backup" ]; }; then
                echo "missing backup for $dest" >&2; exit 1
            fi
            if [ "$dry_run" -eq 1 ]; then note "would restore $dest"
            else mkdir -p "$(dirname "$dest")"; cp -a "$backup" "$dest"; note "restored $dest"; fi ;;
        *) echo "unknown manifest action: $action" >&2; exit 1 ;;
    esac
done <"$manifest"

if [ "$dry_run" -eq 1 ]; then
    note "dry-run complete"
    exit 0
fi
# folders the theme left empty, never above Themes/
[ -d "$theme" ] && find "$theme" -depth -type d -empty -delete 2>/dev/null || true
rm -rf "$state_dir"
note "$module module removed. Spotify keeps the theme until you run 'spicetify restore' (or apply another theme)."
