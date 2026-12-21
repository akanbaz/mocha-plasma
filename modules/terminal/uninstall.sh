#!/usr/bin/env bash
# Undo the terminal module: restore replaced files, remove added ones.
# Usage: uninstall.sh [--dry-run]
set -euo pipefail

dry_run=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=1 ;;
        -h | --help)
            echo "Usage: $0 [--dry-run]"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--dry-run]" >&2
            exit 2
            ;;
    esac
done

: "${HOME:?HOME is not set}"

state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
state_dir="$state_home/mocha-plasma/modules/terminal"
manifest="$state_dir/manifest.tsv"

note() { printf '%s\n' "$*"; }

if [ ! -f "$manifest" ]; then
    note "terminal module is not installed; nothing to undo"
    exit 0
fi

if [ "$dry_run" -eq 1 ]; then
    note "dry-run: no files will be changed"
fi

while IFS=$'\t' read -r action dest backup || [ -n "${action:-}" ]; do
    [ -n "${action:-}" ] || continue
    case "$action" in
        added)
            if [ "$dry_run" -eq 1 ]; then
                note "would remove $dest"
            else
                rm -f "$dest"
                note "removed $dest"
            fi
            ;;
        replaced)
            if [ -z "${backup:-}" ] || { [ ! -e "$backup" ] && [ ! -L "$backup" ]; }; then
                echo "missing backup for $dest" >&2
                exit 1
            fi
            if [ "$dry_run" -eq 1 ]; then
                note "would restore $dest"
            else
                mkdir -p "$(dirname "$dest")"
                cp -a "$backup" "$dest"
                note "restored $dest"
            fi
            ;;
        *)
            echo "unknown manifest action: $action" >&2
            exit 1
            ;;
    esac
done <"$manifest"

if [ "$dry_run" -eq 1 ]; then
    note "dry-run complete"
    exit 0
fi

rm -rf "$state_dir"
note "terminal module removed"
