#!/usr/bin/env bash
# Install Catppuccin Mocha terminal configs for the current user.
# Usage: install.sh [--dry-run]
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC="$ROOT/files"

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

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
state_dir="$state_home/mocha-plasma/modules/terminal"
manifest="$state_dir/manifest.tsv"
backup_dir="$state_dir/backup"

note() { printf '%s\n' "$*"; }

report_tools() {
    local cmd pkg
    for cmd in starship alacritty fish fastfetch konsole; do
        pkg=$cmd
        if command -v "$cmd" >/dev/null 2>&1; then
            note "found $cmd"
        else
            note "skip: $cmd not found (package: $pkg)"
        fi
    done
    if command -v fc-list >/dev/null 2>&1; then
        if [ -n "$(fc-list "JetBrainsMono Nerd Font" file 2>/dev/null || true)" ]; then
            note "found JetBrainsMono Nerd Font"
        else
            note "skip: JetBrainsMono Nerd Font not found (package: ttf-jetbrains-mono-nerd)"
        fi
    else
        note "skip: fc-list not found; cannot check JetBrainsMono Nerd Font (package: ttf-jetbrains-mono-nerd)"
    fi
}

keep_edits() {   # an update keeps a copy of a file you changed since it was installed (outside the record)
    [ -f "$2" ] && ! cmp -s "$1" "$2" || return 0
    local key=${2#/} saved_dir="${state_dir%/modules/*}/edited/${state_dir##*/}"
    mkdir -p "$saved_dir" && cp -L "$2" "$saved_dir/${key//\//__}.$(date +%Y%m%d-%H%M%S)" \
        && note "kept your edited $2 in $saved_dir"
}
manifest_has() {
    local dest=$1
    [ -f "$manifest" ] || return 1
    awk -F '\t' -v d="$dest" '$2 == d { found = 1 } END { exit found ? 0 : 1 }' "$manifest"
}

backup_path_for() {
    local dest=$1
    local key=${dest#/}
    key=${key//\//__}
    printf '%s/%s' "$backup_dir" "$key"
}

# pairs: source file under files/, destination path
targets=(
    "$SRC/starship.toml|$config_home/starship.toml"
    "$SRC/alacritty.toml|$config_home/alacritty/alacritty.toml"
    "$SRC/starship.fish|$config_home/fish/conf.d/starship.fish"
    "$SRC/Fish.profile|$data_home/konsole/Fish.profile"
    "$SRC/CatppuccinMocha.colorscheme|$data_home/konsole/CatppuccinMocha.colorscheme"
    "$SRC/config.jsonc|$config_home/fastfetch/config.jsonc"
)

install_one() {
    local src=$1 dest=$2 backup

    [ -f "$src" ] || {
        echo "missing module file: $src" >&2
        exit 1
    }

    if [ "$dry_run" -eq 1 ]; then
        if manifest_has "$dest"; then
            note "would refresh $dest"
        elif [ -e "$dest" ] || [ -L "$dest" ]; then
            note "would replace $dest"
        else
            note "would add $dest"
        fi
        return 0
    fi

    mkdir -p "$(dirname "$dest")" "$state_dir" "$backup_dir"

    if manifest_has "$dest"; then
        keep_edits "$src" "$dest"
        rm -f "$dest"; cp -a "$src" "$dest"
        note "refreshed $dest"
        return 0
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
    rm -f "$dest"   # a symlink (dotfile manager) is replaced, not written through
    cp -a "$src" "$dest"
}

report_tools

if [ "$dry_run" -eq 1 ]; then
    note "dry-run: no files will be changed"
fi

for pair in "${targets[@]}"; do
    install_one "${pair%%|*}" "${pair#*|}"
done

if [ "$dry_run" -eq 1 ]; then
    note "dry-run complete"
else
    note "terminal module installed"
fi
