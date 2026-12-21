#!/usr/bin/env bash
# Undo the panel-layouts module: restore replaced files, remove added ones. Panels already
# created from the templates stay as they are (remove them like any panel).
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
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/modules/panel-layouts"
manifest="$state_dir/manifest.tsv"
dest_root="$data_home/plasma/layout-templates"

note() { printf '%s\n' "$*"; }

if [ ! -f "$manifest" ]; then
    note "panel-layouts module is not installed; nothing to undo"
    exit 0
fi
[ "$dry_run" -eq 0 ] || note "dry-run: no files will be changed"

while IFS=$'\t' read -r action dest backup || [ -n "${action:-}" ]; do
    [ -n "${action:-}" ] || continue
    case "$action" in
        added)
            if [ "$dry_run" -eq 1 ]; then note "would remove $dest"; continue; fi
            rm -f "$dest"
            note "removed $dest"
            # drop the template folders this module created, once empty (never above layout-templates)
            d=$(dirname "$dest")
            while [ "$d" != "$dest_root" ] && [[ $d == "$dest_root"/* ]] && rmdir "$d" 2>/dev/null; do
                d=$(dirname "$d")
            done
            ;;
        replaced)
            if [ -z "${backup:-}" ] || { [ ! -e "$backup" ] && [ ! -L "$backup" ]; }; then
                echo "missing backup for $dest" >&2; exit 1
            fi
            if [ "$dry_run" -eq 1 ]; then note "would restore $dest"; continue; fi
            mkdir -p "$(dirname "$dest")"
            cp -a "$backup" "$dest"
            note "restored $dest"
            ;;
        *) echo "unknown manifest action: $action" >&2; exit 1 ;;
    esac
done <"$manifest"

if [ "$dry_run" -eq 1 ]; then note "dry-run complete"; exit 0; fi
rm -rf "$state_dir"
note "panel-layouts module removed"
