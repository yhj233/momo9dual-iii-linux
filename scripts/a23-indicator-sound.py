#!/usr/bin/python3
"""Volume indicator for the A23 tablet.

Why this exists: Debian's ayatana-indicator-sound writes the mixer through
libpulse with the wrong unit on this box.  Reading is fine (its volume state
tracks `wpctl` exactly), but every write -- Activate(volume, n) for any n, or a
slider drag from Lomiri's panel -- ends up pinning the sink at 100%.  There is
no way to fix that from outside the binary.

So this service owns org.ayatana.indicator.sound instead and implements the
same two DBus protocols Lomiri talks to:

  * org.gtk.Actions on /org/ayatana/indicator/sound
  * org.gtk.Menus   on /org/ayatana/indicator/sound/phone   (the [phone]
    ObjectPath from /usr/share/ayatana/indicators/org.ayatana.indicator.sound)

Lomiri's slider calls SetState("volume", <double 0..1>) and reads its value
back from the state of the "volume-sync" action, so both are implemented with
a real double signature and drive `wpctl` directly.
"""

import os
import subprocess
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

BUS_NAME = "org.ayatana.indicator.sound"
ACTIONS_PATH = "/org/ayatana/indicator/sound"
MENU_PATH = "/org/ayatana/indicator/sound/phone"
RUNTIME_DIR = os.environ.get("XDG_RUNTIME_DIR", "/run/lomiri")
SINK = "@DEFAULT_AUDIO_SINK@"

ACTIONS_XML = """
<node>
  <interface name="org.gtk.Actions">
    <method name="List">
      <arg type="as" direction="out"/>
    </method>
    <method name="Describe">
      <arg type="s" direction="in"/>
      <arg type="(bgav)" direction="out"/>
    </method>
    <method name="DescribeAll">
      <arg type="a{s(bgav)}" direction="out"/>
    </method>
    <method name="Activate">
      <arg type="s" direction="in"/>
      <arg type="av" direction="in"/>
      <arg type="a{sv}" direction="in"/>
    </method>
    <method name="SetState">
      <arg type="s" direction="in"/>
      <arg type="v" direction="in"/>
      <arg type="a{sv}" direction="in"/>
    </method>
    <signal name="Changed">
      <arg type="as"/>
      <arg type="a{sb}"/>
      <arg type="a{sv}"/>
      <arg type="a{s(bgav)}"/>
    </signal>
  </interface>
</node>
"""

MENUS_XML = """
<node>
  <interface name="org.gtk.Menus">
    <method name="Start">
      <arg type="au" direction="in"/>
      <arg type="a(uuaa{sv})" direction="out"/>
    </method>
    <method name="End">
      <arg type="au" direction="in"/>
    </method>
    <signal name="Changed">
      <arg type="au"/>
    </signal>
  </interface>
</node>
"""


# ---------------------------------------------------------------------------
# mixer helpers
# ---------------------------------------------------------------------------

def _wpctl(*args):
    env = dict(os.environ)
    env["XDG_RUNTIME_DIR"] = RUNTIME_DIR
    try:
        return subprocess.run(
            ["/usr/bin/wpctl"] + list(args),
            env=env,
            capture_output=True,
            text=True,
            timeout=4,
        ).stdout.strip()
    except Exception:
        return ""


class Mixer:
    def __init__(self):
        self.volume = 0.0
        self.muted = False
        self.refresh()

    def refresh(self):
        out = _wpctl("get-volume", SINK)
        # "Volume: 0.45" or "Volume: 0.45 [MUTED]"
        self.muted = "MUTED" in out
        parts = out.split()
        if len(parts) >= 2:
            try:
                self.volume = max(0.0, min(1.0, float(parts[1])))
            except ValueError:
                pass
        return self.volume, self.muted

    def set_volume(self, value):
        value = max(0.0, min(1.0, float(value)))
        _wpctl("set-volume", SINK, "%.4f" % value)
        self.refresh()
        return self.volume

    def set_mute(self, mute):
        _wpctl("set-mute", SINK, "1" if mute else "0")
        self.refresh()
        return self.muted


MIXER = Mixer()


# ---------------------------------------------------------------------------
# action table
# ---------------------------------------------------------------------------

# name -> (parameter signature '', state signature or None)
#
# "volume" takes an *int step* (-1 / 0 / +1) when it is Activated -- that is
# what Lomiri's VolumeControl passes for the hardware keys -- while SetState
# carries the absolute 0..1 double the panel slider drags to.  Declaring the
# parameter as "d" made every key press look like an absolute 1.0 and pinned
# the sink at 100%.
#
# Every action is exported twice: under its bare name and under the
# "indicator." prefixed name.  The panel menu (org.gtk.Menus) refers to
# "indicator.volume" exactly like upstream ayatana-indicator-sound does, while
# Lomiri's VolumeControl.qml asks the action group for plain "volume" when a
# hardware key is pressed.  With only one of the two names present the other
# side silently gets nothing -- that is why the slider could not be dragged and
# the keys never moved it.
ACTIONS = {
    "volume": ("i", "d"),
    "indicator.volume": ("i", "d"),
    "volume-sync": ("", "d"),
    "indicator.volume-sync": ("", "d"),
    "mute": ("", None),
    "silent-mode": ("", "b"),
    "indicator.silent-mode": ("", "b"),
    "high-volume": ("", "b"),
    "phone-settings": ("", None),
    "indicator.phone-settings": ("", None),
    "indicator-shown": ("", "b"),
    "scroll": ("", None),
}

VOLUME_STEP = 0.05


def base_name(name):
    return name[len("indicator."):] if name.startswith("indicator.") else name


def action_state(name):
    name = base_name(name)
    if name in ("volume", "volume-sync"):
        return GLib.Variant("d", MIXER.volume)
    if name == "silent-mode":
        return GLib.Variant("b", MIXER.muted)
    if name == "high-volume":
        return GLib.Variant("b", False)
    if name == "indicator-shown":
        return GLib.Variant("b", False)
    return None


def describe(name):
    """Return the (bgav) tuple: enabled, parameter signature, state list."""
    if name not in ACTIONS:
        raise KeyError(name)
    param_sig, state_sig = ACTIONS[name]
    state = []
    if state_sig is not None:
        st = action_state(name)
        if st is not None:
            state = [st]
    return (True, param_sig, state)


# ---------------------------------------------------------------------------
# menu table
# ---------------------------------------------------------------------------

ROOT_ID = 0
MAIN_ID = 1


def root_items():
    return [
        {
            "action": GLib.Variant("s", "indicator.indicator-shown"),
            "x-ayatana-type": GLib.Variant("s", "org.ayatana.indicator.root"),
            ":submenu": GLib.Variant("(uu)", (MAIN_ID, 0)),
        }
    ]


def main_items():
    icon_low = GLib.Variant("(sas)", ("themed", ["audio-volume-low-zero",
                                                 "audio-volume-low",
                                                 "audio-volume-muted"]))
    icon_high = GLib.Variant("(sas)", ("themed", ["audio-volume-high",
                                                  "audio-volume"]))
    slider = {
        "action": GLib.Variant("s", "indicator.volume"),
        "label": GLib.Variant("s", "Volume"),
        "x-ayatana-type": GLib.Variant("s", "org.ayatana.indicator.slider"),
        "x-ayatana-sync-action": GLib.Variant("s", "indicator.volume-sync"),
        # Lomiri's sliderMenu reads these two straight off the menu item:
        #   enabled:  menuData.sensitive          -> missing here meant false,
        #                                           i.e. the slider was dead to
        #                                           touch no matter what the
        #                                           action did
        #   serverValue: menuData.actionState     -> its starting position
        "sensitive": GLib.Variant("b", True),
        "action-state": GLib.Variant("d", MIXER.volume),
        "min-value": GLib.Variant("d", 0.0),
        "max-value": GLib.Variant("d", 1.0),
        "step": GLib.Variant("d", 0.01),
        "min-icon": icon_low,
        "max-icon": icon_high,
    }
    switch = {
        "action": GLib.Variant("s", "indicator.silent-mode"),
        "label": GLib.Variant("s", "Silent Mode"),
        "x-ayatana-type": GLib.Variant("s", "org.ayatana.indicator.switch"),
        "sensitive": GLib.Variant("b", True),
        "target": GLib.Variant("b", MIXER.muted),
    }
    settings = {
        "action": GLib.Variant("s", "indicator.phone-settings"),
        "label": GLib.Variant("s", "Sound Settings"),
    }
    return [slider, switch, settings]


MENUS = {ROOT_ID: root_items, MAIN_ID: main_items}


# ---------------------------------------------------------------------------
# DBus plumbing
# ---------------------------------------------------------------------------

class Service:
    def __init__(self):
        self.conn = None
        self.subscriptions = []          # menu ids Lomiri is watching
        self.actions_iface = Gio.DBusNodeInfo.new_for_xml(ACTIONS_XML).interfaces[0]
        self.menus_iface = Gio.DBusNodeInfo.new_for_xml(MENUS_XML).interfaces[0]
        self.last_volume = MIXER.volume
        self.last_muted = MIXER.muted

    # -- org.gtk.Actions ------------------------------------------------
    def actions_call(self, conn, sender, path, iface, method, params, inv):
        try:
            if method == "List":
                inv.return_value(GLib.Variant("(as)", (list(ACTIONS.keys()),)))
            elif method == "Describe":
                (name,) = params.unpack()
                inv.return_value(GLib.Variant("((bgav))", (describe(name),)))
            elif method == "DescribeAll":
                table = {n: describe(n) for n in ACTIONS}
                inv.return_value(GLib.Variant("(a{s(bgav)})", (table,)))
            elif method == "Activate":
                name, args, _platform = params.unpack()
                self.activate(name, list(args))
                inv.return_value(None)
            elif method == "SetState":
                name, value, _platform = params.unpack()
                self.set_state(name, value)
                inv.return_value(None)
            else:
                inv.return_dbus_error("org.gtk.Actions.Error", "unknown method")
        except Exception as exc:      # noqa: BLE001 - never kill the service
            print("actions error %s: %s" % (method, exc), flush=True)
            try:
                inv.return_dbus_error("org.gtk.Actions.Error", str(exc))
            except Exception:
                pass

    def activate(self, name, args):
        name = base_name(name)
        if name == "volume":
            # Activate carries a step, not an absolute level.
            step = 0
            if args:
                try:
                    raw = args[0]
                    step = int(raw.unpack() if hasattr(raw, "unpack") else raw)
                except (TypeError, ValueError):
                    step = 0
            if step:
                delta = VOLUME_STEP if step > 0 else -VOLUME_STEP
                MIXER.set_volume(MIXER.volume + delta)
        elif name == "volume-sync":
            pass
        elif name in ("mute", "silent-mode"):
            MIXER.set_mute(not MIXER.muted)
        elif name == "phone-settings":
            self.open_settings()
        self.publish_changes()

    def set_state(self, name, value):
        name = base_name(name)
        if name == "volume":
            MIXER.set_volume(_as_double(value))
        elif name == "silent-mode":
            MIXER.set_mute(bool(value))
        self.publish_changes()

    def open_settings(self):
        env = dict(os.environ)
        env["XDG_RUNTIME_DIR"] = RUNTIME_DIR
        try:
            subprocess.Popen(
                ["/usr/local/bin/a23-app", "/usr/bin/lomiri-system-settings", "sound"],
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception as exc:  # noqa: BLE001
            print("cannot open settings: %s" % exc, flush=True)

    def publish_changes(self):
        vol = GLib.Variant("d", MIXER.volume)
        mute = GLib.Variant("b", MIXER.muted)
        changed = {
            "volume": vol,
            "indicator.volume": vol,
            "volume-sync": vol,
            "indicator.volume-sync": vol,
            "silent-mode": mute,
            "indicator.silent-mode": mute,
        }
        # The first field of Changed lists which actions moved.  It used to be
        # empty, so QDBusActionGroup in Lomiri rebuilt nothing: the panel slider
        # kept showing its old position and snapped back on every drag, and the
        # volume keys never moved it.
        self.emit(ACTIONS_PATH, "org.gtk.Actions", "Changed",
                  GLib.Variant("(asa{sb}a{sv}a{s(bgav)})",
                               (list(changed.keys()), {}, changed, {})))

    # -- org.gtk.Menus --------------------------------------------------
    def menus_call(self, conn, sender, path, iface, method, params, inv):
        try:
            if method == "Start":
                (ids,) = params.unpack()
                out = []
                for menu_id in ids:
                    self.watch(menu_id)
                    builder = MENUS.get(menu_id)
                    items = builder() if builder else []
                    out.append((menu_id, 0, items))
                inv.return_value(GLib.Variant("(a(uuaa{sv}))", (out,)))
            elif method == "End":
                (ids,) = params.unpack()
                for menu_id in ids:
                    if menu_id in self.subscriptions:
                        self.subscriptions.remove(menu_id)
                inv.return_value(None)
            else:
                inv.return_dbus_error("org.gtk.Menus.Error", "unknown method")
        except Exception as exc:      # noqa: BLE001
            print("menus error %s: %s" % (method, exc), flush=True)
            try:
                inv.return_dbus_error("org.gtk.Menus.Error", str(exc))
            except Exception:
                pass

    def watch(self, menu_id):
        if menu_id not in self.subscriptions:
            self.subscriptions.append(menu_id)

    def emit(self, path, iface, signal, variant):
        if self.conn is None:
            return
        try:
            self.conn.emit_signal(None, path, iface, signal, variant)
        except Exception as exc:      # noqa: BLE001
            print("emit failed: %s" % exc, flush=True)

    # -- polling --------------------------------------------------------
    def poll(self):
        volume, muted = MIXER.refresh()
        if abs(volume - self.last_volume) > 0.004 or muted != self.last_muted:
            self.last_volume = volume
            self.last_muted = muted
            self.publish_changes()
            # the menu carries the switch target, refresh what Lomiri watches
            if self.subscriptions:
                self.emit(MENU_PATH, "org.gtk.Menus", "Changed",
                          GLib.Variant("(au)", (list(self.subscriptions),)))
        return True

    # -- bootstrap ------------------------------------------------------
    def on_bus(self, conn, name):
        self.conn = conn
        conn.register_object(ACTIONS_PATH, self.actions_iface,
                             self.actions_call, None, None)
        conn.register_object(MENU_PATH, self.menus_iface,
                             self.menus_call, None, None)
        print("serving %s on %s and %s" % (name, ACTIONS_PATH, MENU_PATH),
              flush=True)


def _as_double(value):
    """Slider values arrive as double, but be tolerant of int from elsewhere."""
    if isinstance(value, GLib.Variant):
        try:
            return float(value.unpack())
        except Exception:
            return 0.0
    try:
        return float(value)
    except (TypeError, ValueError):
        return 0.0


def main():
    service = Service()

    def on_name_lost(connection, name):
        # Another instance took over (normally a restarted Lomiri session).
        # Exit so exactly one process owns the name and drives the sink.
        print("name %s lost, exiting" % name, flush=True)
        GLib.MainLoop().quit()

    Gio.bus_own_name(
        Gio.BusType.SESSION,
        BUS_NAME,
        # REPLACE: a freshly started session must win over a stale instance
        # left behind by the previous one, otherwise the new slider writes into
        # a dead process.
        Gio.BusNameOwnerFlags.REPLACE,
        service.on_bus,
        None,
        on_name_lost,
    )
    GLib.timeout_add(700, service.poll)
    GLib.MainLoop().run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
