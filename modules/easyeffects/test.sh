#!/usr/bin/env bash
# Contract test for the easyeffects module: throwaway HOME, a stub easyeffects, and a local archive
# in place of the download (MOCHA_TEST_NETWORK=1 also tries the real pinned download).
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
state() { printf '%s/mocha-plasma/modules/easyeffects' "$XDG_STATE_HOME"; }
presets=("Advanced Auto Gain.json" "Boosted.json" "Dolby Atmos.json" "Loudness+Autogain.json" "Perfect EQ.json" "Speaker Sync.json")

awk -F '\t' '!/^#/ && NF { if ($2 !~ /^[0-9a-f]{64}$/ || seen[$1]++) bad = 1; n++ } END { exit bad || n != 7 }' "$ROOT/sources.tsv" \
    || fail "sources.tsv should list 6 presets and LICENSE, each with a sha256"
! grep -v '^#' "$ROOT/sources.tsv" | grep -qi '\.irs' || fail "sources.tsv must not list impulse files"
pass "pinned file list well formed, no impulse files"

# a stub easyeffects whose version the test sets
mkdir -p "$TMP/bin"
printf '#!/usr/bin/env bash\necho "easyeffects ${STUB_EE_VERSION:-8.3.3}"\n' >"$TMP/bin/easyeffects"
chmod +x "$TMP/bin/easyeffects"
export PATH="$TMP/bin:$PATH"

commit=$(sed -n 's/^commit=//p' "$ROOT/install.sh")
fake="$TMP/fake/EasyEffects-Presets-$commit"
mkdir -p "$fake/irs"
for f in "${presets[@]}" LICENSE; do echo "{\"fake\": \"$f\"}" >"$fake/$f"; done
echo junk >"$fake/irs/x.irs"
tar -czf "$TMP/good.tar.gz" -C "$TMP/fake" "EasyEffects-Presets-$commit"
( cd "$fake" && for f in "${presets[@]}" LICENSE; do printf '%s\t%s\n' "$f" "$(sha256sum "$f" | cut -d' ' -f1)"; done ) >"$TMP/sources.tsv"
export MOCHA_MODULE_ARCHIVE="$TMP/good.tar.gz" MOCHA_MODULE_SOURCES="$TMP/sources.tsv"

setup_home "$TMP/dry"
bash "$ROOT/install.sh" --dry-run >/dev/null
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "dry-run created files under HOME"
pass "dry-run creates nothing"

setup_home "$TMP/v8"
out="$XDG_DATA_HOME/easyeffects/output"
mkdir -p "$out"; echo '{"mine": true}' >"$out/Perfect EQ.json"; cp "$out/Perfect EQ.json" "$TMP/mine.json"
echo '{"other": true}' >"$out/Mine.json"
bash "$ROOT/install.sh" >/dev/null || fail "install failed"
for f in "${presets[@]}"; do cmp -s "$fake/$f" "$out/$f" || fail "preset not installed: $f"; done
[ -f "$XDG_DATA_HOME/easyeffects/JackHack96-presets-LICENSE" ] || fail "licence not installed"
[ ! -e "$out/x.irs" ] && [ ! -e "$XDG_DATA_HOME/easyeffects/irs" ] || fail "impulse files installed"
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 7 ] || fail "expected 7 manifest rows"
pass "EasyEffects 8: presets go to the data folder"

bash "$ROOT/install.sh" >/dev/null || fail "second install failed"
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 7 ] || fail "second install duplicated manifest rows"
pass "second install exits 0 without duplicate rows"

bash "$ROOT/uninstall.sh" >/dev/null
cmp -s "$TMP/mine.json" "$out/Perfect EQ.json" || fail "your own Perfect EQ.json not restored"
[ -f "$out/Mine.json" ] || fail "a preset the module didn't install was removed"
[ ! -e "$out/Boosted.json" ] && [ ! -e "$(state)" ] || fail "uninstall left module files"
bash "$ROOT/uninstall.sh" >/dev/null || fail "second uninstall failed"
pass "uninstall restores your files and leaves your own presets"

setup_home "$TMP/v7"
STUB_EE_VERSION=7.2.3 bash "$ROOT/install.sh" >/dev/null || fail "install for 7 failed"
[ -f "$XDG_CONFIG_HOME/easyeffects/output/Boosted.json" ] || fail "EasyEffects 7: presets not in the config folder"
pass "EasyEffects 7: presets go to the config folder"

setup_home "$TMP/tamper"
mkdir -p "$TMP/bad"; cp -r "$TMP/fake/." "$TMP/bad/"; echo x >>"$TMP/bad/EasyEffects-Presets-$commit/Boosted.json"
tar -czf "$TMP/bad.tar.gz" -C "$TMP/bad" "EasyEffects-Presets-$commit"
if MOCHA_MODULE_ARCHIVE="$TMP/bad.tar.gz" bash "$ROOT/install.sh" >"$TMP/o" 2>&1; then fail "tampered download accepted"; fi
grep -q "checksum mismatch for Boosted.json" "$TMP/o" || fail "no checksum message"
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "tampered download left files"
pass "a tampered download installs nothing"

setup_home "$TMP/missing"
mkdir -p "$TMP/min"; ln -sf "$(command -v dirname)" "$TMP/min/dirname"
o=$(PATH="$TMP/min" "$BASH" "$ROOT/install.sh") || fail "install without EasyEffects failed"
grep -q "skip: EasyEffects not found" <<<"$o" || fail "no skip message"
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "skip wrote files"
pass "missing EasyEffects is a clean skip"

if [ "${MOCHA_TEST_NETWORK:-0}" = 1 ]; then
    setup_home "$TMP/net"
    unset MOCHA_MODULE_ARCHIVE MOCHA_MODULE_SOURCES
    bash "$ROOT/install.sh" >/dev/null || fail "real pinned download failed verification"
    python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$XDG_DATA_HOME/easyeffects/output/Perfect EQ.json" || fail "real preset is not JSON"
    pass "real pinned download verifies"
fi
pass "all easyeffects module contract checks"
