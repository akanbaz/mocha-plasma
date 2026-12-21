"""Unit tests for prefer_external_display.plan (no screens touched)."""
import json
import os
import sys
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from prefer_external_display import main, plan  # noqa: E402


def out(name, x=0, priority=1, width=1920, height=1080, scale=1, rotation=1, connected=True, enabled=True):
    return {"name": name, "connected": connected, "enabled": enabled, "priority": priority,
            "pos": {"x": x, "y": 0}, "size": {"width": width, "height": height}, "scale": scale, "rotation": rotation}


class Plan(unittest.TestCase):
    def test_laptop_only_changes_nothing(self):
        self.assertEqual(plan({"outputs": [out("eDP-1")]}), [])

    def test_external_becomes_primary_left_of_laptop(self):
        args = plan({"outputs": [out("eDP-1", x=0, priority=1), out("HDMI-A-1", x=1920, priority=2, width=2560)]})
        self.assertIn("output.HDMI-A-1.priority.1", args)
        self.assertIn("output.HDMI-A-1.position.0,0", args)
        self.assertIn("output.eDP-1.priority.2", args)
        self.assertIn("output.eDP-1.position.2560,0", args)

    def test_already_right_changes_nothing(self):
        cfg = {"outputs": [out("DP-2", x=0, priority=1, width=2560, height=1440, scale=1.25),
                           out("eDP-1", x=2048, priority=2, scale=1.25)]}
        self.assertEqual(plan(cfg), [])

    def test_scale_and_rotation_set_the_offset(self):
        args = plan({"outputs": [out("DP-1", width=2560, height=1440, scale=2, rotation=8, priority=2),
                                 out("eDP-1", priority=1)]})
        self.assertIn("output.eDP-1.position.720,0", args)   # 1440 tall, turned, at 200 %

    def test_disconnected_outputs_ignored(self):
        self.assertEqual(plan({"outputs": [out("eDP-1"), out("HDMI-A-1", connected=False)]}), [])

    def test_switched_off_screens_stay_off(self):
        # lid closed: the laptop screen is off, so the monitor is primary at 0,0 and nothing else changes
        args = plan({"outputs": [out("eDP-1", enabled=False, priority=1), out("DP-1", x=1920, priority=2)]})
        self.assertNotIn("eDP-1", " ".join(args))
        self.assertIn("output.DP-1.position.0,0", args)
        self.assertEqual(plan({"outputs": [out("eDP-1"), out("DP-1", enabled=False, priority=2)]}), [])


class MainExit(unittest.TestCase):
    def test_kscreen_doctor_nonzero_exit_is_returned(self):
        cfg = {"outputs": [out("eDP-1", x=0, priority=1), out("HDMI-A-1", x=1920, priority=2, width=2560)]}
        with mock.patch("prefer_external_display.shutil.which", return_value="/usr/bin/kscreen-doctor"), \
             mock.patch("prefer_external_display.subprocess.check_output", return_value=json.dumps(cfg)), \
             mock.patch("prefer_external_display.subprocess.call", return_value=2) as call:
            self.assertEqual(main(), 2)
            call.assert_called_once()
            self.assertEqual(call.call_args[0][0][0], "kscreen-doctor")


if __name__ == "__main__":
    unittest.main()
