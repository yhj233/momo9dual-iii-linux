import ctypes, sys, time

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
X11.XGetWindowAttributes.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_void_p]
X11.XGetGeometry.argtypes = [ctypes.c_void_p, ctypes.c_ulong,
                             ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_int),
                             ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_uint),
                             ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint),
                             ctypes.POINTER(ctypes.c_uint)]
X11.XKeysymToKeycode.restype = ctypes.c_ubyte
X11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
X11.XFlush.argtypes = [ctypes.c_void_p]
XTST.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]

PANEL_W, PANEL_H = 800, 480

d = X11.XOpenDisplay(b":0")
if not d:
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
        name = ""
        if X11.XFetchName(dpy, w, ctypes.byref(nm)) and nm.value:
            name = nm.value.decode("latin1")
        out.append((w, name))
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


mc_wins = [(w, n) for w, n in walk(root) if n.startswith("Minecraft")]
if not mc_wins:
    sys.exit(4)

# 已经出现 800x480 的窗口 -> 认为全屏完成
for w, n in mc_wins:
    ww, hh = geom(w)
    if ww == PANEL_W:
        print("fullscreen window 0x%x %dx%d" % (w, ww, hh))
        sys.exit(0)

target = mc_wins[0][0]
ww, hh = geom(target)
print("window 0x%x geometry %dx%d" % (target, ww, hh))

X11.XSetInputFocus(dpy, target, 2, 0)
X11.XFlush(dpy)
time.sleep(0.2)
kc = X11.XKeysymToKeycode(dpy, 0xFFC8)   # XK_F11
XTST.XTestFakeKeyEvent(dpy, kc, 1, 0)
XTST.XTestFakeKeyEvent(dpy, kc, 0, 0)
X11.XFlush(dpy)
print("F11 sent")
sys.exit(2)
