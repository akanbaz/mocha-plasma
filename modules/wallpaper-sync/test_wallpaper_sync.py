#!/usr/bin/env python3
"""Unit and stubbed-qdbus6 tests for mocha_wallpaper_sync (no Plasma required)."""
from __future__ import annotations

import json
import os
import stat
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

MODULE_DIR = Path(__file__).resolve().parent
SCRIPT_PATH = MODULE_DIR / "mocha_wallpaper_sync.py"
sys.path.insert(0, str(MODULE_DIR))

import mocha_wallpaper_sync as mws  # noqa: E402


QDBUS_STUB = textwrap.dedent(
    """\
    #!/usr/bin/env python3
    import json
    import os
    import sys
    from pathlib import Path

    state_file = Path(os.environ["STUB_QDBUS_STATE"])
    log_file = Path(os.environ["STUB_QDBUS_LOG"])
    args = sys.argv[1:]

    with log_file.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(args) + "\\n")

    state = json.loads(state_file.read_text(encoding="utf-8"))

    if len(args) >= 4 and args[2] == "org.kde.PlasmaShell.wallpaper":
        screen = args[3]
        screens = state.get("screens", {})
        if screen not in screens:
            sys.exit(1)
        info = screens[screen]
        if "plugin" in info:
            print(f"wallpaperPlugin: {info['plugin']}")
        if "image" in info and info["image"] is not None:
            print(f"Image: {info['image']}")
        sys.exit(0)

    if len(args) >= 4 and args[2] == "org.kde.PlasmaShell.evaluateScript":
        script = args[3]
        image = None
        plugin = None
        for line in script.splitlines():
            s = line.strip()
            if s.startswith("var image = '") and s.endswith("';"):
                image = s[len("var image = '"):-2]
            elif s.startswith("var plugin = '") and s.endswith("';"):
                plugin = s[len("var plugin = '"):-2]
        if image is not None:
            for info in state.get("screens", {}).values():
                info["image"] = image
                if plugin is not None:
                    info["plugin"] = plugin
            state_file.write_text(json.dumps(state), encoding="utf-8")
        sys.exit(0)

    if len(args) >= 3 and args[2] == "org.kde.screensaver.configure":
        sys.exit(0)

    sys.exit(1)
    """
)


class StubEnv:
    """Isolated temp HOME, XDG dirs, and stubbed qdbus6 on PATH."""

    def __init__(self, screens: dict[str, dict[str, str]]) -> None:
        self._tmp = tempfile.TemporaryDirectory(prefix="mocha-wp-test-")
        self.root = Path(self._tmp.name)
        self.home = self.root / "home"
        self.config = self.home / ".config"
        self.data = self.home / ".local" / "share"
        self.state = self.home / ".local" / "state"
        self.stub_bin = self.root / "stub-bin"
        for d in (self.home, self.config, self.data, self.state, self.stub_bin):
            d.mkdir(parents=True, exist_ok=True)

        self.qdbus_state = self.root / "qdbus-state.json"
        self.qdbus_log = self.root / "qdbus-log.jsonl"
        self.qdbus_state.write_text(json.dumps({"screens": screens}), encoding="utf-8")
        self.qdbus_log.write_text("", encoding="utf-8")

        qdbus_path = self.stub_bin / "qdbus6"
        qdbus_path.write_text(QDBUS_STUB, encoding="utf-8")
        qdbus_path.chmod(qdbus_path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)

    def env(self) -> dict[str, str]:
        env = os.environ.copy()
        env["HOME"] = str(self.home)
        env["XDG_CONFIG_HOME"] = str(self.config)
        env["XDG_DATA_HOME"] = str(self.data)
        env["XDG_STATE_HOME"] = str(self.state)
        env["PATH"] = f"{self.stub_bin}:{env.get('PATH', '')}"
        env["STUB_QDBUS_STATE"] = str(self.qdbus_state)
        env["STUB_QDBUS_LOG"] = str(self.qdbus_log)
        env["PYTHONDONTWRITEBYTECODE"] = "1"
        return env

    def run_cli(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(SCRIPT_PATH), *args],
            env=self.env(),
            text=True,
            capture_output=True,
            check=False,
        )

    def calls(self) -> list[list[str]]:
        lines = [
            line
            for line in self.qdbus_log.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        return [json.loads(line) for line in lines]

    def clear_calls(self) -> None:
        self.qdbus_log.write_text("", encoding="utf-8")

    def make_image(self, name: str) -> Path:
        img = self.root / name
        img.parent.mkdir(parents=True, exist_ok=True)
        img.write_bytes(b"\xff\xd8\xff\xe0fake-jpeg-bytes")
        return img

    def cleanup(self) -> None:
        self._tmp.cleanup()


class TestLockIniRewrite(unittest.TestCase):
    def test_updates_only_target_section_and_is_idempotent(self) -> None:
        original = textwrap.dedent(
            """\
            [Daemon]
            Autolock=true
            Timeout=10

            [Greeter]
            Theme=org.kde.breeze.desktop
            WallpaperPluginId=org.kde.image

            [Greeter][Wallpaper][org.kde.image][General]
            Image=file:///old/wallpaper.jpg
            SlideInterval=300

            [OtherSection]
            Image=file:///must/stay/untouched.png
            KeepMe=yes
            """
        )
        uri = "file:///wallpapers/mocha%20night.jpg"
        first = mws.rewrite_lock_ini(original, uri)

        self.assertIn("[Daemon]\nAutolock=true\nTimeout=10\n", first)
        self.assertIn(
            "[Greeter]\nTheme=org.kde.breeze.desktop\nWallpaperPluginId=org.kde.image\n",
            first,
        )
        self.assertEqual(first.count("[Greeter]\n"), 1)
        self.assertIn(
            "[OtherSection]\nImage=file:///must/stay/untouched.png\nKeepMe=yes\n",
            first,
        )
        self.assertIn(
            "[Greeter][Wallpaper][org.kde.image][General]\n"
            f"Image={uri}\n"
            "SlideInterval=300\n"
            f"PreviewImage={uri}\n"
            "FillMode=2\n",
            first,
        )

        # Idempotent on repeated application.
        second = mws.rewrite_lock_ini(first, uri)
        self.assertEqual(first, second)

    def test_appends_section_without_duplicating_greeter(self) -> None:
        original = textwrap.dedent(
            """\
            [Daemon]
            Autolock=false

            [Greeter]
            WallpaperPluginId=org.kde.image
            """
        )
        uri = "file:///wallpapers/new.png"
        first = mws.rewrite_lock_ini(original, uri)

        self.assertEqual(first.count("[Greeter]\n"), 1)
        self.assertIn("[Daemon]\nAutolock=false\n", first)
        self.assertIn(
            "[Greeter][Wallpaper][org.kde.image][General]\n"
            f"Image={uri}\n"
            f"PreviewImage={uri}\n"
            "FillMode=2\n",
            first,
        )
        self.assertEqual(first, mws.rewrite_lock_ini(first, uri))

    def test_creates_from_empty_file_and_is_idempotent(self) -> None:
        with tempfile.TemporaryDirectory(prefix="mocha-lock-test-") as td:
            lockrc = Path(td) / "kscreenlockerrc"
            uri = "file:///wallpapers/fresh.jpg"
            mws.set_ini_image(lockrc, uri)
            first = lockrc.read_text(encoding="utf-8")

            self.assertEqual(first.count("[Greeter]\n"), 1)
            self.assertIn("WallpaperPluginId=org.kde.image\n", first)
            self.assertIn(
                "[Greeter][Wallpaper][org.kde.image][General]\n"
                f"Image={uri}\n"
                f"PreviewImage={uri}\n"
                "FillMode=2\n",
                first,
            )

            mws.set_ini_image(lockrc, uri)
            self.assertEqual(first, lockrc.read_text(encoding="utf-8"))


class TestWallpaperSyncLogic(unittest.TestCase):
    def test_help_exits_zero(self) -> None:
        env = StubEnv(screens={})
        try:
            proc = env.run_cli("--help")
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("--watch", proc.stdout)
            self.assertIn("--once", proc.stdout)
            self.assertIn("--from", proc.stdout)
        finally:
            env.cleanup()

    def test_plugin_guard_skips_non_image_plugin(self) -> None:
        env = StubEnv(
            screens={
                "0": {"plugin": "org.kde.slideshow", "image": "file:///unused.jpg"},
            }
        )
        try:
            img = env.make_image("wall.jpg")
            lockrc = env.config / "kscreenlockerrc"
            lockrc.write_text("[Daemon]\nTimeout=5\n", encoding="utf-8")

            proc = env.run_cli("--from", str(img))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("skipping image sync; desktop uses org.kde.slideshow", proc.stdout)

            eval_calls = [
                c for c in env.calls() if len(c) >= 3 and c[2] == "org.kde.PlasmaShell.evaluateScript"
            ]
            self.assertEqual(eval_calls, [])
            self.assertEqual(lockrc.read_text(encoding="utf-8"), "[Daemon]\nTimeout=5\n")
            state_file = env.state / "mocha-plasma" / "wallpaper-sync" / "last-wallpaper"
            self.assertFalse(state_file.exists())
        finally:
            env.cleanup()

    def test_variety_selected_only_when_metadata_exists(self) -> None:
        env = StubEnv(
            screens={
                "0": {"plugin": "org.kde.image", "image": "file:///old.jpg"},
            }
        )
        try:
            img1 = env.make_image("one.jpg")
            proc1 = env.run_cli("--from", str(img1))
            self.assertEqual(proc1.returncode, 0, proc1.stderr)

            eval_calls_1 = [
                c for c in env.calls() if len(c) >= 4 and c[2] == "org.kde.PlasmaShell.evaluateScript"
            ]
            self.assertEqual(len(eval_calls_1), 1)
            self.assertIn("var plugin = 'org.kde.image';", eval_calls_1[0][3])

            # Install Variety wallpaper plugin metadata in temp HOME.
            variety_meta = (
                env.home / ".local" / "share" / "plasma" / "wallpapers"
                / "org.variety.image" / "metadata.json"
            )
            variety_meta.parent.mkdir(parents=True, exist_ok=True)
            variety_meta.write_text('{"KPlugin":{"Id":"org.variety.image"}}\n', encoding="utf-8")

            env.clear_calls()
            img2 = env.make_image("two.jpg")
            proc2 = env.run_cli("--from", str(img2))
            self.assertEqual(proc2.returncode, 0, proc2.stderr)

            eval_calls_2 = [
                c for c in env.calls() if len(c) >= 4 and c[2] == "org.kde.PlasmaShell.evaluateScript"
            ]
            self.assertEqual(len(eval_calls_2), 1)
            self.assertIn("var plugin = 'org.variety.image';", eval_calls_2[0][3])
        finally:
            env.cleanup()

    def test_already_synced_skips_redundant_writes_and_handles_drift(self) -> None:
        env = StubEnv(
            screens={
                "0": {"plugin": "org.kde.image", "image": "file:///old.jpg"},
                "1": {"plugin": "org.kde.image", "image": "file:///old.jpg"},
            }
        )
        try:
            img = env.make_image("dir with space/mocha wall.jpg")
            lockrc = env.config / "kscreenlockerrc"
            lockrc.write_text("[Daemon]\nTimeout=7\n", encoding="utf-8")

            # First sync applies desktops, lock screen, and writes state file.
            proc1 = env.run_cli("--from", str(img))
            self.assertEqual(proc1.returncode, 0, proc1.stderr)
            self.assertIn("wallpaper synced:", proc1.stdout)

            state_file = env.state / "mocha-plasma" / "wallpaper-sync" / "last-wallpaper"
            self.assertTrue(state_file.is_file())
            self.assertEqual(state_file.read_text(encoding="utf-8").strip(), str(img.resolve()))

            lock_text = lockrc.read_text(encoding="utf-8")
            expected_uri = img.resolve().as_uri()
            self.assertIn("[Daemon]\nTimeout=7\n", lock_text)
            self.assertIn(f"Image={expected_uri}\n", lock_text)
            self.assertIn(f"PreviewImage={expected_uri}\n", lock_text)
            self.assertIn("FillMode=2\n", lock_text)

            # Second sync with identical desktop + lock + state should be a no-op.
            env.clear_calls()
            proc2 = env.run_cli("--once")
            self.assertEqual(proc2.returncode, 0, proc2.stderr)
            self.assertEqual(proc2.stdout.strip(), "")
            eval_calls = [
                c for c in env.calls() if len(c) >= 3 and c[2] == "org.kde.PlasmaShell.evaluateScript"
            ]
            lock_calls = [
                c for c in env.calls() if len(c) >= 3 and c[2] == "org.kde.screensaver.configure"
            ]
            self.assertEqual(eval_calls, [])
            self.assertEqual(lock_calls, [])

            # Simulate screen 1 changing to a new wallpaper; --once should detect and sync it.
            img2 = env.make_image("next.jpg")
            state_data = json.loads(env.qdbus_state.read_text(encoding="utf-8"))
            state_data["screens"]["1"]["image"] = img2.resolve().as_uri()
            env.qdbus_state.write_text(json.dumps(state_data), encoding="utf-8")

            env.clear_calls()
            proc3 = env.run_cli("--once")
            self.assertEqual(proc3.returncode, 0, proc3.stderr)
            self.assertIn(f"wallpaper synced: {img2.resolve()}", proc3.stdout)
            updated_state = json.loads(env.qdbus_state.read_text(encoding="utf-8"))
            self.assertEqual(updated_state["screens"]["0"]["image"], img2.resolve().as_uri())
            self.assertEqual(updated_state["screens"]["1"]["image"], img2.resolve().as_uri())
            self.assertEqual(
                state_file.read_text(encoding="utf-8").strip(),
                str(img2.resolve()),
            )
        finally:
            env.cleanup()


if __name__ == "__main__":
    unittest.main()
