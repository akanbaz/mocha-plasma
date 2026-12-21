#!/usr/bin/env python3
"""Make a connected external monitor the primary display, at login.

Laptop screens (eDP, LVDS, DSI) go to the right of the external ones; nothing changes when no
external monitor is connected, or when the layout is already that way. Screens that are switched off
(a closed lid, or turned off in Display Configuration) are left off. Needs kscreen-doctor
(part of Plasma); exits quietly without it.
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys

INTERNAL = ("eDP", "LVDS", "DSI")


def is_internal(name: str) -> bool:
    return name.startswith(INTERNAL)


def plan(cfg: dict) -> list[str]:
    """kscreen-doctor arguments for the wanted layout, or [] when nothing needs to change."""
    outputs = [o for o in cfg.get("outputs", []) if o.get("connected") and o.get("enabled", True)]
    externals = [o for o in outputs if not is_internal(o.get("name", ""))]
    internals = [o for o in outputs if is_internal(o.get("name", ""))]
    if not externals:
        return []
    # keep the external screens in the order the system lists them; the first is the primary
    ordered = externals + internals
    args: list[str] = []
    x = 0
    already = True
    for i, o in enumerate(ordered):
        name = o["name"]
        pos = o.get("pos") or {}
        if pos.get("x") != x or pos.get("y", 0) != 0 or o.get("priority") != i + 1:
            already = False
        args += [f"output.{name}.position.{x},0", f"output.{name}.priority.{i + 1}"]
        size = o.get("size") or {}
        scale = o.get("scale") or 1
        # rotated a quarter turn (kscreen: 2 left, 8 right), the screen is as wide as it is tall
        width = size.get("height") if o.get("rotation") in (2, 8) else size.get("width")
        x += round(int(width or 1920) / scale)
    return [] if already else args


def main() -> int:
    if not shutil.which("kscreen-doctor"):
        return 0
    try:
        cfg = json.loads(subprocess.check_output(["kscreen-doctor", "-j"], text=True))
    except (subprocess.CalledProcessError, ValueError) as exc:
        print(f"prefer-external-display: could not read the screen layout: {exc}", file=sys.stderr)
        return 1
    args = plan(cfg)
    if args:
        return subprocess.call(["kscreen-doctor", *args])
    return 0


if __name__ == "__main__":
    sys.exit(main())
