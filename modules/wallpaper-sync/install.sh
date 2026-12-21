#!/usr/bin/env bash
set -euo pipefail

MODULE_ID="wallpaper-sync"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            cat <<'EOF'
Usage: install.sh [--dry-run]

Install the wallpaper-sync user script and systemd user unit.
Does not run systemctl or modify the live desktop session.
EOF
            exit 0
            ;;
        *)
            printf 'wallpaper-sync: unknown option: %s\n' "$arg" >&2
            exit 2
            ;;
    esac
done

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
MODULE_STATE_DIR="${STATE_HOME}/mocha-plasma/modules/${MODULE_ID}"
state_dir="$MODULE_STATE_DIR"
MANIFEST_FILE="${MODULE_STATE_DIR}/manifest.tsv"
BACKUP_DIR="${MODULE_STATE_DIR}/backup"

note() { printf '%s\n' "$*"; }

keep_edits() {   # an update keeps a copy of a file you changed since it was installed (outside the record)
    [ -f "$2" ] && ! cmp -s "$1" "$2" || return 0
    local key=${2#/} saved_dir="${state_dir%/modules/*}/edited/${state_dir##*/}"
    mkdir -p "$saved_dir" && cp -L "$2" "$saved_dir/${key//\//__}.$(date +%Y%m%d-%H%M%S)" \
        && note "kept your edited $2 in $saved_dir"
}

BIN_SRC="${SCRIPT_DIR}/mocha_wallpaper_sync.py"
BIN_DST="${HOME}/.local/bin/mocha-wallpaper-sync"
UNIT_SRC="${SCRIPT_DIR}/mocha-wallpaper-sync.service"
UNIT_DST="${CONFIG_HOME}/systemd/user/mocha-wallpaper-sync.service"

manifest_has_target() {
    local want="$1"
    local action target
    [ -f "$MANIFEST_FILE" ] || return 1
    while IFS=$'\t' read -r action target _ || [ -n "${action:-}" ]; do
        [ -n "${action:-}" ] || continue
        if [ "$target" = "$want" ]; then
            return 0
        fi
    done < "$MANIFEST_FILE"
    return 1
}

install_managed_file() {
    local src="$1"
    local dst="$2"
    local mode="$3"
    local backup_name="$4"
    local backup_path="${BACKUP_DIR}/${backup_name}"

    if [ ! -f "$src" ]; then
        printf 'wallpaper-sync: missing source file: %s\n' "$src" >&2
        exit 1
    fi

    if manifest_has_target "$dst"; then
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '[dry-run] update (already managed): %s\n' "$dst"
            return 0
        fi
        keep_edits "$src" "$dst"
        mkdir -p "$(dirname "$dst")"
        install -m "$mode" "$src" "$dst"
        printf 'updated: %s\n' "$dst"
        return 0
    fi

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '[dry-run] replace (backup to %s): %s\n' "$backup_path" "$dst"
            return 0
        fi
        mkdir -p "$BACKUP_DIR" "$(dirname "$dst")"
        cp -a -- "$dst" "$backup_path"
        install -m "$mode" "$src" "$dst"
        printf 'replaced\t%s\t%s\n' "$dst" "$backup_path" >> "$MANIFEST_FILE"
        printf 'replaced: %s (backup: %s)\n' "$dst" "$backup_path"
    else
        if [ "$DRY_RUN" -eq 1 ]; then
            printf '[dry-run] add: %s\n' "$dst"
            return 0
        fi
        mkdir -p "$MODULE_STATE_DIR" "$(dirname "$dst")"
        install -m "$mode" "$src" "$dst"
        printf 'added\t%s\t\n' "$dst" >> "$MANIFEST_FILE"
        printf 'added: %s\n' "$dst"
    fi
}

check_runtime_tools() {
    if ! command -v qdbus6 >/dev/null 2>&1; then
        printf 'note: qdbus6 not found (needed at runtime to talk to Plasma)\n'
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        printf 'note: python3 not found (needed at runtime)\n'
    elif ! python3 -c 'import gi' >/dev/null 2>&1; then
        printf 'note: python-gobject not found (--watch requires it; --once and --from still work)\n'
    fi
}

check_runtime_tools
install_managed_file "$BIN_SRC" "$BIN_DST" 0755 "mocha-wallpaper-sync"
install_managed_file "$UNIT_SRC" "$UNIT_DST" 0644 "mocha-wallpaper-sync.service"

if [ "$DRY_RUN" -eq 0 ]; then
    printf 'To enable the watcher service:\n'
    printf '  systemctl --user daemon-reload && systemctl --user enable --now mocha-wallpaper-sync.service\n'
fi
