import ctypes, ctypes.util, sys

x11 = ctypes.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]

d = x11.XOpenDisplay(b":0")
if not d:
    print("cannot open display")
    sys.exit(1)

x11.XDefaultRootWindow.restype = ctypes.c_ulong
x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
root = x11.XDefaultRootWindow(ctypes.c_void_p(d))

ERRH = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
errors = []
def handler(dpy, ev):
    # XErrorEvent: type, display, resourceid, serial, error_code, request_code, minor_code
    code = ctypes.cast(ev, ctypes.POINTER(ctypes.c_ubyte))[8]
    req = ctypes.cast(ev, ctypes.POINTER(ctypes.c_ubyte))[9]
    minor = ctypes.cast(ev, ctypes.POINTER(ctypes.c_ubyte))[10]
    errors.append((code, req, minor))
    return 0
cb = ERRH(handler)
x11.XSetErrorHandler(cb)

x11.XCreatePixmap.restype = ctypes.c_ulong
x11.XCreatePixmap.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]

for depth in (1, 24, 32):
    errors.clear()
    pix = x11.XCreatePixmap(ctypes.c_void_p(d), root, 1, 1, depth)
    x11.XSync(ctypes.c_void_p(d), 0)
    print("XCreatePixmap depth=%d -> id=0x%x errors=%s" % (depth, pix, errors or "none"))

# 再试一次 1x1 depth=1 的 bitmap（XCreateBitmapFromData 内部就是建 depth-1 pixmap）
x11.XCreateBitmapFromData.restype = ctypes.c_ulong
x11.XCreateBitmapFromData.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_char_p, ctypes.c_uint, ctypes.c_uint]
errors.clear()
bm = x11.XCreateBitmapFromData(ctypes.c_void_p(d), root, b"\x00", 1, 1)
x11.XSync(ctypes.c_void_p(d), 0)
print("XCreateBitmapFromData 1x1 -> id=0x%x errors=%s" % (bm, errors or "none"))

# 打印屏幕的默认深度与位深
x11.XDefaultDepth.restype = ctypes.c_int
x11.XDefaultDepth.argtypes = [ctypes.c_void_p, ctypes.c_int]
print("XDefaultDepth:", x11.XDefaultDepth(ctypes.c_void_p(d), 0))
