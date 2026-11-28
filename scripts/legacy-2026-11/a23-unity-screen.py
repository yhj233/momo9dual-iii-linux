#!/usr/bin/python3
"""Bridge Lomiri's brightness slider to the A23 backlight sysfs.

ayatana-indicator-power queries com.canonical.Unity.Screen on the SYSTEM bus
(Ubuntu Touch convention: repowerd owns it there).  Lomiri's other clients
live on the private session bus.  Register the same name on BOTH buses so the
slider works regardless of which bus a client uses.  repowerd SEGVs on this
kernel, so this shim maps the calls directly onto the A23 backlight sysfs
(0..10).
"""
import os
import sys
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

BL = "/sys/class/backlight/backlight/brightness"
LOG = "/tmp/a23-unity-screen.log"

try:
    with open("/sys/class/backlight/backlight/max_brightness") as f:
        MAX = int(f.read().strip())
except Exception:
    MAX = 10


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write("%s %s\n" % (time.strftime("%F %T"), msg))
    except Exception:
        pass


def read_bl():
    try:
        with open(BL) as f:
            return int(f.read().strip())
    except Exception:
        return MAX


def write_bl(n):
    n = max(0, min(MAX, int(n)))
    with open(BL, "w") as f:
        f.write(str(n))
    return n


# Slider bottom must NOT blank the panel: writing 0 kills the backlight and
# the user can't see Lomiri to slide it back up.  Screen-off is the power
# button's job (a23-power-key.py writes 0 directly).  Keep one minimum step.
MIN_LEVEL = 1


def to_sysfs(value):
    """Map the indicator's 0..100 percentage onto MIN_LEVEL..MAX.

    ayatana-indicator-power passes a 0..100 integer here.  Do NOT guess the
    range: treating 10 as a 0..10 raw level used to jump straight to full
    brightness.  Percentages are unambiguous.
    """
    v = float(value)
    n = v / 100.0 * MAX
    return max(MIN_LEVEL, min(MAX, int(round(n))))


# The indicator's slider state comes from GSettings com.lomiri.touch.system
# 'brightness' (0..100), NOT from getBrightness().  If we only write sysfs the
# slider stays wherever it was and every drag starts from 0 -> sends 0.  Keep
# that key in sync so the slider reflects and tracks the real backlight.
#
# This systemd unit has no D-Bus session bus in its environment, so Gio.Settings
# can read dconf but cannot WRITE it ("Cannot autolaunch D-Bus").  Lift the
# bus address from the running Lomiri process (dbus-run-session) and pass it to
# a `gsettings set` subprocess - the same trick a23-power-key.py uses.
import subprocess


def _session_bus():
    try:
        for pid in os.listdir("/proc"):
            if not pid.isdigit():
                continue
            try:
                with open("/proc/%s/cmdline" % pid, "rb") as f:
                    cmd = f.read().replace(b"\0", b" ").decode("utf-8", "ignore")
                if "lomiri" not in cmd or "--mode" not in cmd:
                    continue
                with open("/proc/%s/environ" % pid, "rb") as f:
                    env = f.read().split(b"\0")
                for item in env:
                    if item.startswith(b"DBUS_SESSION_BUS_ADDRESS="):
                        return item.split(b"=", 1)[1].decode()
            except (IOError, OSError):
                continue
    except Exception:
        pass
    return None


def sync_gsettings(percent):
    percent = int(percent)
    bus = _session_bus()
    if not bus:
        log("warning: no session bus, cannot sync gsettings")
        return
    env = dict(os.environ)
    env["DBUS_SESSION_BUS_ADDRESS"] = bus
    env.setdefault("HOME", "/root")
    try:
        subprocess.run(
            ["gsettings", "set", "com.lomiri.touch.system", "brightness", str(percent)],
            env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
    except Exception as exc:
        log("warning: gsettings sync failed: %s" % exc)


def to_api(level):
    """Report brightness as a 0..100 percentage (what Unity Screen expects)."""
    return int(round(float(level) / MAX * 100))


class UnityScreen(dbus.service.Object):
    def __init__(self, bus):
        dbus.service.Object.__init__(self, bus, "/com/canonical/Unity/Screen")

    @dbus.service.method("com.canonical.Unity.Screen", in_signature="i")
    def setBrightness(self, value):
        n = write_bl(to_sysfs(value))
        log("setBrightness(%s) -> sysfs %d" % (value, n))
        self.brightnessChanged(to_api(n))

    @dbus.service.method("com.canonical.Unity.Screen", in_signature="i")
    def setUserBrightness(self, value):
        # ayatana-indicator-power's slider calls setBrightness; other UT
        # clients call setUserBrightness - implement both for compatibility.
        # Do NOT write GSettings here: the slider emits this on every mouse/touch
        # move (dozens per drag) and a `gsettings set` subprocess each time made
        # dragging visibly lag.  repowerd-shim already gives the indicator a
        # correct value range, so GSettings sync is unnecessary on this path.
        n = write_bl(to_sysfs(value))
        log("setUserBrightness(%s) -> sysfs %d" % (value, n))
        self.brightnessChanged(to_api(n))

    @dbus.service.method("com.canonical.Unity.Screen", out_signature="i")
    def getBrightness(self):
        return to_api(read_bl())

    @dbus.service.method("com.canonical.Unity.Screen", out_signature="(iiiib)")
    def getBrightnessParams(self):
        # dim, min, max, default, autobrightness_supported (all in percent)
        return (20, 10, 100, 100, False)

    @dbus.service.method("com.canonical.Unity.Screen", in_signature="b")
    def setUserAutobrightnessEnable(self, enable):
        log("setUserAutobrightnessEnable(%s) ignored" % enable)

    @dbus.service.signal("com.canonical.Unity.Screen", signature="i")
    def brightnessChanged(self, value):
        pass


# Keep bus/name/object references: dbus-python releases names on GC.
_REFS = []


def register(bus_factory, label):
    try:
        bus = bus_factory()
        name = dbus.service.BusName("com.canonical.Unity.Screen", bus)
        obj = UnityScreen(bus)
        _REFS.extend([bus, name, obj])
        log("registered on %s" % label)
        return True
    except Exception as exc:
        log("failed to register on %s: %s" % (label, exc))
        return False


def main():
    DBusGMainLoop(set_as_default=True)
    # Defaults to both buses.  --system-only is used by the systemd unit,
    # --session-only by lomiri-session, so the two never fight over a name.
    mode = sys.argv[1] if len(sys.argv) > 1 else "--both"
    want_sys = mode in ("--both", "--system-only")
    want_sess = mode in ("--both", "--session-only")
    ok_sys = register(dbus.SystemBus, "system bus") if want_sys else False
    ok_sess = register(dbus.SessionBus, "session bus") if want_sess else False
    if (want_sys or want_sess) and not (ok_sys or ok_sess):
        raise RuntimeError("could not register on any bus")
    # Seed the slider with the real backlight on startup; otherwise a stale
    # GSettings value (e.g. 0) makes every drag start from the bottom.
    sync_gsettings(to_api(read_bl()))
    log("started (max=%d, current=%d, system=%s, session=%s, mode=%s)" %
        (MAX, read_bl(), ok_sys, ok_sess, mode))
    GLib.MainLoop().run()


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        log("fatal: %s" % exc)
        sys.exit(1)
