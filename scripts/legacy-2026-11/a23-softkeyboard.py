#!/usr/bin/env python3
"""On-screen keyboard for Lomiri/Mir on the A23 tablet.

Why this exists
---------------
Debian's maliit 2.3 speaks zwp_input_method_unstable_v1, but Mir 2.12 only
exposes v2, so maliit's panel never appears.  wvkbd uses virtual-keyboard v1
plus a layer-shell surface -- the layer-shell surface makes Lomiri's QtMir
crash (pure virtual method -> SIGABRT).  This keyboard uses an ORDINARY GTK
window (xdg-shell toplevel, the same class as foot, which QtMir handles fine)
and injects each key through `wtype` (zwp_virtual_keyboard_v1, which Mir does
support and which was verified to reach foot).

The window sets accept-focus=False / focus-on-map=False so tapping a key does
not steal keyboard focus from the text field being typed into.

Runtime files live in /run/lomiri (NOT /run/user/0, which logind wipes).
"""
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib
import subprocess
import os
import threading

# FIFO must live in /run/lomiri, NOT /tmp: systemd-tmpfiles can replace the
# named pipe with a regular file, leaving the listener stuck on EOF.  The
# runtime dir is never cleaned, so mkfifo always succeeds here.
FIFO = "/run/lomiri/a23-skb-fifo"

ENV = dict(os.environ)
ENV.update({
    "XDG_RUNTIME_DIR": "/run/lomiri",
    "WAYLAND_DISPLAY": "wayland-0",
})
LOG = "/tmp/a23-softkeyboard.log"
SHIFT = {"`": "~", "1": "!", "2": "@", "3": "#", "4": "$", "5": "%",
         "6": "^", "7": "&", "8": "*", "9": "(", "0": ")",
         "-": "_", "=": "+", "[": "{", "]": "}", "\\": "|",
         ";": ":", "'": '"', ",": "<", ".": ">", "/": "?"}

def log(msg):
    with open(LOG, "a") as f:
        f.write(msg + "\n")

state = {"shift": False, "buf": "", "flush_src": None}

def _do_flush():
    """One wtype call for the whole pending buffer (avoids per-key focus churn)."""
    text = state["buf"]
    state["buf"] = ""
    state["flush_src"] = None
    if not text:
        return False
    log("flush: %r" % text)
    try:
        r = subprocess.run(["wtype", text], env=ENV,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           timeout=5)
        log("  rc=%s out=%s" % (r.returncode,
                                r.stdout.decode("utf-8", "ignore").strip()))
    except Exception as e:
        log("  error: %s" % e)
    return False  # one-shot

def flush():
    if state["flush_src"]:
        GLib.source_remove(state["flush_src"])
        state["flush_src"] = None
    _do_flush()

def buffer_char(ch):
    state["buf"] += ch
    if state["flush_src"]:
        GLib.source_remove(state["flush_src"])
    # Merge rapid taps into a single wtype call.
    state["flush_src"] = GLib.timeout_add(250, _do_flush)

def send_special(name):
    flush()  # push any pending text first
    try:
        r = subprocess.run(["wtype", "-k", name], env=ENV,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           timeout=5)
        log("special %s rc=%s" % (name, r.returncode))
    except Exception as e:
        log("special %s error: %s" % (name, e))

def send_key(key):
    """Translate a logical key into wtype input / special key sequence."""
    special = {
        "ENTER": "Return", "TAB": "Tab", "SPACE": " ",
        "BACK": "BackSpace", "ESC": "Escape",
    }
    if key in special:
        sp = special[key]
        log("send_key: %s" % key)
        if sp == " ":
            buffer_char(" ")
        else:
            send_special(sp)
        return
    if key == "SHIFT":
        state["shift"] = not state["shift"]
        log("shift=%s" % state["shift"])
        return
    ch = key
    if state["shift"]:
        ch = SHIFT.get(key, key.upper())
        state["shift"] = False  # one-shot shift, like a real keyboard
        log("shift consumed -> %r" % ch)
    buffer_char(ch)

class KeyButton(Gtk.Button):
    def __init__(self, label, key, wide=False):
        Gtk.Button.__init__(self, label=label)
        self.key = key
        self.set_can_focus(False)
        if wide:
            self.set_size_request(50, 34)
        else:
            self.set_size_request(32, 34)
        self.connect("clicked", self._clicked)
        self.connect("touch-event", self._touch)

    def _clicked(self, btn):
        send_key(self.key)

    def _touch(self, btn, ev):
        # On Mir, GTK emits touch-event but may skip clicked for touch.
        if ev.type == Gdk.EventType.TOUCH_END:
            send_key(self.key)
            return True
        return False

def row(keys):
    box = Gtk.Box(spacing=1)
    box.set_homogeneous(False)
    for label, key, wide in keys:
        box.pack_start(KeyButton(label, key, wide), False, False, 0)
    return box

def build_window():
    # QtMir forces freestyle surfaces to 640x480 regardless of set_default_size.
    # Compress buttons with CSS so 14 keys fit inside that 640px width.
    css = b"""
      button {
        min-width: 0; min-height: 0;
        padding: 0 2px;
        font-size: 11px;
        margin: 0;
      }
    """
    provider = Gtk.CssProvider()
    provider.load_from_data(css)
    Gtk.StyleContext.add_provider_for_screen(
        Gdk.Screen.get_default(), provider,
        Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

    win = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
    win.set_title("A23 Keyboard")
    win.set_decorated(False)
    win.set_accept_focus(False)
    win.set_focus_on_map(False)
    win.set_skip_taskbar_hint(True)
    win.set_skip_pager_hint(True)
    win.set_keep_above(True)
    # 800px-wide panel: keep the window compact so Lomiri's placement cannot
    # push the rightmost keys (BACK/ENTER) off-screen.  move() is ignored by
    # Wayland compositors, so size is the only reliable control we have.
    win.set_default_size(600, 185)
    win.set_position(Gtk.WindowPosition.CENTER)

    vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
    win.add(vbox)

    rows = [
        [("`","`",0),("1","1",0),("2","2",0),("3","3",0),("4","4",0),("5","5",0),
         ("6","6",0),("7","7",0),("8","8",0),("9","9",0),("0","0",0),
         ("-","-",0),("=","=",0),("BACK","BACK",1)],
        [("TAB","TAB",1),("q","q",0),("w","w",0),("e","e",0),("r","r",0),
         ("t","t",0),("y","y",0),("u","u",0),("i","i",0),("o","o",0),
         ("p","p",0),("[","[",0),("]","]",0),("\\","\\",0)],
        [("SHIFT","SHIFT",1),("a","a",0),("s","s",0),("d","d",0),("f","f",0),
         ("g","g",0),("h","h",0),("j","j",0),("k","k",0),("l","l",0),
         (";",";",0),("'","'",0),("ENTER","ENTER",1)],
        [("SYM","SYM",1),("z","z",0),("x","x",0),("c","c",0),("v","v",0),
         ("b","b",0),("n","n",0),("m","m",0),(",",",",0),(".",".",0),
         ("/","/",0),("SPACE","SPACE",1)],
        [("ESC","ESC",1),("HIDE","HIDE",1)],
    ]
    for r in rows:
        vbox.pack_start(row([(a, b, w) for a, b, w in r]), False, False, 0)

    # HIDE uses the same signal as show, so the daemon can bring it back.
    for b in vbox.get_children()[-1].get_children():
        if b.key == "HIDE":
            b.connect("clicked", lambda x: Gtk.main_quit())

    win.show_all()
    return win

def fifo_listener():
    """Allow triggering the exact same send_key() path from SSH/scripts."""
    import time
    while True:
        try:
            if not os.path.exists(FIFO):
                os.mkfifo(FIFO)
            with open(FIFO, "r") as f:
                for line in f:
                    line = line.strip()
                    if not line:
                        continue
                    log("fifo: %r" % line)
                    if line == "HIDE":
                        GLib.idle_add(Gtk.main_quit)
                    elif len(line) == 1:
                        GLib.idle_add(send_key, line)
                    else:
                        # A whole string in one fifo line -> one wtype call
                        def push(s=line):
                            for c in s:
                                buffer_char(c)
                        GLib.idle_add(push)
        except Exception as e:
            log("fifo error: %s" % e)
            time.sleep(1)

if __name__ == "__main__":
    log("=== started ===")
    build_window()
    t = threading.Thread(target=fifo_listener, daemon=True)
    t.start()
    Gtk.main()
    log("=== exited ===")
