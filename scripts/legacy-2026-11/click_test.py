#!/usr/bin/python3
"""Click wvkbd on-screen keys via XTEST pointer (forwarded by Xwayland to Mir)."""
import ctypes
import time

x11 = ctypes.CDLL("libX11.so.6")
xtst = ctypes.CDLL("libXtst.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XFlush.argtypes = [ctypes.c_void_p]
x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
xtst.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int,
                                       ctypes.c_int, ctypes.c_ulong]
xtst.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int,
                                       ctypes.c_ulong]

d = x11.XOpenDisplay(b":99")
print("display:", d, flush=True)
if not d:
    raise SystemExit(1)


def click(x, y):
    xtst.XTestFakeMotionEvent(d, -1, x, y, 0)
    x11.XFlush(d)
    time.sleep(0.2)
    xtst.XTestFakeButtonEvent(d, 1, 1, 0)
    x11.XFlush(d)
    time.sleep(0.1)
    xtst.XTestFakeButtonEvent(d, 1, 0, 0)
    x11.XFlush(d)
    time.sleep(0.3)


# wvkbd at 800x120 bottom of 800x480 screen => y from 360 to 480
# first row keys y~=378: q at x~150, w at x~230, e at x~310
# From debug: row1 key centers for 800 wide: q~91,w~151,e~212... wait those were 640
# For 800x120 the debug showed keys at 61px wide starting 0: Esc 0-61,q 61-121,w 121-182,e 182-242
# Screen 800x480, keyboard 120 tall at bottom => top y=360, row1 center y~=378
for (x, y, label) in [(91, 378, "q"), (151, 378, "w"), (212, 378, "e")]:
    print("clicking", label, x, y, flush=True)
    click(x, y)

x11.XCloseDisplay(d)
print("done", flush=True)
