#!/usr/bin/env bash
# mocha-paste: paste the current clipboard into the focused window.
# Used by the Mocha Clipboard widget after it sets the clipboard and closes.
# Waits until focus has really returned to the app you were using (not the
# clipboard popup), then sends Ctrl+V, or Ctrl+Shift+V in terminals.
# Needs ydotoold (systemctl --user enable --now ydotool.service). KWin answers over D-Bus
# (kwin-ask.py, with python-gobject; without it, through the user journal).
# Copying to the clipboard is the widget's job; this helper only sends the paste keys.
# Missing or failing ydotool exits non-zero and prints a machine-detectable line on stderr:
#   mocha-paste: ydotool missing
#   mocha-paste: ydotool failed
set -u

here="$(dirname "$(readlink -f "$0")")"

if ! command -v ydotool >/dev/null 2>&1; then
    printf 'mocha-paste: ydotool missing\n' >&2
    exit 127
fi

# Print the resource class of the active window (empty if KWin doesn't answer).
active_class() { python3 "$here/kwin-ask.py" "$here/active-class.js" 0.5 2>/dev/null; }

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

# evdev keycodes: 29 = Left Ctrl, 42 = Left Shift; V is wherever "v" is in your layout
# (47 on QWERTY and AZERTY, 52 on Dvorak), so the paste works on any keyboard layout.
v=$(python3 "$here/paste-key.py" 2>/dev/null)
[[ $v =~ ^[0-9]+$ ]] || v=47
case "${cls,,}" in
    *konsole*|*alacritty*|*kitty*|*foot*|*wezterm*|*ghostty*|*yakuake*|*terminal*|*tilix*|*terminator*)
        keys="29:1 42:1 $v:1 $v:0 42:0 29:0" ;;
    *)
        keys="29:1 $v:1 $v:0 29:0" ;;
esac

# keys is a space-separated list of ydotool key specs built above
# shellcheck disable=SC2086
ydotool key $keys
rc=$?
if [ "$rc" -ne 0 ]; then
    printf 'mocha-paste: ydotool failed\n' >&2
    exit "$rc"
fi
