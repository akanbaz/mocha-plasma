#!/usr/bin/env python3
"""Print the evdev keycode that types "v" in the active keyboard layout.

ydotool sends physical keys, so Ctrl+<keycode 47> is Ctrl+V on QWERTY/AZERTY but Ctrl+K on
Dvorak. This asks libxkbcommon (part of every Plasma install) which key gives "v" in the
layout Plasma is using right now. Prints 47 (the QWERTY position) if anything is unknown.
"""
import ctypes
import ctypes.util
import configparser
import os
import subprocess
import sys

QWERTY_V = 47
XKB_KEY_v = 0x76
EVDEV_OFFSET = 8   # xkb keycodes are evdev codes + 8


class RuleNames(ctypes.Structure):
    _fields_ = [(n, ctypes.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]


def active_layout():
    """(layout, variant) Plasma is using now, from kxkbrc and the keyboard D-Bus service."""
    rc = configparser.ConfigParser(interpolation=None, strict=False)
    config_home = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    rc.read(os.path.join(config_home, "kxkbrc"))
    if not rc.getboolean("Layout", "Use", fallback=False):
        return None, None   # Plasma isn't managing layouts: let xkbcommon use the system default
    layouts = rc.get("Layout", "LayoutList", fallback="").split(",")
    variants = rc.get("Layout", "VariantList", fallback="").split(",")
    try:
        out = subprocess.run(["qdbus6", "org.kde.keyboard", "/Layouts", "org.kde.KeyboardLayouts.getLayout"],
                             capture_output=True, text=True, timeout=1).stdout.strip()
        i = int(out)
    except (OSError, ValueError, subprocess.SubprocessError):
        i = 0
    i = i if 0 <= i < len(layouts) else 0
    return layouts[i] or None, (variants[i] if i < len(variants) else "") or None


def v_keycode():
    lib = ctypes.util.find_library("xkbcommon")
    if not lib:
        return QWERTY_V
    xkb = ctypes.CDLL(lib)
    xkb.xkb_context_new.restype = ctypes.c_void_p
    xkb.xkb_keymap_new_from_names.restype = ctypes.c_void_p
    xkb.xkb_keymap_new_from_names.argtypes = [ctypes.c_void_p, ctypes.POINTER(RuleNames), ctypes.c_int]
    xkb.xkb_keymap_min_keycode.argtypes = xkb.xkb_keymap_max_keycode.argtypes = [ctypes.c_void_p]
    xkb.xkb_keymap_key_get_syms_by_level.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32,
                                                     ctypes.c_uint32, ctypes.POINTER(ctypes.POINTER(ctypes.c_uint32))]
    xkb.xkb_keymap_unref.argtypes = xkb.xkb_context_unref.argtypes = [ctypes.c_void_p]

    layout, variant = active_layout()
    ctx = xkb.xkb_context_new(0)
    if not ctx:
        return QWERTY_V
    names = RuleNames(None, None, layout and layout.encode(), variant and variant.encode(), None)
    keymap = xkb.xkb_keymap_new_from_names(ctx, ctypes.byref(names), 0)
    found = QWERTY_V
    if keymap:
        syms = ctypes.POINTER(ctypes.c_uint32)()
        for code in range(xkb.xkb_keymap_min_keycode(keymap), xkb.xkb_keymap_max_keycode(keymap) + 1):
            n = xkb.xkb_keymap_key_get_syms_by_level(keymap, code, 0, 0, ctypes.byref(syms))
            if n > 0 and syms[0] == XKB_KEY_v:
                found = code - EVDEV_OFFSET
                break
        xkb.xkb_keymap_unref(keymap)
    xkb.xkb_context_unref(ctx)
    return found


if __name__ == "__main__":
    try:
        print(v_keycode())
    except Exception:
        print(QWERTY_V)
    sys.exit(0)
