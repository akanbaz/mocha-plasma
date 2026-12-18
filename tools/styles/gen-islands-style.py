#!/usr/bin/env python3
"""Generate the "Mocha Islands" Plasma style: graphite capsule panels with a fine rim.

Only panel backgrounds are drawn; everything else (popups, tooltips...) falls back to the
default Plasma style, and colours keep following the Catppuccin Mocha colour scheme (no
colors file). Used by the Mocha Islands panel theme (mocha-panel-theme); Mocha Classic uses
the default style.

Usage: gen-islands-style.py [style dir]  (default ~/.local/share/plasma/desktoptheme/mocha-islands)
"""
import json
import pathlib
import sys

RADIUS = 14            # a little under half the 36 px bar: nearly round ends, and Plasma keeps a middle row to stretch
FILL = "#11111b"       # Catppuccin Mocha crust
RIM_COLOR = "#2c2c3d"   # crust lifted ~15% towards white: the fine rim
TRANSLUCENT_OPACITY = 0.86
OPAQUE_OPACITY = 0.95


def frame(prefix, opacity, y0, margins):
    """One FrameSvg frame. Every piece is a single plain shape (Plasma's SVG engine
    mis-measures <g> groups); the rim is the outer pixel of each piece's gradient fill."""
    p = prefix + "-" if prefix else ""
    m = "mask-" + p
    left, right, top, bottom = margins
    r = RADIUS
    rim_at = (r - 1.0) / r          # where the 1 px rim starts, as a gradient offset
    base = f'stop-color="{FILL}" stop-opacity="{opacity}"'
    edge = f'stop-color="{RIM_COLOR}" stop-opacity="{max(opacity, 0.9)}"'
    defs, out = [], [
        f'<rect id="{p}hint-top-margin" x="600" y="{y0}" width="1" height="{top}" fill="none"/>',
        f'<rect id="{p}hint-bottom-margin" x="610" y="{y0}" width="1" height="{bottom}" fill="none"/>',
        f'<rect id="{p}hint-left-margin" x="600" y="{y0 + 30}" width="{left}" height="1" fill="none"/>',
        f'<rect id="{p}hint-right-margin" x="600" y="{y0 + 40}" width="{right}" height="1" fill="none"/>',
        f'<rect id="{p}hint-stretch-borders" x="600" y="{y0 + 50}" width="1" height="1" fill="none"/>',
    ]
    corners = {
        # name: (x, dy, path, arc centre within the piece)
        "topleft": (20, 0, f"M{r},0 L{r},{r} L0,{r} A{r},{r} 0 0 1 {r},0 Z", (r, r)),
        "topright": (80, 0, f"M0,0 L0,{r} L{r},{r} A{r},{r} 0 0 0 0,0 Z", (0, r)),
        "bottomleft": (20, 60, f"M{r},{r} L{r},0 L0,0 A{r},{r} 0 0 0 {r},{r} Z", (r, 0)),
        "bottomright": (80, 60, f"M{r},0 L0,0 L0,{r} A{r},{r} 0 0 0 {r},0 Z", (0, 0)),
    }
    for name, (x, dy, d, (cx, cy)) in corners.items():
        gid = f"g-{p}{name}"
        # userSpaceOnUse coordinates are the piece's own (its transform applies), so the
        # arc centre is given within the piece
        defs.append(f'<radialGradient id="{gid}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r}">'
                    f'<stop offset="0" {base}/><stop offset="{rim_at:.4f}" {base}/>'
                    f'<stop offset="{min(1, rim_at + 0.6 / r):.4f}" {edge}/><stop offset="1" {edge}/></radialGradient>')
        out.append(f'<path id="{p}{name}" d="{d}" transform="translate({x},{y0 + dy})" fill="url(#{gid})"/>')
        out.append(f'<path id="{m}{name}" transform="translate({x},{y0 + 160 + dy})" d="{d}" fill="#ffffff"/>')
    edges = {
        # name: (x, dy, w, h, gradient line from the outer edge inwards: x1,y1,x2,y2)
        "top": (160, 0, 24, r, (0, 0, 0, 1)),
        "bottom": (160, 60, 24, r, (0, 1, 0, 0)),
        "left": (220, 0, r, 20, (0, 0, 1, 0)),
        "right": (260, 0, r, 20, (1, 0, 0, 0)),
        "center": (320, 0, 24, 20, None),
    }
    for name, (x, dy, w, hh, g) in edges.items():
        if g is None:
            fill = f'fill="{FILL}" fill-opacity="{opacity}"'
        else:
            gid = f"g-{p}{name}"
            depth = hh if name in ("top", "bottom") else w
            px = 1.0 / depth
            defs.append(f'<linearGradient id="{gid}" x1="{g[0]}" y1="{g[1]}" x2="{g[2]}" y2="{g[3]}">'
                        f'<stop offset="0" {edge}/><stop offset="{px:.4f}" {edge}/>'
                        f'<stop offset="{min(1, px * 1.6):.4f}" {base}/><stop offset="1" {base}/></linearGradient>')
            fill = f'fill="url(#{gid})"'
        out.append(f'<rect id="{p}{name}" x="{x}" y="{y0 + dy}" width="{w}" height="{hh}" {fill}/>')
        out.append(f'<rect id="{m}{name}" x="{x}" y="{y0 + 160 + dy}" width="{w}" height="{hh}" fill="#ffffff"/>')
    return ["<defs>"] + defs + ["</defs>"] + out


def svg(opacity):
    lines = ['<?xml version="1.0" encoding="UTF-8"?>',
             '<svg xmlns="http://www.w3.org/2000/svg" width="700" height="400" viewBox="0 0 700 400">']
    lines += frame("", opacity, 20, (RADIUS, RADIUS, RADIUS, RADIUS))
    lines += [
        '<rect id="thick-hint-top-margin" x="640" y="10" width="1" height="2" fill="none"/>',
        '<rect id="thick-hint-bottom-margin" x="650" y="10" width="1" height="2" fill="none"/>',
        '<rect id="thick-hint-left-margin" x="640" y="20" width="2" height="1" fill="none"/>',
        '<rect id="thick-hint-right-margin" x="640" y="30" width="2" height="1" fill="none"/>',
        '<rect id="thick-center" x="660" y="10" width="2" height="2" fill="none"/>',
    ]
    # No per-edge ("north", "south"...) frames: their short end margins left the stretch
    # between the round end caps and the panel's content unpainted on full-width bars.
    lines.append("</svg>")
    return "\n".join(lines) + "\n"


def main():
    base = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else \
        pathlib.Path.home() / ".local/share/plasma/desktoptheme/mocha-islands"
    for sub, opacity in {"widgets": TRANSLUCENT_OPACITY, "translucent/widgets": TRANSLUCENT_OPACITY,
                         "solid/widgets": OPAQUE_OPACITY, "opaque/widgets": OPAQUE_OPACITY}.items():
        t = base / sub / "panel-background.svg"
        t.parent.mkdir(parents=True, exist_ok=True)
        t.write_text(svg(opacity))
    (base / "metadata.json").write_text(json.dumps({
        "KPackageStructure": "Plasma/Theme",
        "KPlugin": {"Authors": [{"Name": "akanbaz"}], "Category": "Plasma Theme",
                    "Description": "Graphite capsule panels with a fine rim, for the Mocha Islands panel theme",
                    "EnabledByDefault": True, "Id": "mocha-islands", "License": "GPL-2.0-or-later",
                    "Name": "Mocha Islands", "Version": "0.1.0", "Website": "https://github.com/akanbaz/mocha-plasma",
                    "BugReportUrl": "https://github.com/akanbaz/mocha-plasma/issues"},
        "X-Plasma-API": "5.0",
        "FallbackTheme": "default",
    }, indent=4) + "\n")
    print(f"wrote {base}")


if __name__ == "__main__":
    main()
