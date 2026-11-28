#!/usr/bin/env python3
# 往 MC 的**全屏**窗口注入按键或鼠标点击（这台机器没有键盘鼠标）。
#
# 用法:
#   mc-input.py key F3
#   mc-input.py click 400 238
#
# 关键点：LWJGL 切全屏时会重建窗口，旧的 854x480 窗口仍然存在于窗口树里
# 但不可见。必须挑宽高与面板一致的（800x480）那个，否则事件发到死窗口上，
# 游戏收不到——之前 F3 没反应就是这个原因。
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
XTST.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int,
                                      ctypes.c_int, ctypes.c_ulong]
XTST.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int,
                                      ctypes.c_ulong]

KEYSYMS = {"F1": 0xFFBE, "F2": 0xFFBF, "F3": 0xFFC0, "F4": 0xFFC1,
           "F5": 0xFFC2, "F8": 0xFFC5, "F11": 0xFFC8, "ESCAPE": 0xFF1B,
           "RETURN": 0xFF0D, "SPACE": 0xFF20}
PANEL_W, PANEL_H = 800, 480


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    mode = sys.argv[1]

    d = X11.XOpenDisplay(b":0")
    if not d:
        print("NO_DISPLAY")
        return 3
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
            if depth < 4:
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

    cands = [(w, n) for w, n in walk(root) if n.startswith("Minecraft")]
    if not cands:
        print("NO_WINDOW")
        return 4

    # 优先挑与面板同尺寸的全屏窗口
    target = None
    for w, n in cands:
        if geom(w) == (PANEL_W, PANEL_H):
            target = w
            break
    if target is None:
        target = min(cands, key=lambda t: geom(t[0])[0] * geom(t[0])[1])[0]

    g = geom(target)
    print("target 0x%x %dx%d" % (target, g[0], g[1]))
    X11.XSetInputFocus(dpy, target, 2, 0)
    X11.XFlush(dpy)
    time.sleep(0.3)

    if mode == "key":
        name = sys.argv[2].upper()
        sym = KEYSYMS.get(name)
        if sym is None:
            print("unknown key", name)
            return 1
        kc = X11.XKeysymToKeycode(dpy, sym)
        if kc == 0:
            print("KEYCODE_LOOKUP_FAILED sym=0x%x（X 键盘映射里没有这个键）" % sym)
            return 5
        print("keycode=%d" % kc)
        # press / release 之间必须留时间：同一批里连发会被 LWJGL 的
        # 事件循环合并成"按了又立刻松"，某些走 tick 轮询的按键会漏掉
        XTST.XTestFakeKeyEvent(dpy, kc, 1, 0)
        X11.XFlush(dpy)
        time.sleep(0.15)
        XTST.XTestFakeKeyEvent(dpy, kc, 0, 0)
        X11.XFlush(dpy)
        time.sleep(0.1)
        print("sent key", name)
    elif mode == "holdkey":
        # 按住 duration 秒再松手：某些界面的调试显示是"按住期间才画"
        name = sys.argv[2].upper()
        dur = float(sys.argv[3]) if len(sys.argv) > 3 else 3.0
        sym = KEYSYMS.get(name)
        if sym is None:
            print("unknown key", name)
            return 1
        kc = X11.XKeysymToKeycode(dpy, sym)
        print("hold %s keycode=%d for %.1fs" % (name, kc, dur))
        XTST.XTestFakeKeyEvent(dpy, kc, 1, 0)
        X11.XFlush(dpy)
        time.sleep(dur)
        XTST.XTestFakeKeyEvent(dpy, kc, 0, 0)
        X11.XFlush(dpy)
        print("released")
    elif mode == "click":
        x, y = int(sys.argv[2]), int(sys.argv[3])
        XTST.XTestFakeMotionEvent(dpy, 0, x, y, 0)
        X11.XFlush(dpy)
        time.sleep(0.25)
        XTST.XTestFakeButtonEvent(dpy, 1, 1, 0)
        X11.XFlush(dpy)
        time.sleep(0.12)
        XTST.XTestFakeButtonEvent(dpy, 1, 0, 0)
        X11.XFlush(dpy)
        print("clicked", x, y)
    else:
        print("unknown mode", mode)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
