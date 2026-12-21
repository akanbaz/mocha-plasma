#!/usr/bin/env bash
# Contract test for the panel-layouts module. Uses a throwaway HOME only; never talks to Plasma.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$*"; }

setup_home() {
    rm -rf "$1"; mkdir -p "$1"
    export HOME="$1" XDG_CONFIG_HOME="$1/.config" XDG_DATA_HOME="$1/.local/share" \
           XDG_STATE_HOME="$1/.local/state" XDG_CACHE_HOME="$1/.cache"
}
state() { printf '%s/mocha-plasma/modules/panel-layouts' "$XDG_STATE_HOME"; }
lt() { printf '%s/plasma/layout-templates' "$XDG_DATA_HOME"; }
ids=(io.github.akanbaz.mocha.panel.islands io.github.akanbaz.mocha.panel.surf io.github.akanbaz.mocha.panel.surf-grouped)

# module.json lists exactly what install writes
python3 - "$ROOT/module.json" <<'PY' || fail "module.json invalid"
import json, sys
m = json.load(open(sys.argv[1]))
assert m["id"] == "panel-layouts" and m["network"] is False and len(m["files"]) == 6
assert all(not f.startswith("/") for f in m["files"])
PY
pass "module.json valid"

for id in "${ids[@]}"; do
    python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); assert m["KPackageStructure"]=="Plasma/LayoutTemplate" and m["KPlugin"]["Id"]==sys.argv[2]' \
        "$ROOT/templates/$id/metadata.json" "$id" || fail "$id metadata"
    if command -v node >/dev/null 2>&1; then node --check "$ROOT/templates/$id/contents/layout.js" || fail "$id layout.js syntax"; fi
done
pass "template metadata and layout.js syntax ($(command -v node >/dev/null && echo node --check || echo 'node not installed: syntax skipped'))"

setup_home "$TMP/dry"
bash "$ROOT/install.sh" --dry-run >/dev/null
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "dry-run created files"
pass "dry-run creates nothing"

setup_home "$TMP/install"
out=$(bash "$ROOT/install.sh")
for id in "${ids[@]}"; do
    cmp -s "$ROOT/templates/$id/contents/layout.js" "$(lt)/$id/contents/layout.js" || fail "$id layout.js not installed"
    cmp -s "$ROOT/templates/$id/metadata.json" "$(lt)/$id/metadata.json" || fail "$id metadata not installed"
done
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 6 ] || fail "expected 6 manifest rows"
[[ $out == *"left out of the layouts: launcher media stats vpn well power"* ]] || fail "missing-widget note absent"
python3 - "$ROOT/module.json" "$HOME" <<'PY' || fail "module.json files differ from what was installed"
import json, os, sys
m = json.load(open(sys.argv[1]))
assert all(os.path.isfile(os.path.join(sys.argv[2], f)) for f in m["files"])
PY
pass "install writes the 6 template files, records them, and names missing widgets"

bash "$ROOT/install.sh" >/dev/null
[ "$(wc -l <"$(state)/manifest.tsv")" -eq 6 ] || fail "second install duplicated rows"
pass "second install is idempotent"

bash "$ROOT/uninstall.sh" --dry-run >/dev/null
[ -f "$(lt)/${ids[0]}/contents/layout.js" ] || fail "uninstall --dry-run removed files"
pass "uninstall --dry-run changes nothing"

mkdir -p "$(lt)/someone.else"; echo keep >"$(lt)/someone.else/metadata.json"
bash "$ROOT/uninstall.sh" >/dev/null
for id in "${ids[@]}"; do [ ! -e "$(lt)/$id" ] || fail "$id folder left behind"; done
[ -f "$(lt)/someone.else/metadata.json" ] || fail "uninstall touched another template"
[ ! -e "$(state)" ] || fail "state dir left behind"
pass "uninstall removes its templates and folders, leaves other templates alone"
bash "$ROOT/uninstall.sh" >/dev/null
pass "second uninstall exits 0"

# a template of the same name made by someone else is backed up and restored byte for byte
setup_home "$TMP/replace"
f="$(lt)/${ids[1]}/contents/layout.js"
mkdir -p "$(dirname "$f")"; printf '// my own surf\n' >"$f"; cp "$f" "$TMP/orig"
bash "$ROOT/install.sh" >/dev/null
! cmp -s "$f" "$TMP/orig" || fail "install didn't replace"
bash "$ROOT/install.sh" >/dev/null
bash "$ROOT/uninstall.sh" >/dev/null
cmp -s "$f" "$TMP/orig" || fail "replaced file not restored byte for byte"
pass "pre-existing file backed up, kept across re-install, restored byte for byte"

# widgets present: no note
setup_home "$TMP/widgets"
for w in launcher media stats vpn well power; do mkdir -p "$XDG_DATA_HOME/plasma/plasmoids/io.github.akanbaz.mocha.$w"; done
out=$(bash "$ROOT/install.sh")
[[ $out != *"left out"* ]] || fail "note shown although widgets are installed"
pass "no missing-widget note when the widgets are installed"
echo "All panel-layouts module tests passed."
