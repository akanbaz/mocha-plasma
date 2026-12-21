#!/usr/bin/env bash
# Load every built widget in plasmoidviewer (from plasma-sdk) without showing a window,
# and print the QML warnings and errors each one produces. Needs a build first:
#   python3 tools/build.py && tools/test-load.sh [name …]
# Always runs in a throwaway HOME, XDG dirs and session bus, so a direct invocation
# cannot touch the real $HOME or the live Plasma session.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"

if [[ -z "${MOCHA_LOAD_TEST_INNER:-}" ]]; then
    command -v dbus-run-session >/dev/null 2>&1 || { echo "needs dbus-run-session" >&2; exit 2; }
    command -v plasmoidviewer >/dev/null 2>&1 || { echo "needs plasmoidviewer" >&2; exit 2; }
    work=$(mktemp -d -t mocha-load.XXXXXX) || exit 1
    cleanup() {
        local doc="${XDG_RUNTIME_DIR:-}/doc"
        if [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -e "$doc" ]; then
            fusermount3 -uz "$doc" 2>/dev/null || fusermount -uz "$doc" 2>/dev/null \
                || umount -l "$doc" 2>/dev/null || true
        fi
        rm -rf -- "$work"
    }
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    export HOME="$work/home"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
    export XDG_CACHE_HOME="$HOME/.cache" XDG_STATE_HOME="$HOME/.local/state"
    export XDG_RUNTIME_DIR="$work/runtime"
    mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME"
    mkdir -m 700 "$XDG_RUNTIME_DIR"
    mkdir -p "$XDG_CONFIG_HOME/xdg-desktop-portal"
    printf '%s\n' '[preferred]' 'default=none' >"$XDG_CONFIG_HOME/xdg-desktop-portal/portals.conf"
    export GTK_USE_PORTAL=0
    unset DISPLAY WAYLAND_DISPLAY SESSION_MANAGER XAUTHORITY DBUS_SESSION_BUS_ADDRESS
    dbus-run-session -- env MOCHA_LOAD_TEST_INNER=1 MOCHA_LOAD_TEST_WORK="$work" \
        GTK_USE_PORTAL=0 bash "$root/tools/test-load.sh" "$@"
    exit $?
fi

work=${MOCHA_LOAD_TEST_WORK:?}
case "$HOME" in "$work"/*) ;; *) echo "refusing to run: HOME is not isolated" >&2; exit 2 ;; esac

secs="${SECS:-6}"
names=("$@")
if [ ${#names[@]} -eq 0 ]; then
    for d in "$root/widgets"/*/; do
        [ -d "$d" ] || continue
        names+=("$(basename "$d")")
    done
fi
fail=0
for n in "${names[@]}"; do
    dir="$root/build/io.github.akanbaz.mocha.$n"
    [ -d "$dir" ] || { echo "== $n: not built"; fail=1; continue; }
    for form in planar horizontal; do
        log=$(QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="*.warning=true;qml=true;js=true" QT_QPA_PLATFORM=offscreen timeout "$secs" plasmoidviewer -a "$dir" -f "$form" 2>&1)
        # keep lines about this widget's own files, minus known harmless noise
        errs=$(echo "$log" | grep -E "mocha\.$n" \
                 | grep -vE 'Binding loop|QFont::setPointSize' | sort -u | head -15)
        if [ -n "$errs" ]; then
            echo "== $n ($form): problems"; echo "$errs" | sed 's/^/   /'; fail=1
        else
            echo "== $n ($form): ok"
        fi
    done
done
exit $fail
