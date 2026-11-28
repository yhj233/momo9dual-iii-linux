#!/usr/bin/env python3
"""Probe: GTK keyboard window that does NOT take focus; button callback fires
wtype.  This is the exact code path a real tap would take.  Window starts
FIRST, foot starts AFTER so foot owns keyboard focus when the button fires.
"""
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib
import subprocess
import os

LOG = "/tmp/kb-probe.log"

def log(msg):
    with open(LOG, "a") as f:
        f.write(msg + "\n")

def on_key(btn, text):
    env = dict(os.environ)
    env["XDG_RUNTIME_DIR"] = "/run/lomiri"
    env["WAYLAND_DISPLAY"] = "wayland-0"
    log("callback fired: %s" % text)
    r = subprocess.run(["wtype", "-d", "80", text], env=env,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    log("wtype rc=%s out=%s" % (r.returncode, r.stdout.decode("utf-8", "ignore")))

win = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
win.set_title("kb-probe")
win.set_default_size(760, 120)
win.move(20, 340)
win.set_accept_focus(False)       # X11 hint; may or may not work on Mir
win.set_focus_on_map(False)
win.set_skip_taskbar_hint(True)
win.set_skip_pager_hint(True)
win.set_decorated(False)
win.stick()

box = Gtk.Box(spacing=4)
win.add(box)
for ch in ["KBFOCUSOK"]:
    b = Gtk.Button(label=ch)
    b.connect("clicked", on_key, ch)
    box.pack_start(b, True, True, 0)

win.show_all()
log("window shown, accept_focus=%s" % win.get_accept_focus())

# Fire the button callback 4s later (same path as a real tap)
def fire():
    for b in box.get_children():
        b.emit("clicked")
    return False

GLib.timeout_add_seconds(4, fire)
Gtk.main()
