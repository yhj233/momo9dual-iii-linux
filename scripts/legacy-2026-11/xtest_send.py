#!/usr/bin/python3
"""Send keystrokes through XWayland's XTEST extension to Mir's focused client."""
import ctypes
import sys
import time

x11 = ctypes.CDLL("libX11.so.6")
xtst = ctypes.CDLL("libXtst.so.6")

x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XFlush.argtypes = [ctypes.c_void_p]
x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
xtst.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]

d = x11.XOpenDisplay(b":99")
print("display:", d)
if not d:
    sys.exit(1)

# X keycodes on this layout: a=38 v=55 b=56 Return=36 space=65 BackSpace=22
for kc in [38, 55, 56, 65, 22, 36]:
    xtst.XTestFakeKeyEvent(d, kc, 1, 0)
    xtst.XTestFakeKeyEvent(d, kc, 0, 0)
    x11.XFlush(d)
    time.sleep(0.05)
print("sent test keys")
x11.XCloseDisplay(d)
