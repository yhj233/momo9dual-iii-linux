from PIL import Image, ImageDraw

S = 256
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)

# 简易等距草方块：顶面亮绿，左侧深一点，右侧最深
cx, cy = 128, 96
w, h = 84, 46          # 顶面半宽/半高
top = [(cx, cy - h), (cx + w, cy), (cx, cy + h), (cx - w, cy)]
left = [(cx - w, cy), (cx, cy + h), (cx, cy + h + 96), (cx - w, cy + 84)]
right = [(cx + w, cy), (cx, cy + h), (cx, cy + h + 96), (cx + w, cy + 84)]

d.polygon(top, fill=(122, 176, 70, 255))
d.polygon(left, fill=(96, 74, 46, 255))
d.polygon(right, fill=(74, 56, 34, 255))

# 顶部草皮往下垂一点
d.polygon([(cx - w, cy), (cx, cy + h), (cx, cy + h + 18), (cx - w, cy + 16)], fill=(104, 152, 58, 255))
d.polygon([(cx + w, cy), (cx, cy + h), (cx, cy + h + 18), (cx + w, cy + 16)], fill=(84, 128, 48, 255))

# 像素化噪点
import random
random.seed(7)
for _ in range(600):
    x = random.randint(0, S - 1)
    y = random.randint(0, S - 1)
    px = im.getpixel((x, y))
    if px[3] == 0:
        continue
    k = random.randint(-14, 14)
    im.putpixel((x, y), (max(0, min(255, px[0] + k)), max(0, min(255, px[1] + k)),
                         max(0, min(255, px[2] + k)), 255))

im.save("mc-icon.png")
print("ok")
