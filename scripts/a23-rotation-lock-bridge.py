#!/usr/bin/python3
"""Bridge the panel rotation-lock switch to the key Lomiri actually reads.

The switch in the pull-down panel belongs to ayatana-indicator-display, which
stores its state in org.ayatana.indicator.display:rotation-lock.  The shell,
however, binds OrientationLock.enabled to com.lomiri.touch.system:rotation-lock,
so flipping the panel switch used to do nothing at all.

The two keys are polled instead of connected to "changed" signals: this box has
had more than one dconf service alive at a time, and change notifications then
never arrive even though the stored values are correct.
"""

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

KEY = "rotation-lock"
PANEL = "org.ayatana.indicator.display"
SHELL = "com.lomiri.touch.system"
PERIOD = 400  # ms


class Bridge:
    def __init__(self):
        self.panel = Gio.Settings.new(PANEL)
        self.shell = Gio.Settings.new(SHELL)
        self.shell.set_boolean(KEY, self.panel.get_boolean(KEY))
        self.last = (self.panel.get_boolean(KEY), self.shell.get_boolean(KEY))
        print("rotation-lock bridge up (panel=%s shell=%s)"
              % self.last, flush=True)

    def tick(self):
        p = self.panel.get_boolean(KEY)
        s = self.shell.get_boolean(KEY)
        lp, ls = self.last
        if p != s:
            if p != lp and s == ls:
                self.shell.set_boolean(KEY, p)      # panel switch moved
                s = p
            elif s != ls and p == lp:
                self.panel.set_boolean(KEY, s)      # shell/gsettings moved
                p = s
            else:
                self.shell.set_boolean(KEY, p)      # out of sync, panel wins
                s = p
            print("rotation-lock -> %s" % p, flush=True)
        self.last = (p, s)
        return True


def main():
    bridge = Bridge()
    GLib.timeout_add(PERIOD, bridge.tick)
    GLib.MainLoop().run()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
