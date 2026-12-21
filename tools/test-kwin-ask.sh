#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Test the clipboard widget's kwin-ask.py against a real KWin: a virtual kwin_wayland on a
# private session bus, with a throwaway HOME, so the running desktop is never involved.
# Needs kwin_wayland, qdbus6 and python-gobject.
set -u
code="$(cd "$(dirname "$0")/.." && pwd)/widgets/clip/contents/code"
T=$(mktemp -d); chmod 700 "$T"
trap 'rm -rf "$T"' EXIT
export HOME="$T" XDG_RUNTIME_DIR="$T" XDG_CONFIG_HOME="$T/.config" CODE="$code"
unset WAYLAND_DISPLAY DISPLAY
# setsid: everything the private session starts shares one process group, killed at the end
{ setsid dbus-run-session -- bash -c '
    fails=0
    check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }
    kwin_wayland --virtual --no-lockscreen --socket mocha-test-wl >"$HOME/kwin.log" 2>&1 &
    for _ in $(seq 1 50); do qdbus6 org.kde.KWin /KWin >/dev/null 2>&1 && break; sleep 0.2; done
    out=$(python3 "$CODE/kwin-ask.py" "$CODE/cursor.js")
    check "cursor.js answers over D-Bus" "[[ \$out =~ ^-?[0-9]+\ -?[0-9]+\ [0-9]+\ [0-9]+\ [0-9]+\ [0-9]+$ ]]"
    out=$(python3 "$CODE/kwin-ask.py" "$CODE/active-class.js")
    check "active-class.js answers" "[ -n \"\$out\" ]"
    out=$(bash "$CODE/mocha-cursor.sh" 26 25)
    check "mocha-cursor.sh adds the popup size" "[[ \$out == *\" 26 25\" ]]"
    echo "// never replies" >"$HOME/silent.js"
    python3 "$CODE/kwin-ask.py" "$HOME/silent.js" 0.3; rc=$?
    check "a script that never answers exits 1" "[ $rc = 1 ]"
    check "no temporary scripts left behind" "! ls \"$XDG_RUNTIME_DIR\" | grep -q mocha-kwin-"
    [ $fails = 0 ] && echo "kwin-ask test passed"
    kill 0' >"$T/out" 2>&1; } 2>/dev/null   # (bash reports the group kill as "Terminated")
cat "$T/out" | grep -E "^(PASS|FAIL)|passed"
grep -q "kwin-ask test passed" "$T/out"
