# shellcheck shell=bash disable=SC2154  # sourced: the caller sets the variables listed below
# Shared by modules that fetch files from upstream at install time (spicetify, easyeffects).
# Sourced by install.sh; keep the copies identical (tools/check.sh compares them).
#
# The caller sets: module, archive_url, archive_prefix (the folder the archive unpacks to),
# sources (a TSV: path in the archive, sha256), dry_run, state_dir.
# Tests may set MOCHA_MODULE_ARCHIVE to a local .tar.gz instead of downloading.

manifest="$state_dir/manifest.tsv"
backup_dir="$state_dir/backup"

note() { printf '%s\n' "$*"; }

manifest_has() {
    [ -f "$manifest" ] || return 1
    awk -F '\t' -v d="$1" '$2 == d { found = 1 } END { exit found ? 0 : 1 }' "$manifest"
}

backup_path_for() {
    local key=${1#/}
    printf '%s/%s' "$backup_dir" "${key//\//__}"
}

# record and copy one file into place: back up what it replaces, once
keep_edits() {   # an update keeps a copy of a file you changed since it was installed (outside the record)
    [ -f "$2" ] && ! cmp -s "$1" "$2" || return 0
    local key=${2#/} saved_dir="${state_dir%/modules/*}/edited/${state_dir##*/}"
    mkdir -p "$saved_dir" && cp -L "$2" "$saved_dir/${key//\//__}.$(date +%Y%m%d-%H%M%S)" \
        && note "kept your edited $2 in $saved_dir"
}

place() {
    local src=$1 dest=$2
    if [ "$dry_run" -eq 1 ]; then
        if manifest_has "$dest"; then note "would refresh $dest"
        elif [ -e "$dest" ] || [ -L "$dest" ]; then note "would replace $dest"
        else note "would add $dest"; fi
        return 0
    fi
    mkdir -p "$(dirname "$dest")" "$state_dir" "$backup_dir"
    if ! manifest_has "$dest"; then
        if [ -e "$dest" ] || [ -L "$dest" ]; then
            local backup; backup=$(backup_path_for "$dest")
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

# a file the module changes with another tool (not copied): back it up before the first change
record_edit() {
    local dest=$1
    [ "$dry_run" -eq 0 ] || return 0
    manifest_has "$dest" && return 0
    mkdir -p "$state_dir" "$backup_dir"
    if [ -e "$dest" ]; then
        local backup; backup=$(backup_path_for "$dest")
        cp -a "$dest" "$backup"
        printf 'replaced\t%s\t%s\n' "$dest" "$backup" >>"$manifest"
    else
        printf 'added\t%s\t\n' "$dest" >>"$manifest"
    fi
}

# download the pinned archive and check every file we use against its sha256; prints the folder
# the files are in. Nothing is installed if a single file doesn't match.
fetch_verified() {
    local work=$1 archive="$1/archive.tar.gz" path sum got bad=0
    if [ -n "${MOCHA_MODULE_ARCHIVE:-}" ]; then
        cp "$MOCHA_MODULE_ARCHIVE" "$archive"
    else
        command -v curl >/dev/null 2>&1 || { echo "$module: needs curl to download $archive_url" >&2; return 1; }
        curl -fsSL --proto '=https' --tlsv1.2 --max-time 120 -o "$archive" "$archive_url" \
            || { echo "$module: could not download $archive_url" >&2; return 1; }
    fi
    mkdir -p "$work/x"
    tar -xzf "$archive" -C "$work/x" || { echo "$module: the download is not a valid archive" >&2; return 1; }
    while IFS=$'\t' read -r path sum; do
        case "$path" in '' | '#'*) continue ;; esac
        if [ ! -f "$work/x/$archive_prefix/$path" ]; then
            echo "$module: missing from the download: $path" >&2; bad=1; continue
        fi
        got=$(sha256sum "$work/x/$archive_prefix/$path" | cut -d' ' -f1)
        [ "$got" = "$sum" ] || { echo "$module: checksum mismatch for $path" >&2; bad=1; }
    done <"$sources"
    [ "$bad" -eq 0 ] || { echo "$module: nothing installed" >&2; return 1; }
    printf '%s\n' "$work/x/$archive_prefix"
}

# each verified path, one per line
source_paths() { awk -F '\t' '$1 != "" && $1 !~ /^#/ { print $1 }' "$sources"; }
