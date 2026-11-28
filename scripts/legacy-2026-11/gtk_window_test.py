#!/usr/bin/python3
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk

win = Gtk.Window(title="KBTest")
win.set_default_size(400, 120)
win.set_keep_above(True)
btn = Gtk.Button(label="HELLO")
btn.connect("clicked", lambda w: print("clicked", flush=True))
win.add(btn)
win.show_all()
Gtk.main()
