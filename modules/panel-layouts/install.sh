#!/usr/bin/env bash
# Install the Mocha panel layout templates (Add Panel → Mocha Islands / Mocha Surf / Mocha Surf
# Grouped) for the current user. Adds files only: no panel is created or changed here.
# Usage: install.sh [--dry-run]
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC="$ROOT/templates"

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
backup_dir="$state_dir/backup"
dest_root="$data_home/plasma/layout-templates"

note() { printf '%s\n' "$*"; }

keep_edits() {   # an update keeps a copy of a file you changed since it was installed (outside the record)
    [ -f "$2" ] && ! cmp -s "$1" "$2" || return 0
    local key=${2#/} saved_dir="${state_dir%/modules/*}/edited/${state_dir##*/}"
    mkdir -p "$saved_dir" && cp -L "$2" "$saved_dir/${key//\//__}.$(date +%Y%m%d-%H%M%S)" \
        && note "kept your edited $2 in $saved_dir"
}
manifest_has() {
    [ -f "$manifest" ] || return 1
    awk -F '\t' -v d="$1" '$2 == d { found = 1 } END { exit found ? 0 : 1 }' "$manifest"
}

backup_path_for() {
    local key=${1#/}
    printf '%s/%s' "$backup_dir" "${key//\//__}"
}

install_one() {
    local src=$1 dest=$2 backup
    if [ "$dry_run" -eq 1 ]; then
        if manifest_has "$dest"; then note "would refresh $dest"
        elif [ -e "$dest" ] || [ -L "$dest" ]; then note "would replace $dest"
        else note "would add $dest"; fi
        return 0
    fi
    mkdir -p "$(dirname "$dest")" "$state_dir" "$backup_dir"
    if manifest_has "$dest"; then
        keep_edits "$src" "$dest"; rm -f "$dest"; cp -a "$src" "$dest"; note "refreshed $dest"; return 0
    fi
    if [ -e "$dest" ] || [ -L "$dest" ]; then
        backup=$(backup_path_for "$dest")
        cp -a "$dest" "$backup"
        printf 'replaced\t%s\t%s\n' "$dest" "$backup" >>"$manifest"
        note "replaced $dest"
    else
        printf 'added\t%s\t\n' "$dest" >>"$manifest"
        note "added $dest"
    fi
    rm -f "$dest"   # a symlink is replaced, not written through
    cp -a "$src" "$dest"
}

[ "$dry_run" -eq 0 ] || note "dry-run: no files will be changed"

for dir in "$SRC"/*/; do
    id=$(basename "$dir")
    for rel in metadata.json contents/layout.js; do
        [ -f "$dir/$rel" ] || { echo "missing module file: $dir/$rel" >&2; exit 1; }
        install_one "$dir/$rel" "$dest_root/$id/$rel"
    done
done

# The templates use these widgets and leave out any that aren't installed: say which.
missing=""
for w in launcher media stats vpn well power; do
    [ -d "$data_home/plasma/plasmoids/io.github.akanbaz.mocha.$w" ] \
        || [ -d "/usr/share/plasma/plasmoids/io.github.akanbaz.mocha.$w" ] || missing+=" $w"
done
[ -z "$missing" ] || note "note: not installed, so left out of the layouts:$missing (mocha-plasma install$missing)"

if [ "$dry_run" -eq 1 ]; then
    note "dry-run complete"
else
    note "panel layouts installed: right-click the desktop → Add Panel → Mocha Islands, Mocha Surf or Mocha Surf Grouped"
fi
