#!/usr/bin/env python3
"""On-screen keyboard for Lomiri/Mir on the A23 tablet.

Input path: zwp_input_method_v2 commit_string via a23-im-once (short-lived
helper).  wtype is NOT used: wtype 0.4 uploads a broken minimal keymap that
Mir 2.12 rejects, so its keycodes never reach applications.  IM v2 commits
text directly into the focused text input (verified with GTK/QtMir apps).

Window: a plain GTK toplevel.  QtMir forces toplevels to ~736x376, so the
layout uses homogeneous expand at every level to fill the whole surface;
no white padding is left behind.
"""
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib
import subprocess, os, threading, time

LOG = "/tmp/a23-softkeyboard.log"
IM_FIFO = "/run/lomiri/a23-im-fifo"   # written by the a23-im daemon

ENV = dict(os.environ)
ENV.update({"XDG_RUNTIME_DIR": "/run/lomiri", "WAYLAND_DISPLAY": "wayland-0",
            "GDK_BACKEND": "wayland", "HOME": "/root"})

SHIFT = {"`":"~","1":"!","2":"@","3":"#","4":"$","5":"%","6":"^","7":"&","8":"*",
         "9":"(","0":")","-":"_","=":"+","[":"{","]":"}","\\":"|",";":":",
         "'":'"',",":"<",".":">","/":"?"}

def log(m):
    try:
        with open(LOG, "a") as f:
            f.write(str(m) + "\n")
    except Exception:
        pass

state = {"shift": False, "buf": "", "src": None}

def im_write(line):
    """Send one command line to the resident a23-im daemon via its FIFO."""
    try:
        with open(IM_FIFO, "w") as f:
            f.write(line + "\n")
        log("im fifo: %s" % line)
    except Exception as e:
        log("im fifo err: %s" % e)

def _commit_buf():
    txt = state["buf"]
    state["buf"] = ""
    state["src"] = None
    if not txt:
        return False
    log("commit text %r" % txt)
    im_write("t " + txt)
    return False

def buf_char(ch):
    state["buf"] += ch
    if state["src"]:
        GLib.source_remove(state["src"])
    state["src"] = GLib.timeout_add(220, _commit_buf)

def flush():
    if state["src"]:
        GLib.source_remove(state["src"])
    _commit_buf()

def im_cmd(mode, arg=None):
    flush()
    im_write(mode + ((" " + arg) if arg else ""))

def send_key(key):
    if key == "SHIFT":
        state["shift"] = not state["shift"]
        return
    if key == "BACK":
        im_cmd("b"); return
    if key == "ENTER":
        im_cmd("n"); return
    if key == "SPACE":
        buf_char(" "); return
    if key == "TAB":
        buf_char("    "); return
    if key == "ESC":
        return
    if key == "HIDE":
        GLib.idle_add(Gtk.main_quit); return
    if key == "SYM":
        return
    ch = key
    if state["shift"]:
        ch = SHIFT.get(key, key.upper())
        state["shift"] = False
    buf_char(ch)

class KeyButton(Gtk.Button):
    def __init__(self, label, key):
        Gtk.Button.__init__(self, label=label)
        self.key = key
        self.set_can_focus(False)
        self.set_size_request(0, 0)
        self._armed = False

    def do_clicked(self):
        if self._armed:
            self._armed = False
            return
        send_key(self.key)

    def on_touch(self, ev):
        if ev.type == Gdk.EventType.TOUCH_BEGIN:
            self._armed = True
            return True
        if ev.type == Gdk.EventType.TOUCH_END:
            self._armed = False
            send_key(self.key)
            return True
        return False

def row(keys):
    box = Gtk.Box(spacing=2)
    box.set_homogeneous(True)
    for label, key in keys:
        b = KeyButton(label, key)
        b.connect("touch-event", lambda w, e: w.on_touch(e))
        box.pack_start(b, True, True, 0)
    return box

def build():
    css = b"""
      window { background: #e8e8e8; }
      button { min-width:0; min-height:0; padding:2px 1px; margin:0;
               font-size:16px; background:#ffffff; border:1px solid #b0b0b0;
               border-radius:3px; }
      button:active { background:#c8d8f0; }
    """
    p = Gtk.CssProvider()
    p.load_from_data(css)
    Gtk.StyleContext.add_provider_for_screen(
        Gdk.Screen.get_default(), p, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

    w = Gtk.Window(type=Gtk.WindowType.TOPLEVEL)
    w.set_title("A23 Keyboard")
    w.set_decorated(False)
    w.set_accept_focus(False)
    w.set_focus_on_map(False)
    w.set_skip_taskbar_hint(True)
    w.set_skip_pager_hint(True)
    w.set_keep_above(True)
    w.set_default_size(480, 240)

    vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
    vbox.set_homogeneous(True)
    w.add(vbox)

    rows = [
        [("`","`"),("1","1"),("2","2"),("3","3"),("4","4"),("5","5"),("6","6"),
         ("7","7"),("8","8"),("9","9"),("0","0"),("-","-"),("=","="),("BACK","BACK")],
        [("TAB","TAB"),("q","q"),("w","w"),("e","e"),("r","r"),("t","t"),("y","y"),
         ("u","u"),("i","i"),("o","o"),("p","p"),("[","["),("]","]"),("\\","\\")],
        [("SHIFT","SHIFT"),("a","a"),("s","s"),("d","d"),("f","f"),("g","g"),("h","h"),
         ("j","j"),("k","k"),("l","l"),(";",";"),("'","'"),("ENTER","ENTER")],
        [("SYM","SYM"),("z","z"),("x","x"),("c","c"),("v","v"),("b","b"),("n","n"),
         ("m","m"),(",",","),(".","."),("/","/"),("SPACE","SPACE")],
        [("ESC","ESC"),("HIDE","HIDE")],
    ]
    for r in rows:
        vbox.pack_start(row(r), True, True, 0)
    w.show_all()
    return w

FIFO = "/run/lomiri/a23-skb-fifo"

def fifo_listener():
    """Allow SSH/script to drive send_key() for testing and automation."""
    try:
        if not os.path.exists(FIFO):
            os.mkfifo(FIFO)
    except Exception as e:
        log("mkfifo: %s" % e)
        return
    while True:
        try:
            with open(FIFO, "r") as f:
                for line in f:
                    line = line.strip()
                    if not line:
                        continue
                    log("fifo: %r" % line)
                    if line.startswith("KEY:"):
                        GLib.idle_add(send_key, line[4:])
                    elif line.startswith("TEXT:"):
                        for c in line[5:]:
                            GLib.idle_add(buf_char, c)
                    elif line == "HIDE":
                        GLib.idle_add(Gtk.main_quit)
        except Exception as e:
            log("fifo err: %s" % e)
            time.sleep(1)

if __name__ == "__main__":
    log("=== started ===")
    build()
    threading.Thread(target=fifo_listener, daemon=True).start()
    Gtk.main()
    log("=== exited ===")
