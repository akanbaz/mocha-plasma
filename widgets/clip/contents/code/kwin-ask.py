#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Run a KWin script and print the line it answers with.

    kwin-ask.py SCRIPT.js [TIMEOUT_SECONDS]

The script calls reply(text). This helper defines reply() so that KWin sends the text straight back
over D-Bus (callDBus to this process's own connection), which needs python-gobject. Without it,
reply() prints a tagged line and the answer is read back from the user journal, the old way.
Exits 1 when KWin doesn't answer in time.
"""
import os
import subprocess
import sys
import tempfile
import time
import uuid

IFACE = "io.github.akanbaz.mocha.Reply"


def runtime_dir():
    """Per-user, private: $XDG_RUNTIME_DIR, else a 0700 folder in the cache (never a shared /tmp)."""
    d = os.environ.get("XDG_RUNTIME_DIR")
    if d and os.path.isdir(d):
        return d
    cache = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    d = os.path.join(cache, "mocha-clip")
    os.makedirs(d, mode=0o700, exist_ok=True)
    os.chmod(d, 0o700)
    return d


def temp_script(prelude, body):
    fd, path = tempfile.mkstemp(prefix="mocha-kwin-", suffix=".js", dir=runtime_dir())
    with os.fdopen(fd, "w") as f:
        f.write(prelude + "\n" + body)
    return path


def ask_dbus(body, timeout):
    import gi
    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib

    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    answer, loop = [], GLib.MainLoop()
    node = Gio.DBusNodeInfo.new_for_xml(
        f'<node><interface name="{IFACE}"><method name="Answer"><arg type="s" direction="in"/></method></interface></node>')

    def on_call(_conn, _sender, _path, _iface, _method, params, invocation):
        answer.append(params.unpack()[0])
        invocation.return_value(None)
        loop.quit()

    reg = bus.register_object("/Reply", node.interfaces[0], on_call, None, None)
    prelude = f'function reply(t) {{ callDBus("{bus.get_unique_name()}", "/Reply", "{IFACE}", "Answer", String(t)); }}'
    path, name = temp_script(prelude, body), f"mochaask_{uuid.uuid4().hex[:12]}"

    def kwin(obj, iface, method, args):
        return bus.call_sync("org.kde.KWin", obj, iface, method, args, None, Gio.DBusCallFlags.NONE, 2000, None)

    try:
        sid = kwin("/Scripting", "org.kde.kwin.Scripting", "loadScript", GLib.Variant("(ss)", (path, name))).unpack()[0]
        kwin(f"/Scripting/Script{sid}", "org.kde.kwin.Script", "run", None)
        GLib.timeout_add(int(timeout * 1000), loop.quit)
        if not answer:
            loop.run()
        kwin("/Scripting", "org.kde.kwin.Scripting", "unloadScript", GLib.Variant("(s)", (name,)))
    finally:
        bus.unregister_object(reg)
        os.unlink(path)
    return answer[0] if answer else None


def ask_journal(body, timeout):
    tag = f"MOCHAREPLY{uuid.uuid4().hex[:12]}"
    path, name = temp_script(f'function reply(t) {{ print("{tag} " + t); }}', body), f"mochaask_{tag}"
    since = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(time.time() - 1))
    q = ["qdbus6", "org.kde.KWin"]
    try:
        sid = subprocess.run(q + ["/Scripting", "org.kde.kwin.Scripting.loadScript", path, name],
                             capture_output=True, text=True, check=True).stdout.strip()
        subprocess.run(q + [f"/Scripting/Script{sid}", "org.kde.kwin.Script.run"], capture_output=True)
        subprocess.run(q + ["/Scripting", "org.kde.kwin.Scripting.unloadScript", name], capture_output=True)
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            out = subprocess.run(["journalctl", "--user", "--since", since, "-o", "cat", "--no-pager"],
                                 capture_output=True, text=True).stdout
            for line in out.splitlines():
                if line.startswith(tag + " "):
                    return line[len(tag) + 1:]
            time.sleep(0.03)
    except (OSError, subprocess.CalledProcessError):
        return None
    finally:
        os.unlink(path)
    return None


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    body = open(sys.argv[1]).read()
    timeout = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
    dbus_err = None
    try:
        out = ask_dbus(body, timeout)
    except ImportError:
        out = ask_journal(body, timeout)
    except Exception as exc:
        # python-gobject is present but D-Bus registration/call failed: use the journal path
        dbus_err = exc
        out = ask_journal(body, timeout)
    if out is None:
        if dbus_err is not None:
            print(f"kwin-ask: D-Bus failed: {dbus_err}", file=sys.stderr)
        return 1
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
