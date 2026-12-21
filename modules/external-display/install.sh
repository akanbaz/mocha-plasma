#!/usr/bin/env bash
# Make a connected external monitor the primary display at every login (KDE autostart).
# Installs only; it changes no screen now. Usage: install.sh [--dry-run]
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

module=external-display
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/mocha-plasma/modules/$module"
manifest="$state_dir/manifest.tsv"
backup_dir="$state_dir/backup"
helper="$data_home/mocha-plasma/$module/prefer_external_display.py"
autostart="$config_home/autostart/mocha-prefer-external-display.desktop"
note() { printf '%s\n' "$*"; }

command -v kscreen-doctor >/dev/null 2>&1 || note "note: kscreen-doctor not found (package: libkscreen); the helper does nothing until it is"

keep_edits() {   # an update keeps a copy of a file you changed since it was installed (outside the record)
    [ -f "$2" ] && ! cmp -s "$1" "$2" || return 0
    local key=${2#/} saved_dir="${state_dir%/modules/*}/edited/${state_dir##*/}"
    mkdir -p "$saved_dir" && cp -L "$2" "$saved_dir/${key//\//__}.$(date +%Y%m%d-%H%M%S)" \
        && note "kept your edited $2 in $saved_dir"
}
manifest_has() { [ -f "$manifest" ] && awk -F '\t' -v d="$1" '$2 == d { f = 1 } END { exit f ? 0 : 1 }' "$manifest"; }
place() {   # place SRC DEST: back up what DEST was, once, then copy
    local src=$1 dest=$2
    if [ "$dry_run" -eq 1 ]; then
        if manifest_has "$dest"; then note "would refresh $dest"
        elif [ -e "$dest" ] || [ -L "$dest" ]; then note "would replace $dest"
        else note "would add $dest"; fi
        return 0
    fi
    mkdir -p "$(dirname "$dest")" "$backup_dir"
    if ! manifest_has "$dest"; then
        if [ -e "$dest" ] || [ -L "$dest" ]; then
            local key=${dest#/} backup
            backup="$backup_dir/${key//\//__}"
            cp -a "$dest" "$backup"
            printf 'replaced\t%s\t%s\n' "$dest" "$backup" >>"$manifest"
        else
            printf 'added\t%s\t\n' "$dest" >>"$manifest"
        fi
    else
        keep_edits "$src" "$dest"
    fi
    rm -f "$dest"   # a symlink is replaced, not written through
    cp "$src" "$dest"
}

[ "$dry_run" -eq 0 ] || note "dry-run: no files will be changed"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat >"$work/autostart.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Prefer External Display
Comment=Make a connected monitor the primary display (mocha-plasma external-display module)
Exec=python3 "$helper"
X-KDE-Autostart-Phase=2
OnlyShowIn=KDE;
NoDisplay=true
DESKTOP
place "$ROOT/prefer_external_display.py" "$helper"
place "$work/autostart.desktop" "$autostart"
if [ "$dry_run" -eq 1 ]; then
    note "dry-run complete"
else
    note "external-display installed: from your next login, a connected monitor becomes the primary display"
    note "(to do it now: python3 \"$helper\")"
fi
