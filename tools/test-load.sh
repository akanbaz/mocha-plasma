#!/usr/bin/env bash
# Load every built widget in plasmoidviewer (from plasma-sdk) without showing a window,
# and print the QML warnings and errors each one produces. Needs a build first:
#   python3 tools/build.py && tools/test-load.sh [name …]
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
secs="${SECS:-6}"
names=("$@")
[ ${#names[@]} -gt 0 ] || mapfile -t names < <(ls "$root/widgets")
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
