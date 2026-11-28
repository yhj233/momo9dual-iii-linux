#!/usr/bin/python3
"""Minimal org.PulseAudio1 compatibility service.

ayatana-indicator-sound asks org.PulseAudio1 for the PulseAudio socket path
before it talks to libpulse.  Debian runs PipeWire here, and pipewire-pulse
does not own that name, so the indicator bails out (and then crashes on a
NULL server).  This service answers the only two things the indicator needs.
"""

import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

SOCKET = os.environ.get("A23_PULSE_SOCKET", "/run/lomiri/pulse/native")

XML = """
<node>
  <interface name="org.PulseAudio.ServerLookup1">
    <method name="GetSocketPath">
      <arg type="s" direction="out" name="path"/>
    </method>
    <method name="GetServerString">
      <arg type="s" direction="out" name="server"/>
    </method>
    <property name="Address" type="s" access="read"/>
  </interface>
</node>
"""


def on_method(conn, sender, path, iface, method, params, invocation):
    if method == "GetSocketPath":
        invocation.return_value(GLib.Variant("(s)", (SOCKET,)))
    elif method == "GetServerString":
        invocation.return_value(GLib.Variant("(s)", ("unix:" + SOCKET,)))
    else:
        invocation.return_value(None)


def on_property(conn, sender, path, iface, prop):
    if prop == "Address":
        return GLib.Variant("s", "unix:" + SOCKET)
    return None


node = Gio.DBusNodeInfo.new_for_xml(XML)
iface = node.interfaces[0]


def on_bus(conn, name):
    conn.register_object(
        "/org/pulseaudio/server_lookup1", iface, on_method, on_property, None
    )


def main():
    if not os.path.exists(SOCKET):
        print("socket %s not there yet, waiting" % SOCKET, flush=True)
    loop = GLib.MainLoop()
    Gio.bus_own_name(
        Gio.BusType.SESSION,
        "org.PulseAudio1",
        Gio.BusNameOwnerFlags.NONE,
        on_bus,
        None,
        None,
    )
    loop.run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
