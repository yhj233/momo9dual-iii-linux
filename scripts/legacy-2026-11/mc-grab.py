#!/usr/bin/env python3
# 用 ctypes 调 XGetImage 抓屏幕原始像素，存成裸文件，本地再转 PNG。
#
# 为什么不直接存 PNG：设备内存只剩几 MB，PIL 加载会吃力；
# 裸数据写文件 + 本地转换，设备侧只付出一次 get_image 的拷贝。
import ctypes
import sys

X11 = ctypes.CDLL("libX11.so.6")

X11.XOpenDisplay.restype = ctypes.c_void_p
X11.XOpenDisplay.argtypes = [ctypes.c_char_p]
X11.XDefaultRootWindow.restype = ctypes.c_ulong
X11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X11.XGetImage.restype = ctypes.c_void_p
X11.XGetImage.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int,
                          ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong, ctypes.c_int]
X11.XDisplayWidth.restype = ctypes.c_int
X11.XDisplayWidth.argtypes = [ctypes.c_void_p, ctypes.c_int]
X11.XDisplayHeight.restype = ctypes.c_int
X11.XDisplayHeight.argtypes = [ctypes.c_void_p, ctypes.c_int]


class XImage(ctypes.Structure):
    _fields_ = [("width", ctypes.c_int),
                ("height", ctypes.c_int),
                ("xoffset", ctypes.c_int),
                ("format", ctypes.c_int),
                ("data", ctypes.c_void_p),
                ("byte_order", ctypes.c_int),
                ("bitmap_unit", ctypes.c_int),
                ("bitmap_bit_order", ctypes.c_int),
                ("bitmap_pad", ctypes.c_int),
                ("depth", ctypes.c_int),
                ("bytes_per_line", ctypes.c_int),
                ("bits_per_pixel", ctypes.c_int),
                ("red_mask", ctypes.c_ulong),
                ("green_mask", ctypes.c_ulong),
                ("blue_mask", ctypes.c_ulong),
                ("obdata", ctypes.c_void_p)]


ZPIXMAP = 2
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/grab.raw"
META = OUT + ".meta"

d = X11.XOpenDisplay(b":0")
if not d:
    print("NO_DISPLAY")
    sys.exit(3)
dpy = ctypes.c_void_p(d)

# 按屏幕实际尺寸抓，不要写死 800x480：
# 做过 xrandr 缩放试验后 root 可能不是面板尺寸，写死会 BadMatch
W = X11.XDisplayWidth(dpy, 0)
H = X11.XDisplayHeight(dpy, 0)
p = X11.XGetImage(dpy, X11.XDefaultRootWindow(dpy), 0, 0, W, H, 0xFFFFFFFF, ZPIXMAP)
if not p:
    print("XGetImage_FAILED")
    sys.exit(4)

img = ctypes.cast(p, ctypes.POINTER(XImage)).contents
nbytes = img.bytes_per_line * img.height
buf = ctypes.string_at(img.data, nbytes)
with open(OUT, "wb") as f:
    f.write(buf)
with open(META, "w") as f:
    f.write("%d %d %d %d %d %d\n" % (img.width, img.height, img.bytes_per_line,
                                     img.bits_per_pixel, img.byte_order, img.depth))
print("saved %s %dx%d bpl=%d bpp=%d order=%d depth=%d" %
      (OUT, img.width, img.height, img.bytes_per_line, img.bits_per_pixel,
       img.byte_order, img.depth))
