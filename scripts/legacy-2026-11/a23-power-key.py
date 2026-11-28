#!/usr/bin/python3
"""A23 power key handler.

Short press  -> toggle Lomiri screen lock (via org.gnome.ScreenSaver)
Long  press  -> Lomiri power menu (RequestShutdown = power off / restart dialog)
logind is set to HandlePowerKey=ignore so it will not power off the machine.
Reads KEY_POWER directly from the AXP20x PMIC input device.
"""
import os
import select
import struct
import subprocess
import sys
import time

DEV = "/dev/input/event1"
LONG_SEC = 0.9
LOG = "/tmp/a23-power-key.log"
BL = "/sys/class/backlight/backlight/brightness"
BL_SAVED = "/tmp/a23-power-brightness"
SCREEN_OFF = "/tmp/a23-power-screenoff"


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write("%s %s\n" % (time.strftime("%F %T"), msg))
    except Exception:
        pass


def lomiri_bus_address():
    """Find the dbus-run-session address used by the running Lomiri shell."""
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        try:
            with open("/proc/%s/cmdline" % entry, "rb") as f:
                cmd = f.read().replace(b"\0", b" ").decode("utf-8", "replace")
            if "lomiri --mode=full-shell" not in cmd:
                continue
            with open("/proc/%s/environ" % entry, "rb") as f:
                env = f.read().split(b"\0")
            for item in env:
                if item.startswith(b"DBUS_SESSION_BUS_ADDRESS="):
                    return item.split(b"=", 1)[1].decode("ascii", "replace")
        except (OSError, IOError):
            continue
    return None


def busctl(*args):
    addr = lomiri_bus_address()
    if not addr:
        log("no Lomiri session bus found; ignoring key")
        return None
    env = os.environ.copy()
    env["DBUS_SESSION_BUS_ADDRESS"] = addr
    try:
        out = subprocess.run(
            ["busctl", "--user"] + list(args),
            env=env, capture_output=True, text=True, timeout=5
        )
        log("busctl %s -> rc=%d out=%s err=%s" %
            (" ".join(args), out.returncode, out.stdout.strip(), out.stderr.strip()))
        return out.stdout.strip()
    except Exception as exc:
        log("busctl failed: %s" % exc)
        return None


def screen_sleep():
    """Blank the backlight only - do not raise Lomiri's greeter.

    Mir 2.12 has no input-method-unstable-v1 support and Lomiri's
    QtMir InputMethodManager cannot host Debian's Wayland-only Maliit
    keyboard, so the greeter password field cannot be typed into on this
    touch-only device.  Blank + wake keeps the panel usable without trapping
    the user behind a dead password prompt.
    """
    try:
        with open(BL) as f:
            cur = f.read().strip()
        if cur and cur != "0":
            with open(BL_SAVED, "w") as f:
                f.write(cur)
        with open(BL, "w") as f:
            f.write("0")
        with open(SCREEN_OFF, "w") as f:
            f.write("1")
        log("screen_sleep: backlight %s -> 0" % cur)
    except Exception as exc:
        log("screen_sleep failed: %s" % exc)


def screen_wake():
    """Restore the saved backlight level; no greeter is left up."""
    try:
        level = "10"
        if os.path.exists(BL_SAVED):
            with open(BL_SAVED) as f:
                level = f.read().strip() or "10"
        with open(BL, "w") as f:
            f.write(level)
        if os.path.exists(SCREEN_OFF):
            os.remove(SCREEN_OFF)
        log("screen_wake: backlight -> %s" % level)
    except Exception as exc:
        log("screen_wake failed: %s" % exc)


def toggle_lock():
    # Real power-button behaviour: screen off locks+blanks, screen on wakes.
    if os.path.exists(SCREEN_OFF):
        screen_wake()
    else:
        screen_sleep()


def power_menu():
    # Open Lomiri's own power dialog (Power off / Restart / Screenshot / Cancel).
    # EndSessionDialog.Open only SHOWS the dialog, it never powers off by itself.
    # type 1 = shutdown dialog, which on Lomiri shows both Power off and Restart.
    # NEVER use org.gnome.SessionManager.RequestShutdown() - that powers off
    # immediately on this build.
    busctl("call", "org.gnome.SessionManager",
           "/org/gnome/SessionManager/EndSessionDialog",
           "org.gnome.SessionManager.EndSessionDialog", "Open",
           "uuuao", "1", "0", "0", "0")


def main():
    try:
        fd = os.open(DEV, os.O_RDONLY | os.O_NONBLOCK)
    except OSError as exc:
        log("cannot open %s: %s" % (DEV, exc))
        return 1
    log("watching %s (short<%.1fs=lock, long>=%.1fs=menu)" % (DEV, LONG_SEC, LONG_SEC))
    pressed_at = None
    menu_done = False
    while True:
        if pressed_at is not None and not menu_done and time.monotonic() - pressed_at >= LONG_SEC:
            menu_done = True
            log("long press -> power menu")
            power_menu()
        try:
            ready, _, _ = select.select([fd], [], [], 0.2)
        except (OSError, ValueError):
            return 1
        if not ready:
            continue
        try:
            data = os.read(fd, 24 * 16)
        except OSError:
            continue
        for off in range(0, len(data) - 23, 24):
            _sec, _usec, etype, code, value = struct.unpack_from("llHHI", data, off)
            if etype != 1 or code != 116:  # EV_KEY / KEY_POWER
                continue
            if value == 1:  # key down
                if pressed_at is None:
                    pressed_at = time.monotonic()
                    menu_done = False
                    log("power down")
            elif value == 0 and pressed_at is not None:  # key up
                held = time.monotonic() - pressed_at
                if not menu_done:
                    log("short press %.2fs -> toggle lock" % held)
                    toggle_lock()
                pressed_at = None
                menu_done = False


if __name__ == "__main__":
    sys.exit(main())
