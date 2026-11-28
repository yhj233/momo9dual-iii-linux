import sys
from PIL import Image

W, H = 800, 480
BPL = 3200

for src, dst in [("g1.raw", "shot-mc1.png"), ("g2.raw", "shot-mc2.png")]:
    with open(src, "rb") as f:
        data = f.read()
    img = Image.frombytes("RGB", (W, H), data[:BPL * H], "raw", "BGRX")
    img.save(dst)
    print("saved", dst, img.size)
