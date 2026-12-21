#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$(mktemp -d -t mocha-wallpaper-sync-test.XXXXXX)"

cleanup() {
    rm -rf -- "$WORK_DIR"
}
trap cleanup EXIT

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

pass() {
    printf 'PASS: %s\n' "$*"
}

setup_env() {
    local sub="$1"
    export HOME="${WORK_DIR}/${sub}/home"
    export XDG_CONFIG_HOME="${HOME}/.config"
    export XDG_DATA_HOME="${HOME}/.local/share"
    export XDG_STATE_HOME="${HOME}/.local/state"
    mkdir -p "$HOME"
}

# 1. Dry-run creates nothing at all.
setup_env "case-fresh"
BIN_DST="${HOME}/.local/bin/mocha-wallpaper-sync"
UNIT_DST="${XDG_CONFIG_HOME}/systemd/user/mocha-wallpaper-sync.service"
STATE_DIR="${XDG_STATE_HOME}/mocha-plasma/modules/wallpaper-sync"
MANIFEST="${STATE_DIR}/manifest.tsv"

bash "${SCRIPT_DIR}/install.sh" --dry-run >/dev/null
[ ! -e "$BIN_DST" ] || fail "dry-run created $BIN_DST"
[ ! -e "$UNIT_DST" ] || fail "dry-run created $UNIT_DST"
[ ! -e "$STATE_DIR" ] || fail "dry-run created $STATE_DIR"
[ ! -e "${HOME}/.local" ] || fail "dry-run created ~/.local"
[ ! -e "$XDG_CONFIG_HOME" ] || fail "dry-run created XDG_CONFIG_HOME"
pass "dry-run changes nothing"

# 2. Fresh install creates files and manifest.
bash "${SCRIPT_DIR}/install.sh" >/dev/null
[ -x "$BIN_DST" ] || fail "installed script missing or not executable: $BIN_DST"
[ -f "$UNIT_DST" ] || fail "installed unit missing: $UNIT_DST"
grep -qF 'ExecStart=%h/.local/bin/mocha-wallpaper-sync --watch' "$UNIT_DST" \
    || fail "unit ExecStart mismatch"
[ -f "$MANIFEST" ] || fail "manifest missing: $MANIFEST"
line_count=$(wc -l < "$MANIFEST")
[ "$line_count" -eq 2 ] || fail "expected 2 manifest rows, got $line_count"
pass "fresh install creates files and manifest"

# 3. Installed CLI --help exits 0.
"$BIN_DST" --help >/dev/null || fail "installed mocha-wallpaper-sync --help failed"
pass "installed mocha-wallpaper-sync --help exits 0"

# 4. Second install is idempotent (no duplicate rows).
manifest_before=$(cat "$MANIFEST")
bash "${SCRIPT_DIR}/install.sh" >/dev/null
manifest_after=$(cat "$MANIFEST")
[ "$manifest_before" = "$manifest_after" ] || fail "second install changed manifest"
pass "second install is idempotent"

# 5. Uninstall dry-run changes nothing.
bash "${SCRIPT_DIR}/uninstall.sh" --dry-run >/dev/null
[ -x "$BIN_DST" ] || fail "uninstall --dry-run removed $BIN_DST"
[ -f "$UNIT_DST" ] || fail "uninstall --dry-run removed $UNIT_DST"
[ -f "$MANIFEST" ] || fail "uninstall --dry-run removed $MANIFEST"
pass "uninstall --dry-run changes nothing"

# 6. Uninstall removes added files and module state dir.
bash "${SCRIPT_DIR}/uninstall.sh" >/dev/null
[ ! -e "$BIN_DST" ] || fail "uninstall left $BIN_DST"
[ ! -e "$UNIT_DST" ] || fail "uninstall left $UNIT_DST"
[ ! -e "$STATE_DIR" ] || fail "uninstall left $STATE_DIR"
pass "uninstall removes added files and state dir"

# 7. Second uninstall exits 0.
bash "${SCRIPT_DIR}/uninstall.sh" >/dev/null
pass "second uninstall exits 0"

# 8. Pre-existing target file backed up, preserved across re-install, restored byte-for-byte.
setup_env "case-replace"
BIN_DST="${HOME}/.local/bin/mocha-wallpaper-sync"
UNIT_DST="${XDG_CONFIG_HOME}/systemd/user/mocha-wallpaper-sync.service"
STATE_DIR="${XDG_STATE_HOME}/mocha-plasma/modules/wallpaper-sync"
MANIFEST="${STATE_DIR}/manifest.tsv"
ORIG_COPY="${WORK_DIR}/orig-bin"

mkdir -p "$(dirname "$BIN_DST")"
printf '#!/usr/bin/env sh\n# pre-existing custom script\necho "keep-me-exact"\n' > "$BIN_DST"
chmod 0750 "$BIN_DST"
cp -a -- "$BIN_DST" "$ORIG_COPY"

bash "${SCRIPT_DIR}/install.sh" >/dev/null
! cmp -s "$ORIG_COPY" "$BIN_DST" || fail "install did not replace pre-existing script"
TAB=$'\t'
grep -qF "replaced${TAB}${BIN_DST}${TAB}" "$MANIFEST" || fail "manifest missing replaced row"
grep -qF "added${TAB}${UNIT_DST}${TAB}" "$MANIFEST" || fail "manifest missing added row"

# Re-installing must keep the first backup intact and not duplicate manifest rows.
bash "${SCRIPT_DIR}/install.sh" >/dev/null
line_count=$(wc -l < "$MANIFEST")
[ "$line_count" -eq 2 ] || fail "re-install duplicated manifest rows: $line_count"
cmp -s "$ORIG_COPY" "${STATE_DIR}/backup/mocha-wallpaper-sync" \
    || fail "re-install overwrote original backup"

# Uninstall must restore pre-existing file byte-for-byte and remove added file.
bash "${SCRIPT_DIR}/uninstall.sh" >/dev/null
[ -f "$BIN_DST" ] || fail "uninstall did not restore pre-existing $BIN_DST"
cmp -s "$ORIG_COPY" "$BIN_DST" || fail "restored file differs from original"
[ ! -e "$UNIT_DST" ] || fail "uninstall left added $UNIT_DST"
[ ! -e "$STATE_DIR" ] || fail "uninstall left $STATE_DIR"
bash "${SCRIPT_DIR}/uninstall.sh" >/dev/null
pass "pre-existing file backed up, preserved on re-install, and restored byte-for-byte"

# 9. Logic tests (stubbed qdbus6, no Plasma needed).
PYTHONDONTWRITEBYTECODE=1 python3 "${SCRIPT_DIR}/test_wallpaper_sync.py" -v
pass "wallpaper sync logic tests"

# 10. Editing a managed file and re-running install.sh keeps a copy under edited/wallpaper-sync.
setup_env "case-edits"
BIN_DST="${HOME}/.local/bin/mocha-wallpaper-sync"
bash "${SCRIPT_DIR}/install.sh" >/dev/null
printf '# my tweak\n' >> "$BIN_DST"
out=$(bash "${SCRIPT_DIR}/install.sh")
[[ $out == *"kept your edited $BIN_DST"* ]] || fail "update did not report keeping the edit"
saved=""
for f in "$XDG_STATE_HOME/mocha-plasma/edited/wallpaper-sync"/*mocha-wallpaper-sync.*; do
    [ -f "$f" ] || continue
    saved=$f
    break
done
[ -n "$saved" ] && grep -q '# my tweak' "$saved" || fail "edited file not kept under edited/wallpaper-sync"
cmp -s "${SCRIPT_DIR}/mocha_wallpaper_sync.py" "$BIN_DST" || fail "update did not refresh the managed script"
bash "${SCRIPT_DIR}/uninstall.sh" >/dev/null
[ -f "$saved" ] || fail "uninstall deleted the kept edit"
pass "an update keeps a copy of a file you edited, and uninstall leaves it"

printf 'All wallpaper-sync module tests passed.\n'
