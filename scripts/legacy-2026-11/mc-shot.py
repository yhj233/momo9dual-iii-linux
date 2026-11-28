#!/usr/bin/env python3
# 从 X11 抓一张当前屏幕（root window），存成 PNG。
#
# 为什么不用 /dev/fb0：KMS 直连渲染不经过帧缓冲，dd 出来是黑的。
# 但 Xorg 在跑的时候，整个屏幕内容都能通过 XGetImage 拿到。
import sys

from PIL import Image
from Xlib import X, display

DISP = ":0"
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/mc-shot.png"


def main():
    d = display.Display(DISP)
    root = d.screen().root
    geo = root.get_geometry()
    w, h = geo.width, geo.height
    raw = root.get_image(0, 0, w, h, X.ZPixmap, 0xFFFFFFFF)
    data = raw.data
    if isinstance(data, str):
        data = data.encode("latin1")
    img = Image.frombytes("RGB", (w, h), data, "raw", "BGRX")
    img.save(OUT)
    print("saved %s %dx%d" % (OUT, w, h))


if __name__ == "__main__":
    main()
