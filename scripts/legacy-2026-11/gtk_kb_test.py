#!/usr/bin/python3
"""Prototype: does clicking a GTK button inject text into the previously focused app?"""
import gi
import subprocess
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk

def send(widget):
    subprocess.run(["wtype", "Z"], env=None)

win = Gtk.Window(title="KBTest")
win.set_default_size(400, 120)
win.set_keep_above(True)
btn = Gtk.Button(label="SEND Z")
btn.connect("clicked", send)
win.add(btn)
win.show_all()
Gtk.main()
