#!/usr/bin/env bash
# Prints "x y areaX areaY areaW areaH popupW popupH": the pointer position, the usable
# area of the screen it is on (global logical coordinates, from KWin) and the
# clipboard popup size in grid units (arguments 1 and 2, from the widget settings).
here="$(dirname "$(readlink -f "$0")")"
out=$(python3 "$here/kwin-ask.py" "$here/cursor.js" 1) || exit 1
echo "$out ${1:-26} ${2:-25}"
