#!/usr/bin/env python3
# 往 MC 窗口注入一个按键（这台机器没有键盘）。
# 用法: mckey.py F3
import ctypes
import sys
import time

X11 = ctypes.CDLL("libX11.so.6")
XTST = ctypes.CDLL("libXtst.so.6")

X11.XOpenDisplay.restype = ctypes.c_void_p
X11.XOpenDisplay.argtypes = [ctypes.c_char_p]
X11.XDefaultRootWindow.restype = ctypes.c_ulong
X11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X11.XQueryTree.argtypes = [ctypes.c_void_p, ctypes.c_ulong,
                           ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_ulong),
                           ctypes.POINTER(ctypes.POINTER(ctypes.c_ulong)),
                           ctypes.POINTER(ctypes.c_uint)]
X11.XFetchName.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_char_p)]
X11.XSetInputFocus.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong]
X11.XGetGeometry.argtypes = [ctypes.c_void_p, ctypes.c_ulong,
                             ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_int),
                             ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_uint),
                             ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint),
                             ctypes.POINTER(ctypes.c_uint)]
X11.XKeysymToKeycode.restype = ctypes.c_ubyte
X11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
X11.XFlush.argtypes = [ctypes.c_void_p]
XTST.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]

KEYSYMS = {"F1": 0xFFBE, "F3": 0xFFC5, "F11": 0xFFC8, "ESCAPE": 0xFF1B}

name = sys.argv[1].upper() if len(sys.argv) > 1 else "F3"
sym = KEYSYMS.get(name)
if sym is None:
    print("unknown key", name)
    sys.exit(1)

d = X11.XOpenDisplay(b":0")
if not d:
    print("no display")
    sys.exit(3)
dpy = ctypes.c_void_p(d)
root = X11.XDefaultRootWindow(dpy)


def walk(win, depth=0):
    r, p = ctypes.c_ulong(), ctypes.c_ulong()
    kids = ctypes.POINTER(ctypes.c_ulong)()
    n = ctypes.c_uint()
    if not X11.XQueryTree(dpy, win, ctypes.byref(r), ctypes.byref(p),
                          ctypes.byref(kids), ctypes.byref(n)):
        return []
    out = []
    for i in range(n.value):
        w = kids[i]
        nm = ctypes.c_char_p()
        tname = ""
        if X11.XFetchName(dpy, w, ctypes.byref(nm)) and nm.value:
            tname = nm.value.decode("latin1")
        out.append((w, tname))
        if depth < 3:
            out.extend(walk(w, depth + 1))
    return out


def geom(w):
    r = ctypes.c_ulong()
    x, y = ctypes.c_int(), ctypes.c_int()
    ww, hh = ctypes.c_uint(), ctypes.c_uint()
    bw, dep, nc = ctypes.c_uint(), ctypes.c_uint(), ctypes.c_uint()
    X11.XGetGeometry(dpy, w, ctypes.byref(r), ctypes.byref(x), ctypes.byref(y),
                     ctypes.byref(ww), ctypes.byref(hh), ctypes.byref(bw),
                     ctypes.byref(dep), ctypes.byref(nc))
    return ww.value, hh.value


wins = [(w, n) for w, n in walk(root) if n.startswith("Minecraft")]
if not wins:
    print("no minecraft window")
    sys.exit(4)
target = max(wins, key=lambda t: geom(t[0])[0])[0]
print("target 0x%x %dx%d -> %s" % ((target,) + geom(target) + (name,)))

X11.XSetInputFocus(dpy, target, 2, 0)
X11.XFlush(dpy)
time.sleep(0.3)
kc = X11.XKeysymToKeycode(dpy, sym)
XTST.XTestFakeKeyEvent(dpy, kc, 1, 0)
XTST.XTestFakeKeyEvent(dpy, kc, 0, 0)
X11.XFlush(dpy)
print("sent", name)
