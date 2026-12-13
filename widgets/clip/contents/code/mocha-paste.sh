#!/usr/bin/env bash
# mocha-paste: paste the current clipboard into the focused window.
# Used by the Mocha Clipboard widget after it sets the clipboard and closes.
# Waits until focus has really returned to the app you were using (not the
# clipboard popup), then sends Ctrl+V, or Ctrl+Shift+V in terminals.
# Needs ydotoold (systemctl --user enable --now ydotool.service).
set -u

js="$(dirname "$(readlink -f "$0")")/active-class.js"

# Print the resource class of the active window (empty if KWin doesn't answer).
active_class() {
    [ -f "$js" ] || return 0
    local ts name id out
    ts=$(date '+%Y-%m-%d %H:%M:%S.%N' | cut -c1-23)
    name="mochapaste$$_$RANDOM"
    id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$js" "$name" 2>/dev/null) || return 0
    qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null 2>&1
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null 2>&1
    for _ in $(seq 1 25); do   # up to ~0.5 s for the answer to reach the journal
        out=$(journalctl --user --since "$ts" -o cat --no-pager 2>/dev/null | grep -m1 -oP 'MOCHAACTIVE \K.*')
        [ -n "$out" ] && { echo "$out"; return 0; }
        sleep 0.02
    done
}

# Wait (up to ~1.2 s) for focus to leave plasmashell, i.e. for the popup to be
# gone and the previous app to be active again.
sleep 0.08
cls=""
for _ in $(seq 1 8); do
    cls=$(active_class)
    case "${cls,,}" in
        ""|*plasmashell*) sleep 0.08 ;;
        *) break ;;
    esac
done

# evdev keycodes: 29 = Left Ctrl, 42 = Left Shift, 47 = V
case "${cls,,}" in
    *konsole*|*alacritty*|*kitty*|*foot*|*wezterm*|*ghostty*|*yakuake*|*terminal*|*tilix*|*terminator*)
        keys="29:1 42:1 47:1 47:0 42:0 29:0" ;;
    *)
        keys="29:1 47:1 47:0 29:0" ;;
esac

exec ydotool key $keys
