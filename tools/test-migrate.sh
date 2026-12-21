#!/usr/bin/env bash
# Test "mocha-plasma migrate" in a throwaway Plasma session: its own D-Bus, home folder and a
# virtual KWin, so your real desktop is never touched. Makes fake "legacy" copies of the widgets
# (id test.legacy.mocha<name>), puts them on a panel and the desktop, migrates, and checks that
# the replacements sit in the same places with the same settings and shortcuts, also after a
# Plasma restart. Covers a narrow Mocha Well right before another widget (order must hold) and a
# clipboard inside the system tray (Plasma 6.8 keeps tray items inside the tray itself).
#   python3 tools/build.py && tools/test-migrate.sh
# Needs: kwin_wayland, plasmashell, dbus-run-session, qdbus6, kpackagetool6.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

if [[ -z "${MIGRATE_TEST_INNER:-}" ]]; then
    for tool in kwin_wayland plasmashell dbus-run-session qdbus6 kpackagetool6; do
        command -v "$tool" >/dev/null 2>&1 || { echo "needs $tool" >&2; exit 2; }
    done
    [ -d "$root/build/io.github.akanbaz.mocha.clock" ] || { echo "build first: python3 tools/build.py" >&2; exit 2; }
    work=$(mktemp -d -t mocha-migrate.XXXXXX)
    export HOME="$work/home"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
    export XDG_CACHE_HOME="$HOME/.cache" XDG_STATE_HOME="$HOME/.local/state"
    export XDG_RUNTIME_DIR="$work/runtime"
    mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME"
    mkdir -m 700 "$XDG_RUNTIME_DIR"
    export WAYLAND_DISPLAY=wayland-mocha-migrate QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6
    unset DISPLAY DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER XAUTHORITY
    exec dbus-run-session -- env MIGRATE_TEST_INNER=1 MIGRATE_TEST_WORK="$work" "$0"
fi

work=${MIGRATE_TEST_WORK:?}
case "$HOME" in "$work"/*) ;; *) echo "refusing to run: HOME is not isolated" >&2; exit 2 ;; esac
case "${DBUS_SESSION_BUS_ADDRESS:-}" in *"/run/user/"*"/bus"*|"") echo "refusing to run: not on a private bus" >&2; exit 2 ;; esac

kwin_pid="" plasma_pid="" failed=0
cleanup() {
    local status=$?
    set +e
    [ -n "$plasma_pid" ] && kill "$plasma_pid" 2>/dev/null
    [ -n "$kwin_pid" ] && kill "$kwin_pid" 2>/dev/null
    sleep 1
    if [ $status -ne 0 ] || [ $failed -ne 0 ]; then echo "logs kept in $work"; else rm -rf "$work"; fi
    exit $((status || failed))
}
trap cleanup EXIT
fail() { echo "FAIL: $*"; failed=1; }
ok() { echo "    ok: $*"; }
shell() { qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1"; }
wait_for() { local tries=$1; shift; for ((i = 0; i < tries; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 0.5; done; return 1; }
start_plasma() {
    plasmashell --no-respawn >>"$work/plasma.log" 2>&1 &
    plasma_pid=$!
    wait_for 120 shell "print('up')" || { tail -40 "$work/plasma.log"; exit 1; }
    sleep 2
}

echo "==> virtual KWin and legacy widget copies"
kwin_wayland --virtual --no-lockscreen --no-global-shortcuts --socket "$WAYLAND_DISPLAY" \
    --width 1920 --height 1080 >"$work/kwin.log" 2>&1 &
kwin_pid=$!
wait_for 60 test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" || { cat "$work/kwin.log"; exit 1; }
for pair in stats:stats vpn:vpn weather:weather agenda:clock well:well clip:clip; do
    old=${pair%%:*} src=${pair#*:}
    d="$work/legacy/test.legacy.mocha$old"
    mkdir -p "$work/legacy" && cp -r "$root/build/io.github.akanbaz.mocha.$src" "$d"
    sed -i "s/\"io.github.akanbaz.mocha.$src\"/\"test.legacy.mocha$old\"/" "$d/metadata.json"
    kpackagetool6 -t Plasma/Applet -i "$d" >/dev/null
done

echo "==> Plasma with legacy widgets on a panel and the desktop"
start_plasma
panel_id=$(shell "
    var p = new Panel();
    p.location = 'top'; p.height = 40;
    p.addWidget('test.legacy.mochastats');
    p.addWidget('org.kde.plasma.digitalclock');
    p.addWidget('test.legacy.mochawell');
    p.addWidget('test.legacy.mochavpn').globalShortcut = 'Meta+Shift+J';
    p.addWidget('org.kde.plasma.systemtray');
    p.widgets('test.legacy.mochastats').forEach(function (w) {
        w.currentConfigGroup = ['General']; w.writeConfig('style', 'graphite'); w.writeConfig('showGpu', false);
    });
    var d = desktops()[0];
    d.addWidget('test.legacy.mochaweather', 300, 200, 400, 300);
    var a = d.addWidget('test.legacy.mochaagenda', 800, 200, 400, 300);
    a.currentConfigGroup = ['General']; a.writeConfig('days', 5);
    print(p.id);
")
sleep 3
tray="var t = panelById($panel_id).widgets('org.kde.plasma.systemtray')[0];
    function kids() { t.currentConfigGroup = ['Applets']; return String(t.configGroups).split(',').filter(function (k) { return k; }); }
    function kid(plugin) { return kids().filter(function (k) { t.currentConfigGroup = ['Applets', k]; return t.readConfig('plugin') == plugin; })[0]; }"
# put a legacy clipboard in the tray (hidden, as on a real desktop), then give it a shortcut and a setting
shell "$tray
    t.currentConfigGroup = ['General'];
    ['extraItems', 'knownItems', 'hiddenItems'].forEach(function (key) {
        var v = String(t.readConfig(key) || '').split(',').filter(function (s) { return s; });
        v.push('test.legacy.mochaclip'); t.writeConfig(key, v);
    });" >/dev/null
wait_for 20 test -n "$(shell "$tray print(kid('test.legacy.mochaclip') || '')")" || fail "legacy clipboard never showed up in the tray"
shell "$tray var k = kid('test.legacy.mochaclip');
    t.currentConfigGroup = ['Applets', k, 'Shortcuts']; t.writeConfig('global', 'Meta+Alt+V');
    t.currentConfigGroup = ['Applets', k, 'Configuration', 'General']; t.writeConfig('popupWidth', 777);" >/dev/null
order() {
    # print() adds no newline, so each query prints one joined string. Panels keep an explicit
    # order (index); a narrow widget's x can tie with its neighbour's, so don't sort by x
    shell "var ws = panelById($panel_id).widgets().slice().sort(function (a, b) { return a.index - b.index; });
        print(ws.map(function (w) { return w.type; }).join(' '));"
}
desk_spots() {   # type x y per desktop card, one per line, legacy ids mapped to the new ones
    shell "print(desktops()[0].widgets().map(function (w) {
        return w.type + ' ' + Math.round(w.geometry.x) + ' ' + Math.round(w.geometry.y); }).join('\\n'));" \
        | sed -E 's/^test\.legacy\.mochaagenda /io.github.akanbaz.mocha.clock /; s/^test\.legacy\.mocha/io.github.akanbaz.mocha./' | sort
}
# Without a GPU (GitHub's containers) KWin draws nothing after the first frame, so Plasma never
# finishes laying out panels and the desktop: slot order and card positions are arbitrary there.
# Those runs check what doesn't depend on layout (types, settings, shortcuts, tray); order and
# positions are checked wherever there is a GPU.
types() { tr ' ' '\n' <<<"$1" | cut -d' ' -f1 | sort | tr '\n' ' '; }
has_gpu=1
compgen -G "/dev/dri/renderD*" >/dev/null || has_gpu=0
before=$(order)
spots_before=$(desk_spots)
echo "    panel before: $before"

echo "==> dry run changes nothing"
out=$("$root/mocha-plasma" migrate --from test.legacy.mocha)
echo "$out" | sed 's/^/    /'
grep -q "6 widget(s) to replace" <<<"$out" && ok "dry run lists all six, tray item included" || fail "dry run count"
if [ "$has_gpu" -eq 1 ]; then
    [ "$(order)" = "$before" ] && ok "panel unchanged" || fail "dry run changed the panel"
else
    [ "$(types "$(order)")" = "$(types "$before")" ] && ok "panel unchanged (types; no GPU, so order isn't checked)" || fail "dry run changed the panel"
fi

echo "==> migrate --apply"
"$root/mocha-plasma" migrate --from test.legacy.mocha --apply | sed 's/^/    /'
sleep 3
check() {
    local after; after=$(order)
    echo "    panel: $after"
    local want="io.github.akanbaz.mocha.stats org.kde.plasma.digitalclock io.github.akanbaz.mocha.well io.github.akanbaz.mocha.vpn org.kde.plasma.systemtray"
    if [ "$has_gpu" -eq 1 ]; then
        [ "$after" = "$want" ] && ok "panel order kept (Well still right before VPN), widgets replaced" || fail "panel order or types wrong"
    else
        [ "$(types "$after")" = "$(types "$want")" ] && ok "panel widgets replaced" || fail "panel types wrong"
        echo "    skip: panel order (no GPU: Plasma doesn't lay the panel out)"
    fi
    local sc; sc=$(shell "print(panelById($panel_id).widgets('io.github.akanbaz.mocha.vpn').map(function (w) { return w.globalShortcut; }).join(' '));")
    [ "$sc" = "Meta+Shift+J" ] && ok "VPN shortcut copied" || fail "VPN shortcut: got '$sc'"
    local tr; tr=$(shell "$tray var k = kid('io.github.akanbaz.mocha.clip'), old = kid('test.legacy.mochaclip');
        t.currentConfigGroup = ['Applets', k, 'Shortcuts']; var s = t.readConfig('global');
        t.currentConfigGroup = ['Applets', k, 'Configuration', 'General']; var wd = t.readConfig('popupWidth');
        t.currentConfigGroup = ['General'];
        print([!!k, !old, s, wd, String(t.readConfig('extraItems')).indexOf('test.legacy') < 0,
               String(t.readConfig('hiddenItems')).indexOf('io.github.akanbaz.mocha.clip') >= 0].join(' '));")
    [ "$tr" = "true true Meta+Alt+V 777 true true" ] \
        && ok "tray clipboard replaced, still hidden, shortcut and setting copied" || fail "tray: got '$tr'"
    local cfg; cfg=$(shell "panelById($panel_id).widgets('io.github.akanbaz.mocha.stats').forEach(function (w) {
        w.currentConfigGroup = ['General']; print(w.readConfig('style') + ' ' + w.readConfig('showGpu')); });")
    [ "$cfg" = "graphite false" ] && ok "settings copied (style graphite, GPU off)" || fail "settings: got '$cfg'"
    local spots; spots=$(desk_spots)
    echo "$spots" | sed 's/^/    desktop: /'
    if [ "$has_gpu" -eq 1 ]; then
        [ "$spots" = "$spots_before" ] && ok "desktop cards replaced in the same spots" || fail "desktop cards moved (before: $spots_before)"
    else
        [ "$(cut -d' ' -f1 <<<"$spots")" = "$(cut -d' ' -f1 <<<"$spots_before")" ] && ok "desktop cards replaced" || fail "desktop cards: got $spots"
        echo "    skip: desktop card positions (no GPU: Plasma doesn't lay the desktop out)"
    fi
    local agenda; agenda=$(shell "desktops()[0].widgets('io.github.akanbaz.mocha.clock').forEach(function (w) {
        w.currentConfigGroup = ['General']; print(w.readConfig('groupByDay') + ' ' + w.readConfig('eventDays')); });")
    [ "$agenda" = "true 5" ] && ok "agenda became a clock grouped by day, 5 days" || fail "agenda not converted: '$agenda'"
    grep -q 'test.legacy' <<<"$spots$after" && fail "legacy widgets left behind" || ok "no legacy widgets left"
}
check

echo "==> after a Plasma restart"
kill "$plasma_pid"; wait "$plasma_pid" 2>/dev/null || true
start_plasma
sleep 2
check
new_clip=$(shell "$tray print(kid('io.github.akanbaz.mocha.clip') || 'none')")
grep -q "^activate widget $new_clip=Meta+Alt+V," "$XDG_CONFIG_HOME/kglobalshortcutsrc" \
    && ok "tray clipboard shortcut registered after the restart" || fail "tray clipboard shortcut not registered"

[ $failed -eq 0 ] && echo "Migration test passed."
