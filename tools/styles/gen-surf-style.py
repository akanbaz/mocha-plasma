#!/usr/bin/env python3
"""Generate the "Mocha Surf" Plasma style: panels drawn like the Surfboard dock's Mocha plate
(translucent Mocha base glass, a thin dark outer edge, a crisp lavender rim and a soft
inner lavender glow), so the top bar matches the dock. Derived from gen-islands-style.py.

Only panel backgrounds are drawn; everything else (popups, tooltips...) falls back to the
default Plasma style, and colours keep following the Catppuccin Mocha colour scheme (no
colors file). Used by the Mocha Surf panel theme (mocha-panel-theme).

Usage: gen-surf-style.py [style dir]  (default ~/.local/share/plasma/desktoptheme/mocha-surf)
"""
import json
import pathlib
import sys

RADIUS = 14            # a little under half the 36 px bar: nearly round ends, and Plasma keeps a middle row to stretch
FILL = "#232530"       # tuned so the bar measures the same as the dock plate (#1E1E2E at 0.92 plus Surfboard's glass light)
CRUST = "#11111b"      # the plate's dark outer edge
LAV = "#b4befe"        # the plate's lavender rim light
TRANSLUCENT_OPACITY = 0.92   # the dock plate's opacity
OPAQUE_OPACITY = 0.97


def mix(a, b, t):
    a = [int(a[i:i + 2], 16) for i in (1, 3, 5)]; b = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(a, b))


PLAIN = False   # set while drawing a rim-less frame
SOFT = False    # set while drawing the top bar: a 1 px light hairline instead of the plate's 2 px slate rim


def profile(opacity):
    """Rim profile as (pixels in from the outer edge, colour, opacity), outside to inside."""
    if PLAIN:
        return [(0.0, FILL, opacity)]
    if SOFT:
        # the bar sits against dark maximized windows, where the plate's 2 px slate rim read as a
        # harsh seam: one pixel of the fill lifted slightly toward Mocha text instead
        line = mix(FILL, "#cdd6f4", 0.12)
        return [(0.0, line, opacity), (0.99, line, opacity), (1.0, FILL, opacity)]
    # the Surfboard plate's rim, measured: two solid slate pixels, then straight into the fill
    return [(0.0, "#535462", 1.0), (1.0, "#535462", 1.0), (1.01, "#4c4d5b", 1.0), (1.85, "#4c4d5b", 1.0),
            (1.9, FILL, opacity)]


def frame(prefix, opacity, y0, margins):
    """One FrameSvg frame. Every piece is a single plain shape (Plasma's SVG engine
    mis-measures <g> groups); the rim is the outer pixel of each piece's gradient fill."""
    p = prefix + "-" if prefix else ""
    m = "mask-" + p
    left, right, top, bottom = margins
    r = RADIUS
    rim_at = (r - 1.0) / r          # where the 1 px rim starts, as a gradient offset
    base = f'stop-color="{FILL}" stop-opacity="{opacity}"'
    defs, out = [], [
        f'<rect id="{p}hint-top-margin" x="600" y="{y0}" width="1" height="{top}" fill="none"/>',
        f'<rect id="{p}hint-bottom-margin" x="610" y="{y0}" width="1" height="{bottom}" fill="none"/>',
        f'<rect id="{p}hint-left-margin" x="600" y="{y0 + 30}" width="{left}" height="1" fill="none"/>',
        f'<rect id="{p}hint-right-margin" x="600" y="{y0 + 40}" width="{right}" height="1" fill="none"/>',
        f'<rect id="{p}hint-stretch-borders" x="600" y="{y0 + 50}" width="1" height="1" fill="none"/>',
        # explicit zero insets, like Breeze: the visible card starts at the window edge, so
        # popups (notifications above all) lay their buttons out inside it
        f'<rect id="{p}hint-top-inset" x="620" y="{y0}" width="1" height="0.00000001" fill="none"/>',
        f'<rect id="{p}hint-bottom-inset" x="630" y="{y0}" width="1" height="0.00000001" fill="none"/>',
        f'<rect id="{p}hint-left-inset" x="620" y="{y0 + 30}" width="0.00000001" height="1" fill="none"/>',
        f'<rect id="{p}hint-right-inset" x="620" y="{y0 + 40}" width="0.00000001" height="1" fill="none"/>',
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
        stops = "".join(f'<stop offset="{max(0, (r - d) / r):.4f}" stop-color="{c}" stop-opacity="{o}"/>'
                        for d, c, o in reversed(profile(opacity)))
        defs.append(f'<radialGradient id="{gid}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r}">'
                    f'<stop offset="0" {base}/>{stops}</radialGradient>')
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
            stops = "".join(f'<stop offset="{min(1, d * px):.4f}" stop-color="{c}" stop-opacity="{o}"/>'
                            for d, c, o in profile(opacity))
            defs.append(f'<linearGradient id="{gid}" x1="{g[0]}" y1="{g[1]}" x2="{g[2]}" y2="{g[3]}">'
                        f'{stops}<stop offset="1" {base}/></linearGradient>')
            fill = f'fill="url(#{gid})"'
        out.append(f'<rect id="{p}{name}" x="{x}" y="{y0 + dy}" width="{w}" height="{hh}" {fill}/>')
        out.append(f'<rect id="{m}{name}" x="{x}" y="{y0 + 160 + dy}" width="{w}" height="{hh}" fill="#ffffff"/>')
    return ["<defs>"] + defs + ["</defs>"] + out


def svg(opacity):
    global SOFT
    lines = ['<?xml version="1.0" encoding="UTF-8"?>',
             '<svg xmlns="http://www.w3.org/2000/svg" width="700" height="400" viewBox="0 0 700 400">']
    SOFT = True
    try:
        lines += frame("", opacity, 20, (RADIUS, RADIUS, RADIUS, RADIUS))
    finally:
        SOFT = False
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


def card(opacity, radius, fill, margin, plain=False):
    """A popup/tooltip frame in the same glass: one frame, no prefixes, no thick hints.
    plain: no rim, just the fill (see the solid tooltip below)."""
    global RADIUS, FILL, PLAIN
    keep = RADIUS, FILL, PLAIN
    RADIUS, FILL, PLAIN = radius, fill, plain
    try:
        lines = ['<?xml version="1.0" encoding="UTF-8"?>',
                 '<svg xmlns="http://www.w3.org/2000/svg" width="700" height="400" viewBox="0 0 700 400">']
        m = margin if isinstance(margin, tuple) else (margin, margin, margin, margin)
        lines += frame("", opacity, 20, m)
        lines.append("</svg>")
        return "\n".join(lines) + "\n"
    finally:
        RADIUS, FILL, PLAIN = keep


# popups (calendar, tray, launcher...) and tooltips, in the dock's glass
# (left, right, top, bottom): notification popups put their close button in the top-right
# corner and its hover frame reaches ~10 px past it, so top and right get more room
DIALOG = dict(radius=7, fill=FILL, margin=(10, 12, 12, 10))      # like the dock's window-preview glass
TOOLTIP = dict(radius=8, fill=FILL, margin=6)      # like the dock's tooltips


def main():
    base = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else \
        pathlib.Path.home() / ".local/share/plasma/desktoptheme/mocha-surf"
    variants = {"": TRANSLUCENT_OPACITY, "translucent/": TRANSLUCENT_OPACITY,
                "solid/": OPAQUE_OPACITY, "opaque/": OPAQUE_OPACITY}
    for pre, opacity in variants.items():
        files = {
            "widgets/panel-background.svg": svg(opacity),
            "dialogs/background.svg": card(opacity, **DIALOG),
            # Tooltips of buttons inside popups (a notification's ×) draw "solid/widgets/tooltip"
            # twice, one copy inside the other: as an opaque rim-less fill the two merge into one card
            "widgets/tooltip.svg": card(1.0, plain=True, **TOOLTIP) if pre == "solid/" else card(opacity, **TOOLTIP),
        }
        for rel, text in files.items():
            t = base / (pre + rel)
            t.parent.mkdir(parents=True, exist_ok=True)
            t.write_text(text)
    (base / "metadata.json").write_text(json.dumps({
        "KPackageStructure": "Plasma/Theme",
        "KPlugin": {"Authors": [{"Name": "akanbaz"}], "Category": "Plasma Theme",
                    "Description": "Mocha liquid-glass panels matching the Surfboard dock, for the Mocha Surf panel theme",
                    "EnabledByDefault": True, "Id": "mocha-surf", "License": "GPL-2.0-or-later",
                    "Name": "Mocha Surf", "Version": "0.1.0", "Website": "https://github.com/akanbaz/mocha-plasma",
                    "BugReportUrl": "https://github.com/akanbaz/mocha-plasma/issues"},
        "X-Plasma-API": "5.0",
        "FallbackTheme": "default",
    }, indent=4) + "\n")
    print(f"wrote {base}")


if __name__ == "__main__":
    main()
