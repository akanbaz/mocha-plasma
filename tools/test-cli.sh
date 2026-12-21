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

# status, aliases, list, checklist safety, setup --dry-run, apply on the example file
: >"$T/calls"
mkdir -p "$XDG_CONFIG_HOME"
printf '[Theme]\nname=breeze-dark\n' >"$XDG_CONFIG_HOME/plasmarc"
printf '[TabBox]\nLayoutName=thumbnail_grid\n' >"$XDG_CONFIG_HOME/kwinrc"
out=$("$cli" status)
check "status runs clean and prints installed, style and prereqs" \
    '[[ $out == *Installed* && $out == *"Plasma style:"* && $out == *breeze-dark* && $out == *Prerequisites* && $out == *thumbnail_grid* ]]'
check "status never calls evaluateScript" '! grep -q evaluateScript "$T/calls"'

out=$("$cli" install calendar --dry-run)
check "install calendar --dry-run resolves to clock" '[[ $out == *"would install clock"* ]]'

out=$("$cli" --help)
check "--help last line is not truncated" \
    '[[ $out == *"only makes it available: add it from \"Add Widgets…\" where you want it."* ]] && [[ $out != *"set -euo pipefail"* ]]'

out=$("$cli" remove calendar --dry-run)
check "remove calendar --dry-run resolves to clock" '[[ $out == *"clock"* ]]'

out=$("$cli" install springscale)
check "print_next_steps prints no empty header for springscale" '[[ $out != *"Next steps:"* ]]'

out=$("$cli" list)
check "list includes display names and a modules section" \
    '[[ $out == *clock* && $out == *"Mocha Calendar"* && $out == *"Modules (opt-in)"* && $out == *panel-layouts* ]]'

"$cli" install terminal >/dev/null
out=$(printf '\n' | "$cli" 2>&1) || true
check "empty terminal checklist cancels and keeps installed items" \
    '[[ $out == *"No changes made."* ]] && [ -f "$XDG_CONFIG_HOME/starship.toml" ] && [ -s "$XDG_STATE_HOME/mocha-plasma/modules/terminal/manifest.tsv" ]'
"$cli" remove terminal >/dev/null

for preset in desktop-card surf-bar surf-grouped dock full; do
    before=$(find "$HOME" | wc -l)
    out=$("$cli" setup --dry-run "$preset")
    check "setup --dry-run $preset exits 0, creates no files, prints steps" \
        '[ "$(find "$HOME" | wc -l)" = "$before" ] && [[ $out == *"setup $preset (dry-run)"* || $out == *"dry-run"* ]] && [[ $out == *would* ]]'
done
out=$("$cli" setup --dry-run nosuchpreset 2>&1) && bad "unknown setup preset exits non-zero" || \
    check "unknown setup preset exits non-zero" '[[ $out == *"unknown preset"* ]]'

out=$("$cli" apply --dry-run "$repo/config.example.toml")
check "apply --dry-run config.example.toml validates cleanly" \
    '[[ $out == *"would install clock"* && $out == *"would make mocha-surf the panel style"* ]]'

mkdir -p "$XDG_CONFIG_HOME" "$XDG_STATE_HOME/mocha-plasma"
printf '[Containments][1]\nactivityId=test\n' >"$XDG_CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
# a Plasma that answers: no stack yet, each added widget gets an id and a height of 100
cp "$T/bin/qdbus6" "$T/qdbus6.saved"
cat >"$T/bin/qdbus6" <<EOF
#!/bin/bash
echo "qdbus6 \$*" >>"$T/calls"
case "\$*" in
    *addWidget*) echo "id 7" ;;
    *"w.id == 7"*) n=\$(grep -c addWidget "$T/calls"); echo "\$(( 48 + (n - 1) * 100 )) 100" ;;
    *) echo "" ;;
esac
EOF
chmod +x "$T/bin/qdbus6"
: >"$T/calls"
out=$("$cli" setup desktop-card)
check "setup desktop-card backs up appletsrc with a timestamp" \
    'ls "$XDG_STATE_HOME"/mocha-plasma/plasma-org.kde.plasma.desktop-appletsrc.[0-9]*-[0-9]* >/dev/null 2>&1 && [[ $out == *"backed up"* ]]'
check "setup desktop-card places three sections" '[[ $out == *"placed the stacked card (3 widgets)"* ]]'
check "setup desktop-card puts each section where the one above ends" \
    'grep -q "addWidget(.*stats., 48, 248," "$T/calls"'
printf '#!/bin/bash\necho "qdbus6 $*" >>"%s/calls"\necho "clock, weather, stats"\n' "$T" >"$T/bin/qdbus6"
out=$("$cli" setup desktop-card)
check "setup desktop-card leaves an existing stack alone" \
    '[[ $out == *"already has a stacked card"* ]] && [ "$(grep -c addWidget "$T/calls")" = 3 ]'
cp "$T/qdbus6.saved" "$T/bin/qdbus6"

[ $fails = 0 ] && echo "CLI test passed" || { echo "CLI test: $fails failure(s)"; exit 1; }
