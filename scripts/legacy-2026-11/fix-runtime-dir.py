#!/usr/bin/env python3
"""Move Lomiri's XDG_RUNTIME_DIR off /run/user/0.

logind restarts user@0.service on every SSH connect/disconnect, and each
restart wipes /run/user/0 -- unlinking the wayland-0 socket node.  That makes
new Wayland clients (keyboard, grim, Xwayland) fail to connect, and a stale
surface can even crash QtMir.  Use a dedicated /run/lomiri dir instead, which
logind never touches.  user@0 is still started (harmless) for dbus.
"""
import os
import shutil

FILES = [
    "/usr/local/bin/lomiri-native",
    "/usr/local/bin/lomiri-session",
    "/usr/local/bin/a23-keyboard.sh",
]

for p in FILES:
    if not os.path.exists(p):
        print("MISSING", p)
        continue
    with open(p) as f:
        s = f.read()
    orig = s
    # 1) native: create the new dir alongside the old ones
    s = s.replace(
        "mkdir -p /run/user/0 /run/dbus /run/udev /run/pulse",
        "mkdir -p /run/lomiri /run/user/0 /run/dbus /run/udev /run/pulse",
    )
    s = s.replace(
        "chmod 700 /run/user/0",
        "chmod 700 /run/user/0 /run/lomiri",
    )
    # 2) every XDG_RUNTIME_DIR assignment -> /run/lomiri
    s = s.replace("XDG_RUNTIME_DIR=/run/user/0", "XDG_RUNTIME_DIR=/run/lomiri")
    # 3) keyboard daemon socket wait path
    s = s.replace("/run/user/0/wayland-0", "/run/lomiri/wayland-0")
    if s != orig:
        shutil.copy2(p, p + ".bak-runtime")
        with open(p, "w") as f:
            f.write(s)
        print("PATCHED", p)
    else:
        print("NOCHANGE", p)
