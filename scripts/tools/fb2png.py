import sys
from PIL import Image

src, dst, mode = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else 'BGRA')
W, H = 800, 480
raw = open(src, 'rb').read(W * H * 4)
im = Image.frombytes('RGBA', (W, H), raw, 'raw', mode)
im = im.convert('RGB')
im.save(dst)
print('ok', dst)
