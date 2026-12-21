#!/usr/bin/env python3
"""Keep the same wallpaper on every Plasma monitor and the lock screen."""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from urllib.parse import unquote, urlparse

# Picture wallpaper plugins this script may manage. "Variety Image" is Plasma's
# Image wallpaper plus a "Next Wallpaper" desktop menu entry; prefer it when it
# is installed so syncing never removes that entry.
VARIETY_PLUGIN = "org.variety.image"
IMAGE_PLUGINS = frozenset({"org.kde.image", VARIETY_PLUGIN})
LOCK_WALLPAPER_SECTION = "[Greeter][Wallpaper][org.kde.image][General]"
MAX_SCREENS = 8


def home_dir() -> Path:
    return Path.home()


def config_dir() -> Path:
    value = os.environ.get("XDG_CONFIG_HOME", "").strip()
    return Path(value) if value else home_dir() / ".config"


def data_dir() -> Path:
    value = os.environ.get("XDG_DATA_HOME", "").strip()
    return Path(value) if value else home_dir() / ".local" / "share"


def state_dir() -> Path:
    value = os.environ.get("XDG_STATE_HOME", "").strip()
    return Path(value) if value else home_dir() / ".local" / "state"


def lockrc_path() -> Path:
    return config_dir() / "kscreenlockerrc"


def state_file_path() -> Path:
    return state_dir() / "mocha-plasma" / "wallpaper-sync" / "last-wallpaper"


def desktop_plugin() -> str:
    metadata = data_dir() / "plasma" / "wallpapers" / VARIETY_PLUGIN / "metadata.json"
    if metadata.is_file():
        return VARIETY_PLUGIN
    return "org.kde.image"


def log(msg: str) -> None:
    print(msg, flush=True)


def run(cmd: list[str], check: bool = False) -> subprocess.CompletedProcess[str]:
    try:
        return subprocess.run(cmd, check=check, text=True, capture_output=True)
    except FileNotFoundError:
        return subprocess.CompletedProcess(
            args=cmd,
            returncode=127,
            stdout="",
            stderr=f"{cmd[0]}: command not found",
        )


def to_path(value: str) -> Path | None:
    value = value.strip().strip('"').strip("'")
    if not value or value in {"null", "None"}:
        return None
    if value.startswith("file:"):
        parsed = urlparse(value)
        path = unquote(parsed.path)
        return Path(path) if path else None
    path = Path(value).expanduser()
    return path if path.is_absolute() else None


def to_uri(path: Path) -> str:
    return path.resolve().as_uri()


def _query_screen_wallpaper(screen: int) -> str | None:
    proc = run(
        [
            "qdbus6",
            "org.kde.plasmashell",
            "/PlasmaShell",
            "org.kde.PlasmaShell.wallpaper",
            str(screen),
        ]
    )
    if proc.returncode != 0:
        return None
    return proc.stdout


def dbus_wallpaper(screen: int) -> Path | None:
    stdout = _query_screen_wallpaper(screen)
    if stdout is None:
        return None
    for line in stdout.splitlines():
        if line.startswith("Image:"):
            return to_path(line.split(":", 1)[1])
    return None


def dbus_wallpaper_plugin(screen: int = 0) -> str | None:
    stdout = _query_screen_wallpaper(screen)
    if stdout is None:
        return None
    for line in stdout.splitlines():
        if line.startswith("wallpaperPlugin:"):
            return line.split(":", 1)[1].strip() or None
    return None


def screen_count() -> int:
    for n in range(MAX_SCREENS, 0, -1):
        if dbus_wallpaper(n - 1) is not None:
            return n
    return 1


def build_desktop_script(path: Path, plugin: str | None = None) -> str:
    uri = to_uri(path).replace("\\", "\\\\").replace("'", "\\'")
    chosen_plugin = plugin if plugin is not None else desktop_plugin()
    return f"""
var image = '{uri}';
var plugin = '{chosen_plugin}';
var ds = desktops();
for (var i = 0; i < ds.length; i++) {{
    var d = ds[i];
    d.wallpaperPlugin = plugin;
    d.currentConfigGroup = Array('Wallpaper', plugin, 'General');
    d.writeConfig('Image', image);
    d.writeConfig('PreviewImage', image);
    d.writeConfig('FillMode', '2');
}}
"""


def apply_desktops(path: Path) -> None:
    script = build_desktop_script(path)
    proc = run(
        [
            "qdbus6",
            "org.kde.plasmashell",
            "/PlasmaShell",
            "org.kde.PlasmaShell.evaluateScript",
            script,
        ]
    )
    if proc.returncode != 0:
        log(f"desktop wallpaper apply failed: {proc.stderr.strip() or proc.stdout.strip()}")


def _write_text_atomic(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
        os.replace(tmp_path, path)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise


def rewrite_lock_ini(text: str, uri: str) -> str:
    """Update only [Greeter][Wallpaper][org.kde.image][General] in kscreenlockerrc text."""
    lines = text.splitlines(keepends=True)
    out: list[str] = []
    in_wp = False
    saw_section = False
    saw_greeter = False
    saw_image = False
    saw_preview = False
    saw_fill = False

    def flush_missing() -> None:
        if not in_wp:
            return
        missing: list[str] = []
        if not saw_image:
            missing.append(f"Image={uri}\n")
        if not saw_preview:
            missing.append(f"PreviewImage={uri}\n")
        if not saw_fill:
            missing.append("FillMode=2\n")
        if not missing:
            return
        trailing: list[str] = []
        while out and out[-1].strip() == "":
            trailing.append(out.pop())
        if out and not out[-1].endswith("\n"):
            out[-1] = out[-1] + "\n"
        out.extend(missing)
        out.extend(reversed(trailing))

    for line in lines:
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            flush_missing()
            if stripped == "[Greeter]":
                saw_greeter = True
            in_wp = stripped == LOCK_WALLPAPER_SECTION
            if in_wp:
                saw_section = True
            saw_image = saw_preview = saw_fill = False
            out.append(line)
            continue
        if in_wp and stripped.startswith("Image="):
            out.append(f"Image={uri}\n")
            saw_image = True
            continue
        if in_wp and stripped.startswith("PreviewImage="):
            out.append(f"PreviewImage={uri}\n")
            saw_preview = True
            continue
        if in_wp and stripped.startswith("FillMode="):
            out.append("FillMode=2\n")
            saw_fill = True
            continue
        out.append(line)

    flush_missing()

    if not saw_section:
        if out:
            if not out[-1].endswith("\n"):
                out[-1] = out[-1] + "\n"
            if out[-1].strip() != "":
                out.append("\n")
        if not saw_greeter and not out:
            out.append("[Greeter]\nWallpaperPluginId=org.kde.image\n\n")
        out.append(
            f"{LOCK_WALLPAPER_SECTION}\n"
            f"Image={uri}\n"
            f"PreviewImage={uri}\n"
            f"FillMode=2\n"
        )

    return "".join(out)


def set_ini_image(path: Path, uri: str) -> None:
    existing = path.read_text(encoding="utf-8") if path.exists() else ""
    updated = rewrite_lock_ini(existing, uri)
    if not path.exists() or updated != existing:
        _write_text_atomic(path, updated)


def read_lock_image(path: Path) -> Path | None:
    if not path.is_file():
        return None
    in_wp = False
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            in_wp = stripped == LOCK_WALLPAPER_SECTION
            continue
        if in_wp and stripped.startswith("Image="):
            return to_path(stripped.split("=", 1)[1])
    return None


def apply_lock(path: Path) -> None:
    uri = to_uri(path)
    set_ini_image(lockrc_path(), uri)
    run(
        [
            "qdbus6",
            "org.freedesktop.ScreenSaver",
            "/ScreenSaver",
            "org.kde.screensaver.configure",
        ]
    )


def read_state() -> Path | None:
    sf = state_file_path()
    if not sf.is_file():
        return None
    return to_path(sf.read_text(encoding="utf-8"))


def write_state(path: Path) -> None:
    _write_text_atomic(state_file_path(), f"{path.resolve()}\n")


def already_synced(path: Path) -> bool:
    target = path.resolve()
    last = read_state()
    if last is None or last.resolve() != target:
        return False
    for screen in range(screen_count()):
        current = dbus_wallpaper(screen)
        if current is None or current.resolve() != target:
            return False
    lock_image = read_lock_image(lockrc_path())
    if lock_image is None or lock_image.resolve() != target:
        return False
    return True


def sync(path: Path) -> bool:
    plugin = dbus_wallpaper_plugin()
    if plugin and plugin not in IMAGE_PLUGINS:
        log(f"skipping image sync; desktop uses {plugin}")
        return False
    if not path.is_file():
        log(f"wallpaper missing: {path}")
        return False
    resolved = path.resolve()
    if already_synced(resolved):
        return False
    apply_desktops(resolved)
    apply_lock(resolved)
    write_state(resolved)
    log(f"wallpaper synced: {resolved}")
    return True


def current_wallpaper(from_screen: int | None = None) -> Path | None:
    if from_screen is not None:
        return dbus_wallpaper(from_screen)
    images: list[Path] = []
    for screen in range(screen_count()):
        image = dbus_wallpaper(screen)
        if image is not None:
            images.append(image)
    if not images:
        return None
    last = read_state()
    last_resolved = last.resolve() if last is not None else None
    changed = [p for p in images if p.resolve() != last_resolved]
    return changed[0] if changed else images[0]


def watch() -> int:
    try:
        from gi.repository import Gio, GLib
    except ImportError:
        log("error: --watch requires python-gobject (PyGObject)")
        return 1

    applying_until = 0.0
    debounce_id: int | None = None
    loop = GLib.MainLoop()

    def do_sync(screen: int | None) -> bool:
        nonlocal applying_until, debounce_id
        debounce_id = None
        path = current_wallpaper(screen)
        if path is None:
            return False
        applying_until = time.monotonic() + 1.5
        sync(path)
        return False

    def schedule(screen: int) -> None:
        nonlocal debounce_id
        if time.monotonic() < applying_until:
            return
        if debounce_id is not None:
            GLib.source_remove(debounce_id)
        debounce_id = GLib.timeout_add(350, do_sync, screen)

    def on_signal(_conn, _sender, _path, _iface, _signal, params) -> None:
        screen = int(params.unpack()[0])
        schedule(screen)

    path = current_wallpaper()
    if path is not None:
        sync(path)

    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    bus.signal_subscribe(
        "org.kde.plasmashell",
        "org.kde.PlasmaShell",
        "wallpaperChanged",
        "/PlasmaShell",
        None,
        Gio.DBusSignalFlags.NONE,
        on_signal,
    )
    log("watching for wallpaper changes")
    loop.run()
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="mocha-wallpaper-sync",
        description=__doc__,
    )
    parser.add_argument(
        "--watch",
        action="store_true",
        help="watch Plasma wallpaper changes and keep all monitors and the lock screen in sync",
    )
    parser.add_argument(
        "--once",
        action="store_true",
        help="sync the current desktop wallpaper once and exit (default)",
    )
    parser.add_argument(
        "--from",
        dest="source",
        metavar="IMAGE",
        help="apply IMAGE to all desktop monitors and the lock screen",
    )
    args = parser.parse_args(argv)

    if shutil.which("qdbus6") is None:
        log("error: qdbus6 not found on PATH")
        return 1

    if args.source:
        source = Path(args.source).expanduser()
        if not source.is_file():
            log(f"wallpaper missing: {source}")
            return 1
        sync(source)
        return 0
    if args.watch:
        return watch()
    path = current_wallpaper()
    if path is None:
        log("no desktop wallpaper found")
        return 1
    sync(path)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(0)
