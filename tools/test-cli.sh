#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Test the mocha-plasma CLI's module support, --dry-run and apply, in a throwaway HOME with the
# session bus blocked and stubs for the Plasma tools, so nothing reaches the running desktop.
# shellcheck disable=SC2034  # many results are only read inside the check strings, which are evaluated
set -euo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
T=$(mktemp -d -t mocha-cli-test.XXXXXX)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" XDG_DATA_HOME="$T/home/.local/share" \
       XDG_STATE_HOME="$T/home/.local/state" XDG_CACHE_HOME="$T/home/.cache" \
       DBUS_SESSION_BUS_ADDRESS="unix:path=$T/no-bus" PYTHONDONTWRITEBYTECODE=1
unset WAYLAND_DISPLAY DISPLAY
mkdir -p "$HOME" "$T/bin"
# Plasma tools: record the call, succeed (kpackagetool6 -s answers "not installed")
for t in kpackagetool6 qdbus6 plasma-apply-desktoptheme plasma-apply-colorscheme kvantummanager kwriteconfig6; do
    printf '#!/bin/sh\necho "%s $*" >>"%s/calls"\n[ "%s $1" = "kpackagetool6 -t" ] && case "$*" in *" -s "*) exit 1;; esac\nexit 0\n' \
        "$t" "$T" "$t" >"$T/bin/$t"
    chmod +x "$T/bin/$t"
done
export PATH="$T/bin:$PATH"
cli="$repo/mocha-plasma"
fails=0
ok()   { printf 'PASS %s\n' "$1"; }
bad()  { printf 'FAIL %s\n' "$1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

out=$("$cli" modules)
check "modules lists terminal and wallpaper-sync" '[[ $out == *terminal*"(module)"* && $out == *wallpaper-sync* ]]'

before=$(find "$HOME" | wc -l)
out=$("$cli" install --dry-run terminal clock)
check "install --dry-run changes nothing" '[ "$(find "$HOME" | wc -l)" = "$before" ] && [[ $out == *"would install clock"* ]]'

"$cli" install terminal >/dev/null
check "install terminal writes its files and a record" '[ -f "$XDG_CONFIG_HOME/starship.toml" ] && [ -s "$XDG_STATE_HOME/mocha-plasma/modules/terminal/manifest.tsv" ]'
out=$("$cli" modules)
check "modules marks terminal installed" 'grep -qE "^terminal +✓" <<<"$out"'
out=$("$cli" install nosuchthing 2>&1) && bad "unknown name exits non-zero" || check "unknown name exits non-zero" '[[ $out == *"unknown name"* ]]'
rows=$(wc -l <"$XDG_STATE_HOME/mocha-plasma/modules/terminal/manifest.tsv")
echo "# changed by hand" >>"$XDG_CONFIG_HOME/starship.toml"
out=$("$cli" update)
check "update re-runs installed modules without duplicating the record" \
    '[[ $out == *"installed module terminal"* ]] && [ "$(wc -l <"$XDG_STATE_HOME/mocha-plasma/modules/terminal/manifest.tsv")" = "$rows" ] && cmp -s "$repo/modules/terminal/files/starship.toml" "$XDG_CONFIG_HOME/starship.toml"'
"$cli" remove --dry-run terminal >/dev/null
check "remove --dry-run keeps the module" '[ -f "$XDG_CONFIG_HOME/starship.toml" ]'
"$cli" remove terminal >/dev/null
check "remove terminal restores the home folder" '[ ! -e "$XDG_CONFIG_HOME/starship.toml" ] && [ ! -e "$XDG_STATE_HOME/mocha-plasma/modules/terminal" ]'

# apply
mkdir -p "$XDG_CONFIG_HOME/mocha-plasma"
cfg="$XDG_CONFIG_HOME/mocha-plasma/config.toml"
cp "$repo/config.example.toml" "$cfg"
before=$(find "$HOME" | wc -l)
out=$("$cli" apply --dry-run)
check "apply --dry-run on the example changes nothing" '[ "$(find "$HOME" | wc -l)" = "$before" ]'
check "apply --dry-run plans installs, theme and switcher" \
    '[[ $out == *"would install clock"* && $out == *"would recolour styles and widgets: mocha mauve"* && $out == *"would set switcher options: style=icons size=medium columns=8 title=on"* ]]'
printf 'flavour = "latte"\n' >"$cfg"
out=$("$cli" apply 2>&1) && bad "apply rejects a bad flavour" || check "apply rejects a bad flavour" '[[ $out == *"flavour is one of"* ]]'
printf 'install = ["clock"]\nbogus = 1\n' >"$cfg"
out=$("$cli" apply 2>&1) && bad "apply rejects unknown keys" || check "apply rejects unknown keys" '[[ $out == *"unknown key"* ]]'
printf 'install = ["clock; rm -rf ~"]\n' >"$cfg"
out=$("$cli" apply 2>&1) && bad "apply rejects odd names" || check "apply rejects odd names" '[[ $out == *"list of names"* ]]'
printf 'modules = ["terminal"]\nflavour = "frappe"\naccent = "peach"\nstyle = "mocha-surf"\ninstall = ["mocha-surf"]\n' >"$cfg"
"$cli" apply >"$T/apply.out" 2>&1 || true
check "apply installs listed modules and styles" '[ -f "$XDG_CONFIG_HOME/starship.toml" ] && [ -e "$XDG_DATA_HOME/plasma/desktoptheme/mocha-surf/.mocha-plasma" ]'
check "apply recolours the style to the chosen flavour" 'grep -q "^flavour=frappe" "$XDG_DATA_HOME/plasma/desktoptheme/mocha-surf/.mocha-plasma"'
check "apply makes the style active" 'grep -q "plasma-apply-desktoptheme mocha-surf" "$T/calls"'
"$cli" remove all >/dev/null
check "remove all also undoes modules" '[ ! -e "$XDG_CONFIG_HOME/starship.toml" ]'

out=$("$cli" install clock nosuchwidget 2>&1) && bad "install with a typo is refused" || \
    check "install with a typo is refused and installs nothing" '[[ $out == *"nothing was changed"* ]] && [[ $out != *"installed clock"* ]]'
out=$("$cli" colors off 2>&1)
check "colors off without a record changes nothing" '[[ $out == *"nothing to put back"* ]]'
mkdir -p "$HOME/.config/mocha-calendar"; echo "https://example.invalid/cal.ics" >"$HOME/.config/mocha-calendar/ical-url"
out=$("$cli" remove --dry-run --purge all 2>&1)
check "remove --dry-run --purge keeps calendar links" '[ -f "$HOME/.config/mocha-calendar/ical-url" ] && [[ $out == *"would delete calendar links"* ]]'
: >"$T/calls"
for c in theme colors switcher add-dock; do
    "$cli" "$c" --dry-run mocha mauve >/dev/null 2>&1 && bad "$c --dry-run is refused" || check "$c --dry-run is refused" '[ ! -s "$T/calls" ]'
done
# migrate: a Plasma that reports one old widget; --dry-run must stop after showing it
cp "$T/bin/qdbus6" "$T/qdbus6.saved"
printf '#!/bin/sh\necho "qdbus6 $*" >>"%s/calls"\nprintf %%s %s\n' "$T" \
    "'{\"lines\":[\"  replace org.cachyos.mochaclock\"],\"jobs\":[{\"c\":1,\"name\":\"clock\"}],\"left\":0}'" >"$T/bin/qdbus6"
: >"$T/calls"
out=$("$cli" migrate --apply --dry-run 2>&1) || true
check "migrate --apply --dry-run only shows" '[[ $out == *"1 widget(s) to replace"* ]] && [ "$(grep -c evaluateScript "$T/calls")" = 1 ] && ! grep -q kpackagetool6 "$T/calls"'
check "migrate --dry-run writes no record" '! ls "$XDG_STATE_HOME"/mocha-plasma/migrate-*.json >/dev/null 2>&1'
cp "$T/qdbus6.saved" "$T/bin/qdbus6"

[ $fails = 0 ] && echo "CLI test passed" || { echo "CLI test: $fails failure(s)"; exit 1; }
