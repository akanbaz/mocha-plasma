#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generate the Plasma styles: glossy-glass, mocha-islands and mocha-surf.

One FrameSvg generator for all three. A style is a fill, a corner radius, two opacities
(translucent and opaque panels) and a rim profile: what the outer pixels of each piece look
like, as (pixels in from the outer edge, colour, opacity) from the outside in. Plasma's SVG
engine mis-measures <g> groups, so every piece is one plain shape and the rim is drawn as the
outer stops of that shape's gradient fill.

  tools/gen-style.py STYLE OUTDIR [--accent NAME|#rrggbb] [--radius PX] [--fill #rrggbb]
                                  [--opacity TRANSLUCENT[,OPAQUE]] [--border-alpha 0..1]
                                  [--card-radius PX] [--flavour mocha|macchiato|frappe]
  tools/gen-style.py --all        regenerate the styles kept in this repository
  tools/gen-style.py --check      exit 1 if any kept style differs from what --all would write

--accent tints the rim (and, in the colors file, selections and focus) with a Catppuccin
accent or any colour; without it each style keeps its own neutral rim. mocha-islands and
mocha-surf get a Catppuccin "colors" file, so text on their dark glass stays readable under any
colour scheme; glossy-glass keeps its Breeze Dark one.
"""
import argparse
import json
import pathlib
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent

CATPPUCCIN = {
    "mocha": dict(text="#cdd6f4", subtext1="#bac2de", subtext0="#a6adc8", overlay1="#7f849c",
                  overlay0="#6c7086", surface1="#45475a", surface0="#313244", base="#1e1e2e",
                  mantle="#181825", crust="#11111b"),
    "macchiato": dict(text="#cad3f5", subtext1="#b8c0e0", subtext0="#a5adcb", overlay1="#8087a2",
                      overlay0="#6e738d", surface1="#494d64", surface0="#363a4f", base="#24273a",
                      mantle="#1e2030", crust="#181926"),
    "frappe": dict(text="#c6d0f5", subtext1="#b5bfe2", subtext0="#a5adce", overlay1="#838ba7",
                   overlay0="#737994", surface1="#51576d", surface0="#414559", base="#303446",
                   mantle="#292c3c", crust="#232634"),
}
ACCENTS = {  # Catppuccin Mocha accents
    "rosewater": "#f5e0dc", "flamingo": "#f2cdcd", "pink": "#f5c2e7", "mauve": "#cba6f7",
    "red": "#f38ba8", "maroon": "#eba0ac", "peach": "#fab387", "yellow": "#f9e2af",
    "green": "#a6e3a1", "teal": "#94e2d5", "sky": "#89dceb", "sapphire": "#74c7ec",
    "blue": "#89b4fa", "lavender": "#b4befe",
}
SEMANTIC = {"red": "#f38ba8", "peach": "#fab387", "green": "#a6e3a1", "blue": "#89b4fa"}


def mix(a, b, t):
    a = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    b = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(a, b))


# ------------------------------------------------------------------ FrameSvg pieces

def hints(p, y0, margins, insets):
    left, right, top, bottom = margins
    out = [
        f'<rect id="{p}hint-top-margin" x="600" y="{y0}" width="1" height="{top}" fill="none"/>',
        f'<rect id="{p}hint-bottom-margin" x="610" y="{y0}" width="1" height="{bottom}" fill="none"/>',
        f'<rect id="{p}hint-left-margin" x="600" y="{y0 + 30}" width="{left}" height="1" fill="none"/>',
        f'<rect id="{p}hint-right-margin" x="600" y="{y0 + 40}" width="{right}" height="1" fill="none"/>',
        f'<rect id="{p}hint-stretch-borders" x="600" y="{y0 + 50}" width="1" height="1" fill="none"/>',
    ]
    if insets:
        # explicit zero insets, like Breeze: the visible card starts at the window edge, so
        # popups (notifications above all) lay their buttons out inside it
        out += [
            f'<rect id="{p}hint-top-inset" x="620" y="{y0}" width="1" height="0.00000001" fill="none"/>',
            f'<rect id="{p}hint-bottom-inset" x="630" y="{y0}" width="1" height="0.00000001" fill="none"/>',
            f'<rect id="{p}hint-left-inset" x="620" y="{y0 + 30}" width="0.00000001" height="1" fill="none"/>',
            f'<rect id="{p}hint-right-inset" x="620" y="{y0 + 40}" width="0.00000001" height="1" fill="none"/>',
        ]
    return out


def frame(prefix, y0, margins, radius, fill, opacity, profile, flat=False, insets=False):
    """One FrameSvg frame: corners, edges, centre, their masks and margin hints.
    flat: one solid fill, no gradients (the profile is ignored)."""
    p = prefix + "-" if prefix else ""
    m = "mask-" + p
    r = radius
    base = f'stop-color="{fill}" stop-opacity="{opacity}"'
    defs, out = [], hints(p, y0, margins, insets)
    corners = {
        # name: (x, dy, path, arc centre within the piece)
        "topleft": (20, 0, f"M{r},0 L{r},{r} L0,{r} A{r},{r} 0 0 1 {r},0 Z", (r, r)),
        "topright": (80, 0, f"M0,0 L0,{r} L{r},{r} A{r},{r} 0 0 0 0,0 Z", (0, r)),
        "bottomleft": (20, 60, f"M{r},{r} L{r},0 L0,0 A{r},{r} 0 0 0 {r},{r} Z", (r, 0)),
        "bottomright": (80, 60, f"M{r},0 L0,0 L0,{r} A{r},{r} 0 0 0 {r},0 Z", (0, 0)),
    }
    for name, (x, dy, d, (cx, cy)) in corners.items():
        if flat:
            out.append(f'<path id="{p}{name}" transform="translate({x},{y0 + dy})" d="{d}" '
                       f'fill="{fill}" fill-opacity="{opacity}"/>')
        else:
            gid = f"g-{p}{name}"
            # userSpaceOnUse coordinates are the piece's own (its transform applies), so the
            # arc centre is given within the piece
            stops = "".join(f'<stop offset="{max(0, (r - dd) / r):.4f}" stop-color="{c}" stop-opacity="{o}"/>'
                            for dd, c, o in reversed(profile))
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
    for name, (x, dy, w, h, g) in edges.items():
        if flat or g is None:
            paint = f'fill="{fill}" fill-opacity="{opacity}"'
        else:
            gid = f"g-{p}{name}"
            px = 1.0 / (h if name in ("top", "bottom") else w)
            stops = "".join(f'<stop offset="{min(1, dd * px):.4f}" stop-color="{c}" stop-opacity="{o}"/>'
                            for dd, c, o in profile)
            defs.append(f'<linearGradient id="{gid}" x1="{g[0]}" y1="{g[1]}" x2="{g[2]}" y2="{g[3]}">'
                        f'{stops}<stop offset="1" {base}/></linearGradient>')
            paint = f'fill="url(#{gid})"'
        out.append(f'<rect id="{p}{name}" x="{x}" y="{y0 + dy}" width="{w}" height="{h}" {paint}/>')
        out.append(f'<rect id="{m}{name}" x="{x}" y="{y0 + 160 + dy}" width="{w}" height="{h}" fill="#ffffff"/>')
    return (["<defs>"] + defs + ["</defs>"] if not flat else []) + out


THICK = [
    '<rect id="thick-hint-top-margin" x="640" y="10" width="1" height="2" fill="none"/>',
    '<rect id="thick-hint-bottom-margin" x="650" y="10" width="1" height="2" fill="none"/>',
    '<rect id="thick-hint-left-margin" x="640" y="20" width="2" height="1" fill="none"/>',
    '<rect id="thick-hint-right-margin" x="640" y="30" width="2" height="1" fill="none"/>',
    '<rect id="thick-center" x="660" y="10" width="2" height="2" fill="none"/>',
]


def document(height, body):
    return "\n".join(['<?xml version="1.0" encoding="UTF-8"?>',
                      f'<svg xmlns="http://www.w3.org/2000/svg" width="700" height="{height}" viewBox="0 0 700 {height}">']
                     + body + ["</svg>"]) + "\n"


def card(radius, fill, opacity, profile, margin):
    """A popup/tooltip frame: one frame, no prefixes, no thick hints."""
    m = margin if isinstance(margin, tuple) else (margin,) * 4
    return document(400, frame("", 20, m, radius, fill, opacity, profile, insets=True))


VARIANTS = ("", "translucent/", "solid/", "opaque/")


def opacity_for(variant, o):
    return o[0] if variant in ("", "translucent/") else o[1]


# ------------------------------------------------------------------ the three styles

def glossy_glass(o):
    """Breeze with dark frosted-glass panels, made for the Glossy Dock: 16 px corners, no rim.
    Panels on every edge get a small margin along their length, so a dock's glass hugs its
    icons at any panel height (6 px here plus the panel's own 4 px spacing = 10 px)."""
    fill, radius = o.fill or "#1c1c1e", o.radius or 16
    opac = (o.opacity or (0.48, 0.92))
    files = {}
    for v in VARIANTS:
        op = opacity_for(v, opac)
        body = frame("", 20, (16, 16, 16, 16), radius, fill, op, None, flat=True) + THICK
        # only the margin along the panel shrinks; across it stays at the default 16, so other
        # widgets on these panels keep their size (vertical panels run along the y axis)
        y = 400
        for prefix, margins in (("south", (6, 6, 16, 16)), ("north", (6, 6, 16, 16)),
                                ("west", (16, 16, 6, 6)), ("east", (16, 16, 6, 6))):
            body += frame(prefix, y, margins, radius, fill, op, None, flat=True)
            y += 380
        files[f"{v}widgets/panel-background.svg"] = document(1940, body)
    return files


def mocha_islands(o):
    """Graphite capsule panels with a fine rim."""
    pal = CATPPUCCIN[o.flavour]
    fill, radius = o.fill or pal["crust"], o.radius or 14
    if o.accent_hex:
        rim = mix(fill, o.accent_hex, o.border_alpha or 0.35)
    else:   # the crust lifted towards white; for another fill, lifted towards the text colour
        rim = "#2c2c3d" if fill == "#11111b" else mix(fill, pal["text"], 0.12)
    opac = o.opacity or (0.86, 0.95)
    files = {}
    for v in VARIANTS:
        op = opacity_for(v, opac)
        e = max(op, 0.9)
        profile = [(0.0, rim, e), (1.0, rim, e), (1.6, fill, op)]
        # no per-edge frames: their short end margins left the stretch between the round end
        # caps and the panel's content unpainted on full-width bars
        files[f"{v}widgets/panel-background.svg"] = document(400, frame("", 20, (radius,) * 4, radius, fill, op, profile) + THICK)
    return files


def mocha_surf(o):
    """Liquid-glass panels drawn like the Surfboard dock's Mocha plate, with popups and
    tooltips in the same glass."""
    fill = o.fill or "#232530"   # tuned so the bar measures the same as the dock plate
    radius = o.radius or 14      # a little under half the 36 px bar: nearly round ends
    card_radius = o.card_radius
    opac = o.opacity or (0.92, 0.97)
    if o.accent_hex:
        # one accent-tinted hairline pixel everywhere
        line = mix(fill, o.accent_hex, o.border_alpha or 0.12)
        bar_rim = card_rim = lambda op: [(0.0, line, op), (0.99, line, op), (1.0, fill, op)]
    else:
        # the bar sits against dark maximized windows: one pixel of the fill lifted slightly
        # toward the text colour; cards get the plate's measured rim, two slate pixels
        line = mix(fill, CATPPUCCIN[o.flavour]["text"], 0.12)
        bar_rim = lambda op: [(0.0, line, op), (0.99, line, op), (1.0, fill, op)]
        card_rim = lambda op: [(0.0, "#535462", 1.0), (1.0, "#535462", 1.0), (1.01, "#4c4d5b", 1.0),
                               (1.85, "#4c4d5b", 1.0), (1.9, fill, op)]
    files = {}
    for v in VARIANTS:
        op = opacity_for(v, opac)
        bar = frame("", 20, (radius,) * 4, radius, fill, op, bar_rim(op), insets=True) + THICK
        files[f"{v}widgets/panel-background.svg"] = document(400, bar)
        # popups: notification popups put their close button in the top-right corner and its
        # hover frame reaches ~10 px past it, so top and right get more room
        files[f"{v}dialogs/background.svg"] = card(card_radius or 7, fill, op, card_rim(op), (10, 12, 12, 10))
        # tooltips of buttons inside popups (a notification's x) draw "solid/widgets/tooltip"
        # twice, one inside the other: as an opaque rim-less fill the two merge into one card
        files[f"{v}widgets/tooltip.svg"] = (card(card_radius or 8, fill, 1.0, [(0.0, fill, 1.0)], 6) if v == "solid/"
                                            else card(card_radius or 8, fill, op, card_rim(op), 6))
    return files


STYLES = {
    "glossy-glass": (glossy_glass, "Glossy Glass",
                     "Breeze with dark frosted-glass panels; bottom panels hug their icons for use with Glossy Dock"),
    "mocha-islands": (mocha_islands, "Mocha Islands", "Graphite capsule panels with a fine rim"),
    "mocha-surf": (mocha_surf, "Mocha Surf", "Liquid-glass panels made to match the Surfboard dock"),
}
# where the repository keeps each generated style, and which files there are generated
KEPT = {"glossy-glass": ROOT / "dock/plasma-style/glossy-glass",
        "mocha-islands": ROOT / "styles/mocha-islands",
        "mocha-surf": ROOT / "styles/mocha-surf"}


def metadata(style, name, description):
    return json.dumps({
        "KPackageStructure": "Plasma/Theme",
        "KPlugin": {"Authors": [{"Name": "akanbaz"}], "Category": "Plasma Theme",
                    "Description": description, "EnabledByDefault": True, "Id": style,
                    "License": "GPL-2.0-or-later", "Name": name, "Version": "0.2.0",
                    "Website": "https://github.com/akanbaz/mocha-plasma",
                    "BugReportUrl": "https://github.com/akanbaz/mocha-plasma/issues"},
        "X-Plasma-API": "5.0",
        "FallbackTheme": "default",
    }, indent=4) + "\n"


def colors(flavour, accent):
    """A Plasma style colors file in Catppuccin: the glass is always dark, so its text and
    highlights shouldn't follow a light system colour scheme."""
    c = CATPPUCCIN[flavour]
    rgb = lambda h: ",".join(str(int(h[i:i + 2], 16)) for i in (1, 3, 5))
    common = dict(ForegroundNormal=c["text"], ForegroundInactive=c["subtext0"], ForegroundActive=accent,
                  ForegroundLink=SEMANTIC["blue"], ForegroundVisited=ACCENTS["mauve"],
                  ForegroundNegative=SEMANTIC["red"], ForegroundNeutral=SEMANTIC["peach"],
                  ForegroundPositive=SEMANTIC["green"], DecorationFocus=accent, DecorationHover=accent)
    groups = {
        "Window": dict(BackgroundNormal=c["base"], BackgroundAlternate=c["mantle"]),
        "View": dict(BackgroundNormal=c["base"], BackgroundAlternate=c["mantle"]),
        "Button": dict(BackgroundNormal=c["surface0"], BackgroundAlternate=c["surface1"]),
        "Tooltip": dict(BackgroundNormal=c["crust"], BackgroundAlternate=c["mantle"]),
        "Complementary": dict(BackgroundNormal=c["crust"], BackgroundAlternate=c["mantle"]),
        "Header": dict(BackgroundNormal=c["mantle"], BackgroundAlternate=c["crust"]),
        "Selection": dict(BackgroundNormal=accent, BackgroundAlternate=mix(accent, c["base"], 0.3),
                          ForegroundNormal=c["crust"], ForegroundInactive=c["mantle"], ForegroundActive=c["crust"]),
    }
    out = ["# Colours for everything Plasma draws on these panels (text, indicators, menus).",
           f"# Catppuccin {flavour.capitalize()} (https://catppuccin.com, MIT licence); generated by tools/gen-style.py.", ""]
    for g, vals in groups.items():
        out.append(f"[Colors:{g}]")
        for k, v in {**common, **vals}.items():
            out.append(f"{k}={rgb(v)}")
        out.append("")
    out += ["[General]", f"ColorScheme=Catppuccin{flavour.capitalize()}", ""]
    return "\n".join(out)


def generate(style, o):
    fn, name, description = STYLES[style]
    files = fn(o)
    if style != "glossy-glass":   # glossy-glass keeps its committed Breeze Dark colors and metadata
        files["metadata.json"] = metadata(style, name, description)
        files["colors"] = colors(o.flavour, o.accent_hex or ACCENTS["lavender" if style == "mocha-surf" else "mauve"])
    return files


def write(files, outdir):
    for rel, text in files.items():
        t = outdir / rel
        t.parent.mkdir(parents=True, exist_ok=True)
        t.write_text(text)


def options(argv):
    ap = argparse.ArgumentParser(description="Generate a Plasma style.", epilog=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("style", nargs="?", choices=sorted(STYLES))
    ap.add_argument("outdir", nargs="?", type=pathlib.Path)
    ap.add_argument("--all", action="store_true", help="regenerate the styles kept in this repository")
    ap.add_argument("--check", action="store_true", help="check the kept styles are up to date")
    ap.add_argument("--accent", help="Catppuccin accent name or #rrggbb for the rim and highlights")
    ap.add_argument("--radius", type=float, help="panel corner radius in px")
    ap.add_argument("--card-radius", type=float, help="popup and tooltip corner radius in px (mocha-surf)")
    ap.add_argument("--fill", help="glass colour, #rrggbb")
    ap.add_argument("--opacity", help="translucent[,opaque] panel opacity, 0..1")
    ap.add_argument("--border-alpha", type=float, help="how strongly the accent tints the rim, 0..1")
    ap.add_argument("--flavour", default="mocha", choices=sorted(CATPPUCCIN))
    o = ap.parse_args(argv)
    hexok = lambda s: isinstance(s, str) and len(s) == 7 and s[0] == "#" and all(ch in "0123456789abcdefABCDEF" for ch in s[1:])
    if o.accent:
        o.accent_hex = ACCENTS.get(o.accent.lower(), o.accent.lower())
        if not hexok(o.accent_hex):
            ap.error("--accent: a Catppuccin accent name or #rrggbb")
    else:
        o.accent_hex = None
    if o.fill and not hexok(o.fill):
        ap.error("--fill: #rrggbb")
    if o.opacity:
        try:
            parts = [float(x) for x in o.opacity.split(",")]
            o.opacity = (parts[0], parts[-1])
            assert all(0 <= x <= 1 for x in o.opacity)
        except (ValueError, AssertionError):
            ap.error("--opacity: one or two numbers between 0 and 1, comma-separated")
    for name in ("radius", "card_radius"):
        v = getattr(o, name)
        if v is not None:
            if not 1 <= v <= 64:
                ap.error(f"--{name.replace('_', '-')}: between 1 and 64")
            setattr(o, name, int(v) if v == int(v) else v)
    if o.border_alpha is not None and not 0 <= o.border_alpha <= 1:
        ap.error("--border-alpha: between 0 and 1")
    if not (o.all or o.check) and (not o.style or not o.outdir):
        ap.error("give a style and an output folder (or --all / --check)")
    return o


def main(argv):
    o = options(argv)
    if o.all or o.check:
        defaults = argparse.Namespace(accent_hex=None, radius=None, card_radius=None, fill=None,
                                      opacity=None, border_alpha=None, flavour="mocha")
        stale = []
        for style, where in KEPT.items():
            files = generate(style, defaults)
            if o.all:
                write(files, where)
                print(f"wrote {where.relative_to(ROOT)}")
            else:
                stale += [str((where / rel).relative_to(ROOT)) for rel, text in files.items()
                          if not (where / rel).is_file() or (where / rel).read_text() != text]
        for f in stale:
            print(f"out of date: {f} (run tools/gen-style.py --all)")
        return 1 if stale else 0
    write(generate(o.style, o), o.outdir)
    print(f"wrote {o.outdir}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
