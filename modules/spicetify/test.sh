#!/usr/bin/env bash
# Contract test for the spicetify module: throwaway HOME, a stub spicetify, and a local archive in
# place of the download (MOCHA_TEST_NETWORK=1 also tries the real pinned download).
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
state() { printf '%s/mocha-plasma/modules/spicetify' "$XDG_STATE_HOME"; }
theme() { printf '%s/spicetify/Themes/catppuccin' "$XDG_CONFIG_HOME"; }

# the pinned list is well formed: unique paths, 64-hex sums, the theme's three files present
awk -F '\t' '!/^#/ && NF { if ($2 !~ /^[0-9a-f]{64}$/ || seen[$1]++) bad = 1 } END { exit bad }' "$ROOT/sources.tsv" \
    || fail "sources.tsv has a bad or repeated row"
for f in catppuccin/color.ini catppuccin/user.css catppuccin/theme.js LICENSE; do
    grep -q "^$f	" "$ROOT/sources.tsv" || fail "sources.tsv lacks $f"
done
pass "pinned file list well formed"

# a stub spicetify that records "config" calls into config-xpui.ini
mkdir -p "$TMP/bin"
cat >"$TMP/bin/spicetify" <<'STUB'
#!/usr/bin/env bash
f="${XDG_CONFIG_HOME:-$HOME/.config}/spicetify/config-xpui.ini"
[ "${1:-}" = config ] || exit 0
shift; mkdir -p "$(dirname "$f")"
while [ $# -ge 2 ]; do echo "$1 = $2" >>"$f"; shift 2; done
STUB
chmod +x "$TMP/bin/spicetify"
export PATH="$TMP/bin:$PATH"

# a fake upstream archive with the same layout, and a matching list
commit=$(sed -n 's/^commit=//p' "$ROOT/install.sh")
fake="$TMP/fake/spicetify-$commit"
mkdir -p "$fake/catppuccin/assets/mocha"
for f in catppuccin/color.ini catppuccin/user.css catppuccin/theme.js catppuccin/assets/mocha/x.gif LICENSE; do
    echo "fake $f" >"$fake/$f"
done
tar -czf "$TMP/good.tar.gz" -C "$TMP/fake" "spicetify-$commit"
( cd "$fake" && for f in catppuccin/color.ini catppuccin/user.css catppuccin/theme.js catppuccin/assets/mocha/x.gif LICENSE; do
    printf '%s\t%s\n' "$f" "$(sha256sum "$f" | cut -d' ' -f1)"; done ) >"$TMP/sources.tsv"
export MOCHA_MODULE_ARCHIVE="$TMP/good.tar.gz" MOCHA_MODULE_SOURCES="$TMP/sources.tsv"

setup_home "$TMP/dry"
bash "$ROOT/install.sh" --dry-run >/dev/null
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "dry-run created files under HOME"
pass "dry-run creates nothing"

setup_home "$TMP/install"
mkdir -p "$XDG_CONFIG_HOME/spicetify"; printf '[Setting]\ncurrent_theme = old\n' >"$XDG_CONFIG_HOME/spicetify/config-xpui.ini"
cp "$XDG_CONFIG_HOME/spicetify/config-xpui.ini" "$TMP/ini.orig"
MOCHA_FLAVOUR=frappe bash "$ROOT/install.sh" >"$TMP/out" || fail "install failed: $(cat "$TMP/out")"
cmp -s "$fake/catppuccin/user.css" "$(theme)/user.css" || fail "user.css not installed"
[ -f "$(theme)/assets/mocha/x.gif" ] || fail "assets not installed"
grep -q '^color_scheme = frappe$' "$XDG_CONFIG_HOME/spicetify/config-xpui.ini" || fail "flavour not set"
grep -q '^current_theme = catppuccin$' "$XDG_CONFIG_HOME/spicetify/config-xpui.ini" || fail "theme not set"
rows=$(wc -l <"$(state)/manifest.tsv")
[ "$rows" -eq 6 ] || fail "expected 6 manifest rows, got $rows"
pass "install verifies, installs the theme and sets the flavour"

bash "$ROOT/install.sh" >/dev/null || fail "second install failed"
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 6 ] || fail "second install duplicated manifest rows"
pass "second install exits 0 without duplicate rows"

bash "$ROOT/uninstall.sh" --dry-run >/dev/null
[ -f "$(theme)/user.css" ] || fail "uninstall --dry-run removed files"
bash "$ROOT/uninstall.sh" >/dev/null
[ ! -e "$(theme)" ] || fail "theme folder left behind"
cmp -s "$TMP/ini.orig" "$XDG_CONFIG_HOME/spicetify/config-xpui.ini" || fail "config-xpui.ini not restored byte for byte"
[ ! -e "$(state)" ] || fail "state left behind"
bash "$ROOT/uninstall.sh" >/dev/null || fail "second uninstall failed"
pass "uninstall restores config-xpui.ini and removes the theme"

# one file changed in the download: nothing at all is installed
setup_home "$TMP/tamper"
mkdir -p "$TMP/bad"; cp -r "$TMP/fake/." "$TMP/bad/"; echo evil >>"$TMP/bad/spicetify-$commit/catppuccin/theme.js"
tar -czf "$TMP/bad.tar.gz" -C "$TMP/bad" "spicetify-$commit"
if MOCHA_MODULE_ARCHIVE="$TMP/bad.tar.gz" bash "$ROOT/install.sh" >"$TMP/out" 2>&1; then fail "install accepted a tampered file"; fi
grep -q "checksum mismatch for catppuccin/theme.js" "$TMP/out" || fail "no checksum message: $(cat "$TMP/out")"
[ ! -e "$XDG_CONFIG_HOME/spicetify" ] && [ ! -e "$(state)" ] || fail "tampered download left files behind"
pass "a tampered download installs nothing"

# no spicetify: a clean skip, nothing recorded (a PATH with only what the script needs before the check)
setup_home "$TMP/missing"
mkdir -p "$TMP/min"; ln -sf "$(command -v dirname)" "$TMP/min/dirname"
out=$(PATH="$TMP/min" "$BASH" "$ROOT/install.sh") || fail "install without spicetify failed"
grep -q "skip: spicetify not found" <<<"$out" || fail "no skip message"
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "skip wrote files"
pass "missing spicetify is a clean skip"

if [ "${MOCHA_TEST_NETWORK:-0}" = 1 ]; then
    setup_home "$TMP/net"
    unset MOCHA_MODULE_ARCHIVE MOCHA_MODULE_SOURCES
    bash "$ROOT/install.sh" >/dev/null || fail "real pinned download failed verification"
    [ -f "$(theme)/assets/mocha/equalizer-animated-mauve.gif" ] || fail "real download incomplete"
    pass "real pinned download verifies"
fi
pass "all spicetify module contract checks"
