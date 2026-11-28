#!/usr/bin/python3
"""Verify: a non-focus GTK window + wtype still injects into previously focused app."""
import gi
import subprocess
import threading
import time
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib

env = {"XDG_RUNTIME_DIR": "/run/user/0", "WAYLAND_DISPLAY": "wayland-0",
       "PATH": "/usr/local/bin:/usr/bin:/bin"}

win = Gtk.Window(title="KBFocusTest")
win.set_default_size(500, 140)
win.set_keep_above(True)
win.set_accept_focus(False)
win.set_focus_on_map(False)
btn = Gtk.Button(label="SEND TEST")
win.add(btn)
win.show_all()


def auto_type():
    time.sleep(4)
    print("auto typing FOCUSOK", flush=True)
    subprocess.run(["wtype", "FOCUSOK"], env=env)
    return False


GLib.idle_add(auto_type)
Gtk.main()
