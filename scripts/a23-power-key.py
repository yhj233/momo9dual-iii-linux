#!/usr/bin/python3
"""A23 power / volume key handler  (restored behaviour).

Short press  -> screen off / on (backlight only)
Long  press  -> Lomiri power menu (EndSessionDialog: power off / restart)
Volume up/dn -> PipeWire default sink volume in 5 % steps

Backlight note (measured, do not "fix" the polarity again):
a23-unity-screen.py maps the Lomiri slider 0..100 % onto sysfs 1..10 and
documents that writing 0 kills the backlight outright; 10 is the brightest
step.  So:

    0  -> backlight OFF
    1  -> dimmest visible
    10 -> maximum

Screen-off must write 0.
"""
import os
import select
import struct
import subprocess
import sys
import time

DEV_POWER = "/dev/input/event1"   # axp20x-pek
DEV_VOLUME = "/dev/input/event0"  # 1c22800.lradc
KEY_POWER = 116
KEY_VOLUME_DOWN = 114
KEY_VOLUME_UP = 115

LONG_SEC = 0.9
LOG = "/tmp/a23-power-key.log"
BL = "/sys/class/backlight/backlight/brightness"
BL_SAVED = "/tmp/a23-power-brightness"
SCREEN_OFF = "/tmp/a23-power-screenoff"

BL_OFF = 0          # 0 == backlight fully off on this panel
BL_ON_DEFAULT = 5   # 1 == dimmest visible, 10 == maximum
BL_ON_MIN = 1
BL_ON_MAX = 9


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write("%s %s\n" % (time.strftime("%F %T"), msg))
    except Exception:
        pass


def read_brightness():
    try:
        with open(BL) as f:
            return int(f.read().strip())
    except Exception:
        return BL_ON_DEFAULT


def write_brightness(value):
    try:
        with open(BL, "w") as f:
            f.write(str(value))
        return True
    except Exception as exc:
        log("brightness %s failed: %s" % (value, exc))
        return False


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
    """Blank the backlight only - do not raise Lomiri's greeter."""
    cur = read_brightness()
    if cur != BL_OFF:
        try:
            with open(BL_SAVED, "w") as f:
                f.write(str(cur))
        except Exception:
            pass
    write_brightness(BL_OFF)
    try:
        with open(SCREEN_OFF, "w") as f:
            f.write("1")
    except Exception:
        pass
    log("screen_sleep: backlight %s -> %d" % (cur, BL_OFF))


def screen_wake():
    """Restore a comfortable backlight level."""
    level = BL_ON_DEFAULT
    try:
        if os.path.exists(BL_SAVED):
            with open(BL_SAVED) as f:
                level = int(f.read().strip() or BL_ON_DEFAULT)
    except Exception:
        level = BL_ON_DEFAULT
    if level < BL_ON_MIN or level > BL_ON_MAX or level == BL_OFF:
        level = BL_ON_DEFAULT
    write_brightness(level)
    try:
        if os.path.exists(SCREEN_OFF):
            os.remove(SCREEN_OFF)
    except Exception:
        pass
    log("screen_wake: backlight -> %d" % level)


def toggle_lock():
    if os.path.exists(SCREEN_OFF):
        screen_wake()
    else:
        screen_sleep()


def power_menu():
    # Lomiri's own EndSessionDialog: Power off / Restart / Cancel.
    # Never use org.gnome.SessionManager.RequestShutdown() - it powers off
    # immediately on this build.
    busctl("call", "org.gnome.SessionManager",
           "/org/gnome/SessionManager/EndSessionDialog",
           "org.gnome.SessionManager.EndSessionDialog", "Open",
           "uuuao", "1", "0", "0", "0")


def volume_step(delta):
    arg = "%d%%%s" % (5, "+" if delta > 0 else "-")
    env = os.environ.copy()
    env["XDG_RUNTIME_DIR"] = "/run/lomiri"
    try:
        # Keep the return code: wpctl "succeeds silently" when there is no
        # default sink at all, and that was exactly the failure mode while
        # WirePlumber was not running.
        res = subprocess.run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", arg],
                             env=env, timeout=4, capture_output=True, text=True)
        if res.returncode != 0:
            log("volume %s failed rc=%d %s"
                % (arg, res.returncode, (res.stderr or "").strip()))
        else:
            log("volume %s" % arg)
    except Exception as exc:
        log("volume failed: %s" % exc)


def main():
    fds = {}
    try:
        fds[os.open(DEV_POWER, os.O_RDONLY | os.O_NONBLOCK)] = "power"
    except OSError as exc:
        log("cannot open %s: %s" % (DEV_POWER, exc))
    try:
        fds[os.open(DEV_VOLUME, os.O_RDONLY | os.O_NONBLOCK)] = "volume"
    except OSError as exc:
        log("cannot open %s: %s" % (DEV_VOLUME, exc))
    if not fds:
        return 1

    # Do not boot into a blinding panel when the hardware default is 1.
    cur = read_brightness()
    if cur == BL_OFF:
        write_brightness(BL_ON_DEFAULT)

    log("watching power=%s volume=%s (short<%.1fs=screen, long>=%.1fs=menu)"
        % ("power" in fds.values(), "volume" in fds.values(), LONG_SEC, LONG_SEC))

    pressed_at = None
    menu_done = False

    while True:
        if pressed_at is not None and not menu_done and time.monotonic() - pressed_at >= LONG_SEC:
            menu_done = True
            log("long press -> power menu")
            power_menu()
        try:
            ready, _, _ = select.select(list(fds), [], [], 0.2)
        except (OSError, ValueError):
            return 1
        if not ready:
            continue
        for fd in ready:
            try:
                data = os.read(fd, 24 * 32)
            except OSError:
                continue
            kind = fds[fd]
            for off in range(0, len(data) - 23, 24):
                _sec, _usec, etype, code, value = struct.unpack_from("llHHI", data, off)
                if etype != 1:
                    continue
                if kind == "power" and code == KEY_POWER:
                    if value == 1:
                        if pressed_at is None:
                            pressed_at = time.monotonic()
                            menu_done = False
                            log("power down")
                    elif value == 0 and pressed_at is not None:
                        held = time.monotonic() - pressed_at
                        if not menu_done:
                            log("short press %.2fs -> toggle screen" % held)
                            toggle_lock()
                        pressed_at = None
                        menu_done = False
                elif kind == "volume":
                    if code == KEY_VOLUME_UP and value == 1:
                        volume_step(+1)
                    elif code == KEY_VOLUME_DOWN and value == 1:
                        volume_step(-1)


if __name__ == "__main__":
    sys.exit(main())
