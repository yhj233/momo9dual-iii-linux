import struct, time, select

DEV = '/dev/input/event2'
FMT = '<llHHi'
SZ = struct.calcsize(FMT)
DUR = 50

fd = open(DEV, 'rb')
minx = miny = 99999
maxx = maxy = -1
x = y = 0
buf = b''
n = 0
t0 = time.time()
print("READY: swipe edge-to-edge (58s)", flush=True)
while time.time() - t0 < DUR:
    r, _, _ = select.select([fd], [], [], 0.2)
    if not r:
        continue
    chunk = fd.read(SZ * 64)
    if not chunk:
        continue
    buf += chunk
    while len(buf) >= SZ:
        ev = buf[:SZ]
        buf = buf[SZ:]
        s, us, typ, code, val = struct.unpack(FMT, ev)
        if typ == 3 and code == 53:
            x = val
            if val < minx: minx = val
            if val > maxx: maxx = val
            n += 1
        elif typ == 3 and code == 54:
            y = val
            if val < miny: miny = val
            if val > maxy: maxy = val
            n += 1

print("EVENTS=%d" % n, flush=True)
print("XRAW %d..%d   YRAW %d..%d" % (minx, maxx, miny, maxy), flush=True)
print("DONE", flush=True)
