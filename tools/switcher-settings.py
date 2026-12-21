#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Change options in the Mocha Glass switcher's Settings.qml (used by "mocha-plasma switcher set").

    switcher-settings.py SETTINGS.qml key=value ...
    style=icons|previews  size=small|medium|large  accent=<Catppuccin accent>|#rrggbb
    columns=1-12  title=on|off
"""
import re
import sys

ACCENTS = {"rosewater": "#f5e0dc", "flamingo": "#f2cdcd", "pink": "#f5c2e7", "mauve": "#cba6f7",
           "red": "#f38ba8", "maroon": "#eba0ac", "peach": "#fab387", "yellow": "#f9e2af",
           "green": "#a6e3a1", "teal": "#94e2d5", "sky": "#89dceb", "sapphire": "#74c7ec",
           "blue": "#89b4fa", "lavender": "#b4befe"}
KEYS = {  # option -> (QML property, valid?, QML literal)
    "style": ("style", lambda v: v in ("icons", "previews"), lambda v: f'"{v}"'),
    "size": ("size", lambda v: v in ("small", "medium", "large"), lambda v: f'"{v}"'),
    "accent": ("accent", lambda v: v in ACCENTS or re.fullmatch(r"#[0-9a-fA-F]{6}", v),
               lambda v: f'"{ACCENTS.get(v, v).lower()}"'),
    "columns": ("maxColumns", lambda v: v.isdigit() and 1 <= int(v) <= 12, lambda v: str(int(v))),
    "title": ("showTitle", lambda v: v in ("on", "off"), lambda v: "true" if v == "on" else "false"),
}


def main(path, pairs):
    text = open(path).read()
    for pair in pairs:
        key, _, value = pair.partition("=")
        if key not in KEYS or not KEYS[key][1](value):
            sys.exit(f"switcher: bad option {pair!r}; use style=icons|previews size=small|medium|large "
                     "accent=<name>|#rrggbb columns=1-12 title=on|off")
        prop, _, literal = KEYS[key]
        text, n = re.subn(rf"^(\s*readonly property \w+ {prop}: )([^/\n]*?)(\s*(//.*)?)$",
                          lambda m: m.group(1) + literal(value) + m.group(3), text, count=1, flags=re.M)
        if n != 1:
            sys.exit(f"switcher: {prop} not found in {path}")
    open(path, "w").write(text)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
