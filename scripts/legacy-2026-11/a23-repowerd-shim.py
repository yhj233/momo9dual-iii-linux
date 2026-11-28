#!/usr/bin/python3
"""Minimal com.lomiri.Repowerd stand-in for ayatana-indicator-power.

The real repowerd SEGVs on this kernel (sun8i/A23).  Without it,
ayatana-indicator-power logs "com.lomiri.Repowerd DBus interface not available",
its slider value range collapses, and every drag produces
setUserBrightness(0) -> the screen stays at the minimum.  This shim supplies
the brightness-related surface the indicator needs on the SYSTEM bus so the
slider gets a sane 10..100 range.

Actual backlight writes stay in a23-unity-screen.py via
com.canonical.Unity.Screen; this shim only provides value-domain metadata and
forwards setUserBrightness to that bridge.
"""
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

BL = "/sys/class/backlight/backlight/brightness"
LOG = "/tmp/a23-repowerd-shim.log"

try:
    with open("/sys/class/backlight/backlight/max_brightness") as f:
        HWMAX = int(f.read().strip())
except Exception:
    HWMAX = 10

# Slider domain in percent (matches a23-unity-screen.to_sysfs: 0..100 -> 0..10).
DIM, MIN, MAX, DEFAULT, AB = 10, 10, 100, 100, False


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write("%s %s\n" % (time.strftime("%F %T"), msg))
    except Exception:
        pass


def level_percent():
    try:
        with open(BL) as f:
            raw = int(f.read().strip())
        return max(MIN, min(MAX, int(round(float(raw) / HWMAX * 100))))
    except Exception:
        return DEFAULT


IFACE = "com.lomiri.Repowerd"


class Repowerd(dbus.service.Object):
    def __init__(self, bus):
        dbus.service.Object.__init__(self, bus, "/com/lomiri/Repowerd")

    @dbus.service.method(IFACE, out_signature="(iiiib)")
    def getBrightnessParams(self):
        v = (DIM, MIN, MAX, DEFAULT, AB)
        log("getBrightnessParams -> %r" % (v,))
        return v

    @dbus.service.method(IFACE, in_signature="i")
    def setUserBrightness(self, value):
        try:
            bus = dbus.SystemBus()
            proxy = bus.get_object("com.canonical.Unity.Screen",
                                   "/com/canonical/Unity/Screen")
            iface = dbus.Interface(proxy, "com.canonical.Unity.Screen")
            iface.setUserBrightness(int(value))
            log("setUserBrightness(%s) forwarded" % value)
        except Exception as exc:
            log("setUserBrightness(%s) forward failed: %s" % (value, exc))

    @dbus.service.method(IFACE, in_signature="b")
    def userAutobrightnessEnable(self, enable):
        log("userAutobrightnessEnable(%s) ignored" % enable)

    @dbus.service.method(IFACE, out_signature="a(ssi)")
    def listSysRequests(self):
        return dbus.Array([], signature="(ssi)")

    @dbus.service.method(IFACE, out_signature="a(st)")
    def getSysRequestStats(self):
        return dbus.Array([], signature="(st)")

    # The indicator reads the 'Brightness' property (0.0..1.0) for the slider
    # position.  This dbus-python build lacks dbus.service.property, so expose
    # org.freedesktop.DBus.Properties manually.
    @dbus.service.method("org.freedesktop.DBus.Properties",
                         in_signature="ss", out_signature="v")
    def Get(self, interface_name, property_name):
        if property_name == "Brightness":
            v = level_percent() / 100.0
            log("Get(Brightness) -> %.3f" % v)
            return dbus.Variant(dbus.Double(v))
        if property_name in ("AutoBrightnessEnabled", "autobrightness"):
            return dbus.Variant(dbus.Boolean(AB))
        return dbus.Variant(dbus.String(""))

    @dbus.service.method("org.freedesktop.DBus.Properties",
                         in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface_name):
        return {
            "Brightness": dbus.Variant(dbus.Double(level_percent() / 100.0)),
            "AutoBrightnessEnabled": dbus.Variant(dbus.Boolean(AB)),
        }

    @dbus.service.signal("org.freedesktop.DBus.Properties",
                         signature="sa{sv}as")
    def PropertiesChanged(self, interface_name, changed, invalidated):
        pass


_REFS = []


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    name = dbus.service.BusName("com.lomiri.Repowerd", bus)
    obj = Repowerd(bus)
    _REFS.extend([bus, name, obj])
    log("started (domain %d..%d, current %d%%)" % (MIN, MAX, level_percent()))
    GLib.MainLoop().run()


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        log("fatal: %s" % exc)
        raise
