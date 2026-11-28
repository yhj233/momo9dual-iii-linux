import struct, os, time, select

fd = os.open('/dev/input/event2', os.O_RDONLY)
end = time.time() + 100
x = y = None
mnx = mny = 99999
mxx = mxy = -1
pts = []
raw = b''

while time.time() < end:
    r, _, _ = select.select([fd], [], [], 0.5)
    if not r:
        continue
    d = os.read(fd, 16 * 64)
    raw += d
    while len(raw) >= 16:
        ev = raw[:16]
        raw = raw[16:]
        s, us, t, c, v = struct.unpack('IIHHi', ev)
        if t == 3 and c == 0x35:
            x = v
        elif t == 3 and c == 0x36:
            y = v
        elif t == 1 and c == 0x14a and v == 1:
            if x is not None and y is not None:
                pts.append((x, y))
                if x < mnx: mnx = x
                if x > mxx: mxx = x
                if y < mny: mny = y
                if y > mxy: mxy = y

try:
    canny = sorted(set(p[0] for p in pts))
    canyon = sorted(set(p[1] for p in pts))
except Exception:
    canny = canyon = []

print('=== TSCAP RESULT ===')
print('POINTS %d' % len(pts))
for p in pts[:60]:
    print('T %d %d' % p)
print('XRANGE %d %d' % (mnx, mxx))
print('YRANGE %d %d' % (mny, mxy))
print('XUNIQ %d' % len(canny))
print('YUNIQ %d' % len(canyon))
if canny:
    print('XMIN5', canny[:5])
    print('XMAX5', canny[-5:])
if canyon:
    print('YMIN5', canyon[:5])
    print('YMAX5', canyon[-5:])
os.close(fd)
