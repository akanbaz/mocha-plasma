#!/usr/bin/env bash
# Prints "x y areaX areaY areaW areaH popupW popupH": the pointer position, the usable
# area of the screen it is on (global logical coordinates, from KWin) and the
# clipboard popup size in grid units (arguments 1 and 2, from the widget settings).
js="$(dirname "$(readlink -f "$0")")/cursor.js"
ts=$(date '+%Y-%m-%d %H:%M:%S.%N' | cut -c1-23)
name="mochacursor$$"
id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$js" "$name" 2>/dev/null) || exit 1
qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null 2>&1
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null 2>&1
for _ in $(seq 1 50); do   # up to ~1 s for KWin's answer to reach the journal
    out=$(journalctl --user --since "$ts" -o cat --no-pager 2>/dev/null | grep -m1 -oP 'MOCHACURSOR \K.*')
    if [ -n "$out" ]; then
        w=${1:-26}; h=${2:-25}   # popup size in grid units
        echo "$out $w $h"; exit 0
    fi
    sleep 0.02
done
exit 1
