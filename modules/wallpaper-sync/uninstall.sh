#!/usr/bin/env bash
set -euo pipefail

MODULE_ID="wallpaper-sync"

DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            cat <<'EOF'
Usage: uninstall.sh [--dry-run]

Restore files replaced by install.sh and remove files added by install.sh.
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

STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
MODULE_STATE_DIR="${STATE_HOME}/mocha-plasma/modules/${MODULE_ID}"
MANIFEST_FILE="${MODULE_STATE_DIR}/manifest.tsv"

if [ ! -f "$MANIFEST_FILE" ]; then
    printf 'wallpaper-sync: nothing to uninstall (no manifest at %s)\n' "$MANIFEST_FILE"
    exit 0
fi

problems=0
while IFS=$'\t' read -r action target backup || [ -n "${action:-}" ]; do
    [ -n "${action:-}" ] || continue
    case "$action" in
        added)
            if [ "$DRY_RUN" -eq 1 ]; then
                printf '[dry-run] remove: %s\n' "$target"
            else
                rm -f -- "$target"
                printf 'removed: %s\n' "$target"
            fi
            ;;
        replaced)
            if [ -n "${backup:-}" ] && { [ -e "$backup" ] || [ -L "$backup" ]; }; then
                if [ "$DRY_RUN" -eq 1 ]; then
                    printf '[dry-run] restore: %s from %s\n' "$target" "$backup"
                else
                    mkdir -p "$(dirname "$target")"
                    rm -f -- "$target"
                    cp -a -- "$backup" "$target"
                    printf 'restored: %s\n' "$target"
                fi
            else
                printf 'wallpaper-sync: backup missing for %s (%s): left as it is\n' "$target" "${backup:-unset}" >&2
                problems=1
            fi
            ;;
        *)
            printf 'wallpaper-sync: unknown manifest action %s for %s: left as it is\n' "$action" "$target" >&2
            problems=1
            ;;
    esac
done < "$MANIFEST_FILE"

if [ "$problems" -ne 0 ]; then
    # keep the record (and any backups) so nothing is lost; the rest was undone
    printf 'wallpaper-sync: not everything could be undone; the record is kept in %s\n' "$MODULE_STATE_DIR" >&2
    exit 1
fi
if [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] remove state dir: %s\n' "$MODULE_STATE_DIR"
else
    rm -rf -- "$MODULE_STATE_DIR"
    printf 'If you enabled the user service, disable it with:\n'
    printf '  systemctl --user disable --now mocha-wallpaper-sync.service\n'
fi
