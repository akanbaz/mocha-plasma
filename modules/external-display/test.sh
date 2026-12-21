#!/usr/bin/env bash
# Contract test for the external-display module: throwaway HOME and a stub kscreen-doctor.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$*"; }
setup_home() {
    rm -rf "$1"; mkdir -p "$1"
    export HOME="$1" XDG_CONFIG_HOME="$1/.config" XDG_DATA_HOME="$1/.local/share" XDG_STATE_HOME="$1/.local/state" XDG_CACHE_HOME="$1/.cache"
}
helper() { printf '%s/mocha-plasma/external-display/prefer_external_display.py' "$XDG_DATA_HOME"; }
autostart() { printf '%s/autostart/mocha-prefer-external-display.desktop' "$XDG_CONFIG_HOME"; }
state() { printf '%s/mocha-plasma/modules/external-display' "$XDG_STATE_HOME"; }

python3 "$ROOT/test_prefer_external_display.py" >/dev/null 2>&1 || fail "layout unit tests"
pass "layout unit tests"

# a stub kscreen-doctor: -j prints a laptop-primary layout with a monitor plugged in; anything else is recorded
mkdir -p "$TMP/bin"
cat >"$TMP/bin/kscreen-doctor" <<'STUB'
#!/usr/bin/env bash
if [ "$1" = -j ]; then
    echo '{"outputs":[{"name":"eDP-1","connected":true,"enabled":true,"priority":1,"pos":{"x":0,"y":0},"size":{"width":1920,"height":1080},"scale":1,"rotation":1},
      {"name":"HDMI-A-1","connected":true,"enabled":true,"priority":2,"pos":{"x":1920,"y":0},"size":{"width":2560,"height":1440},"scale":1,"rotation":1}]}'
else
    echo "$*" >>"$KSCREEN_LOG"
fi
STUB
chmod +x "$TMP/bin/kscreen-doctor"
export PATH="$TMP/bin:$PATH" KSCREEN_LOG="$TMP/kscreen.log"

setup_home "$TMP/dry"
bash "$ROOT/install.sh" --dry-run >/dev/null
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "dry-run created files under HOME"
[ ! -e "$KSCREEN_LOG" ] || fail "dry-run touched the screens"
pass "dry-run creates nothing"

setup_home "$TMP/install"
mkdir -p "$XDG_CONFIG_HOME/autostart"; echo "[Desktop Entry]" >"$(autostart)"; cp "$(autostart)" "$TMP/as.orig"
bash "$ROOT/install.sh" >/dev/null
cmp -s "$ROOT/prefer_external_display.py" "$(helper)" || fail "helper not installed"
grep -qF "Exec=python3 \"$(helper)\"" "$(autostart)" || fail "autostart entry does not run the installed helper"
[ ! -e "$KSCREEN_LOG" ] || fail "install changed the screens"
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 2 ] || fail "expected 2 manifest rows"
bash "$ROOT/install.sh" >/dev/null
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 2 ] || fail "second install duplicated rows"
pass "install adds the helper and the autostart entry, changes no screen, idempotent"

python3 "$(helper)" || fail "helper failed"
grep -q "output.HDMI-A-1.priority.1" "$KSCREEN_LOG" && grep -q "output.eDP-1.position.2560,0" "$KSCREEN_LOG" \
    || fail "helper did not make the monitor primary: $(cat "$KSCREEN_LOG")"
pass "at login the helper makes the monitor primary, laptop to its right"

bash "$ROOT/uninstall.sh" >/dev/null
cmp -s "$TMP/as.orig" "$(autostart)" || fail "replaced autostart entry not restored"
[ ! -e "$(helper)" ] && [ ! -e "$(state)" ] || fail "uninstall left files"
bash "$ROOT/uninstall.sh" >/dev/null || fail "second uninstall failed"
pass "uninstall restores and removes"

setup_home "$TMP/noks"
mkdir -p "$TMP/min"; for t in dirname mktemp cat cp mkdir awk rm python3; do ln -sf "$(command -v $t)" "$TMP/min/$t"; done
PATH="$TMP/min" "$BASH" "$ROOT/install.sh" >/dev/null || fail "install without kscreen-doctor failed"
PATH="$TMP/min" python3 "$(helper)" || fail "helper without kscreen-doctor should exit 0"
pass "no kscreen-doctor: installs, helper does nothing"
pass "all external-display module contract checks"
