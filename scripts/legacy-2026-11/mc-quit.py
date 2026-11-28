#!/usr/bin/env python3
# 用 ctypes 直接调 libX11，给 MC 窗口发 WM_DELETE_WINDOW。
#
# 等价于"点窗口右上角的关闭"，LWJGL 会置 isCloseRequested()，
# MC 主循环随后走 shutdown()：保存世界 -> 正常退出。
# 这台机器没有窗口管理器，平时没人发这条消息，所以只能靠电源键硬杀。
#
# 不依赖 python3-xlib（设备上没装，apt 源又慢），全部用 ctypes。
import ctypes
import os
import sys
import time

X11 = ctypes.CDLL("libX11.so.6")

X11.XOpenDisplay.restype = ctypes.c_void_p
X11.XOpenDisplay.argtypes = [ctypes.c_char_p]
X11.XDefaultRootWindow.restype = ctypes.c_ulong
X11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X11.XInternAtom.restype = ctypes.c_ulong
X11.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
X11.XQueryTree.argtypes = [ctypes.c_void_p, ctypes.c_ulong,
                           ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_ulong),
                           ctypes.POINTER(ctypes.POINTER(ctypes.c_ulong)),
                           ctypes.POINTER(ctypes.c_uint)]
X11.XFetchName.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_char_p)]
X11.XGetGeometry.argtypes = [ctypes.c_void_p, ctypes.c_ulong,
                             ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_int),
                             ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_uint),
                             ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint),
                             ctypes.POINTER(ctypes.c_uint)]
X11.XFlush.argtypes = [ctypes.c_void_p]
X11.XSendEvent.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int,
                           ctypes.c_long, ctypes.c_void_p]


class ClientMessageData(ctypes.Union):
    _fields_ = [("b", ctypes.c_char * 20),
                ("s", ctypes.c_short * 10),
                ("l", ctypes.c_long * 5)]


class XClientMessageEvent(ctypes.Structure):
    _fields_ = [("type", ctypes.c_int),
                ("serial", ctypes.c_ulong),
                ("send_event", ctypes.c_int),
                ("display", ctypes.c_void_p),
                ("window", ctypes.c_ulong),
                ("message_type", ctypes.c_ulong),
                ("format", ctypes.c_int),
                ("data", ClientMessageData)]


CLIENT_MESSAGE = 33
TIMEOUT = 60


def java_alive():
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open("/proc/%s/comm" % pid) as f:
                if f.read().strip() == "java":
                    return True
        except Exception:
            pass
    return False


def main():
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

    cands = []
    for w, n in walk(root):
        if n.startswith("Minecraft"):
            cands.append((w, n, geom(w)))
    if not cands:
        print("NO_WINDOW")
        return 4

    for w, n, g in cands:
        print("candidate 0x%x %s %dx%d" % (w, n, g[0], g[1]))
    target = max(cands, key=lambda t: t[2][0] * t[2][1])[0]

    wm_protocols = X11.XInternAtom(dpy, b"WM_PROTOCOLS", 0)
    wm_delete = X11.XInternAtom(dpy, b"WM_DELETE_WINDOW", 0)
    print("WM_PROTOCOLS=%d WM_DELETE_WINDOW=%d" % (wm_protocols, wm_delete))

    ev = XClientMessageEvent()
    ev.type = CLIENT_MESSAGE
    ev.serial = 0
    ev.send_event = 1
    ev.display = dpy
    ev.window = target
    ev.message_type = wm_protocols
    ev.format = 32
    ev.data.l[0] = wm_delete
    ev.data.l[1] = 0

    ok = X11.XSendEvent(dpy, target, 0, 0, ctypes.byref(ev))
    X11.XFlush(dpy)
    print("XSendEvent rc=%d" % ok)

    deadline = time.time() + TIMEOUT
    while time.time() < deadline:
        if not java_alive():
            print("OK: java 已退出（走的是正常存档流程）")
            return 0
        time.sleep(1)
    print("TIMEOUT: %ds 内没退出" % TIMEOUT)
    return 2


if __name__ == "__main__":
    sys.exit(main())
