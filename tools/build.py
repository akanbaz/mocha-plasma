#!/usr/bin/env python3
"""Build the Mocha widgets: copy each widget into build/, add the shared files from
common/ (palette, glass card + Appearance page), and pack dist/<id>.plasmoid for the KDE Store.

    python3 tools/build.py            # all widgets
    python3 tools/build.py clock vpn  # just these
"""
import json
import shutil
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COMMON = ["MochaPalette.qml", "ConfigAppearance.qml", "GlassCard.qml"]
# helper scripts shared by several widgets: one copy in common/code, copied in at build time
SHARED_CODE = {
    "media": ["mocha-raise", "mocha-continue-here"],
    "nowplaying": ["mocha-raise", "mocha-continue-here"],
}


def build(name):
    src = ROOT / "widgets" / name
    meta = json.loads((src / "metadata.json").read_text())
    wid = meta["KPlugin"]["Id"]
    out = ROOT / "build" / wid
    shutil.rmtree(out, ignore_errors=True)
    shutil.copytree(src, out)
    for f in COMMON:
        shutil.copy2(ROOT / "common" / f, out / "contents/ui" / f)
    for f in SHARED_CODE.get(name, []):
        (out / "contents/code").mkdir(exist_ok=True)
        shutil.copy2(ROOT / "common/code" / f, out / "contents/code" / f)
    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    for old in dist.glob(f"{wid}-*.plasmoid"):  # one version per widget, so the CLI never picks a stale one
        old.unlink()
    pkg = dist / f"{wid}-{meta['KPlugin']['Version']}.plasmoid"
    with zipfile.ZipFile(pkg, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(out.rglob("*")):
            if f.is_file():
                z.write(f, f.relative_to(out))
    return wid, pkg


if __name__ == "__main__":
    names = sys.argv[1:] or sorted(p.name for p in (ROOT / "widgets").iterdir() if p.is_dir())
    for n in names:
        wid, pkg = build(n)
        print(f"{wid:40} {pkg.relative_to(ROOT)}  ({pkg.stat().st_size // 1024} KB)")
