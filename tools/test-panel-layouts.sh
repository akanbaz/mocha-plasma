#!/usr/bin/env bash
# Test the panel-layouts module in a throwaway Plasma session: its own D-Bus, home folder and a
# virtual KWin, so your real desktop is never touched. Installs the module and most widgets,
# adds each template the way "Add Panel" does (loadTemplate) and checks the panel it makes.
#   python3 tools/build.py && tools/test-panel-layouts.sh
# Needs: kwin_wayland, plasmashell, dbus-run-session, qdbus6, kpackagetool6.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

if [[ -z "${LAYOUTS_TEST_INNER:-}" ]]; then
    for tool in kwin_wayland plasmashell dbus-run-session qdbus6 kpackagetool6; do
        command -v "$tool" >/dev/null 2>&1 || { echo "needs $tool" >&2; exit 2; }
    done
    [ -d "$root/build/io.github.akanbaz.mocha.launcher" ] || { echo "build first: python3 tools/build.py" >&2; exit 2; }
    work=$(mktemp -d -t mocha-layouts.XXXXXX)
    export HOME="$work/home"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
    export XDG_CACHE_HOME="$HOME/.cache" XDG_STATE_HOME="$HOME/.local/state"
    export XDG_RUNTIME_DIR="$work/runtime"
    mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME"
    mkdir -m 700 "$XDG_RUNTIME_DIR"
    export WAYLAND_DISPLAY=wayland-mocha-layouts QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6
    unset DISPLAY DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER XAUTHORITY
    exec setsid dbus-run-session -- env LAYOUTS_TEST_INNER=1 LAYOUTS_TEST_WORK="$work" "$0"
fi

work=${LAYOUTS_TEST_WORK:?}
case "$HOME" in "$work"/*) ;; *) echo "refusing to run: HOME is not isolated" >&2; exit 2 ;; esac
case "${DBUS_SESSION_BUS_ADDRESS:-}" in *"/run/user/"*"/bus"*|"") echo "refusing to run: not on a private bus" >&2; exit 2 ;; esac

failed=0
cleanup() {
    local status=$?
    set +e
    if [ $status -ne 0 ] || [ $failed -ne 0 ]; then echo "logs kept in $work"; else rm -rf "$work"; fi
    # everything this private session started (KWin, Plasma, activated services) is in our group
    trap - EXIT
    local pid; for pid in $(ps -o pid= -g "$(ps -o pgid= $$ | tr -d ' ')"); do
        [ "$pid" = $$ ] || [ "$pid" = "$PPID" ] || kill "$pid" 2>/dev/null
    done
    exit $((status || failed))
}
trap cleanup EXIT
fail() { echo "FAIL: $*"; failed=1; }
ok() { echo "    ok: $*"; }
shell() { qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1"; }
wait_for() { local tries=$1; shift; for ((i = 0; i < tries; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 0.5; done; return 1; }

echo "==> virtual KWin, widgets (all but Mocha Well) and the module"
kwin_wayland --virtual --no-lockscreen --no-global-shortcuts --socket "$WAYLAND_DISPLAY" \
    --width 1920 --height 1080 >"$work/kwin.log" 2>&1 &
wait_for 60 test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" || { cat "$work/kwin.log"; exit 1; }
for w in launcher media stats vpn power; do
    kpackagetool6 -t Plasma/Applet -i "$root/build/io.github.akanbaz.mocha.$w" >/dev/null
done
bash "$root/modules/panel-layouts/install.sh" | tail -2 | sed 's/^/    /'

echo "==> Plasma"
plasmashell --no-respawn >>"$work/plasma.log" 2>&1 &
wait_for 120 shell "print('up')" || { tail -40 "$work/plasma.log"; exit 1; }
sleep 2

# add a template like Add Panel does; print "location|hiding|widget[style,flat]…" of the new panel,
# then remove it so the next template finds the top edge free again
add_template() {
    local new
    new=$(shell "
        var before = panelIds.slice();
        loadTemplate('io.github.akanbaz.mocha.panel.$1');
        print(panelIds.filter(function (id) { return before.indexOf(id) < 0; }).join(','));")
    [ -n "$new" ] || { echo "no new panel"; return; }
    sleep 0.5   # widgets a script removes are gone only once that script has returned
    shell "
        var p = panelById($new);
        print(p.location + '|' + p.hiding + '|' + p.widgets().map(function (w) {
            w.currentConfigGroup = ['General'];
            var s = w.readConfig('style', ''), f = w.readConfig('flat', '');
            return w.type.replace('io.github.akanbaz.mocha.', 'M.').replace('org.kde.plasma.', '')
                   + (s ? '[' + s + ']' : '') + (f === true || f === 'true' ? '[flat]' : '');
        }).join(' '));
        p.remove();"
    sleep 0.5
}
expect() {   # name, got, expected
    if [ "$2" = "$3" ]; then ok "$1"; else fail "$1"; echo "      got:      $2"; echo "      expected: $3"; fi
}

islands=$(add_template islands)
echo "    islands: $islands"
expect "Mocha Islands: top bar, graphite pills, clock and power at the end" "$islands" \
    "top|none|M.launcher panelspacer M.media[graphite] M.stats[graphite] M.vpn systemtray showdesktop digitalclock M.power"

surf=$(add_template surf)
echo "    surf: $surf"
expect "Mocha Surf: same bar, dodges windows" "$surf" \
    "top|dodgewindows|M.launcher panelspacer M.media[graphite] M.stats[graphite] M.vpn systemtray showdesktop digitalclock M.power"

grouped=$(add_template surf-grouped)
echo "    surf-grouped (no Well installed): $grouped"
expect "Mocha Surf Grouped leaves out a widget that isn't installed, no placeholder" "$grouped" \
    "top|dodgewindows|M.launcher M.media[graphite] panelspacer digitalclock panelspacer M.stats[compact] M.vpn[flat] systemtray M.power"

# installed while Plasma runs, as a user would before opening Add Panel
kpackagetool6 -t Plasma/Applet -i "$root/build/io.github.akanbaz.mocha.well" >/dev/null
sleep 1
grouped=$(add_template surf-grouped)
echo "    surf-grouped (with Well): $grouped"
expect "Mocha Surf Grouped puts the Well before the right-hand group" "$grouped" \
    "top|dodgewindows|M.launcher M.media[graphite] panelspacer digitalclock panelspacer M.well M.stats[compact] M.vpn[flat] systemtray M.power"

# with the top edge taken, a template goes to the bottom (Plasma's default panel is at the bottom
# on a fresh home: remove it first so the bottom is free)
shell "panelIds.forEach(function (id) { panelById(id).remove(); }); var p = new Panel(); p.location = 'top';" >/dev/null
sleep 1
where=$(add_template islands)
expect "with the top taken, the bar goes to the bottom" "${where%%|*}" "bottom"

[ $failed = 0 ] && echo "Panel layouts test passed."
