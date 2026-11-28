import fcntl, struct, os

DEV = '/dev/input/event2'
EVIOCGABS = lambda ax: 0x80184540 + ax
NAMES = {0: 'ABS_X', 1: 'ABS_Y', 0x35: 'ABS_MT_POSITION_X', 0x36: 'ABS_MT_POSITION_Y',
         0x30: 'ABS_MT_TOUCH_MAJOR', 0x37: 'ABS_MT_TRACKING_ID', 0x3a: 'ABS_MT_PRESSURE'}

fd = os.open(DEV, os.O_RDONLY)
print('=== absinfo ===')
for ax, nm in sorted(NAMES.items()):
    try:
        buf = fcntl.ioctl(fd, EVIOCGABS(ax), b'\x00' * 24)
        v, mn, mx, fz, fl, res = struct.unpack('6i', buf)
        if mx or mn:
            print('%-22s min=%d max=%d fuzz=%d flat=%d res=%d' % (nm, mn, mx, fz, fl, res))
    except Exception as e:
        pass

# get device name
EVIOCGNAME = 0x80ff4506
try:
    nm = fcntl.ioctl(fd, EVIOCGNAME, b'\x00' * 256)
    print('name =', nm.split(b'\x00')[0].decode())
except Exception as e:
    print('name err', e)

# read events for 6 seconds, print distinct coords
import select, time
print('=== events (6s) ===')
end = time.time() + 6
raw = b''
n = 0
maxx = maxy = 0
minx = miny = 99999
while time.time() < end and n < 400:
    r, _, _ = select.select([fd], [], [], 0.5)
    if not r:
        continue
    d = os.read(fd, 16 * 32)
    raw += d
    while len(raw) >= 16:
        ev = raw[:16]
        raw = raw[16:]
        s, us, t, c, v = struct.unpack('IIHHi', ev)
        n += 1
        if t == 3 and c == 0x35:
            maxx = max(maxx, v); minx = min(minx, v)
            print('  X=%d' % v)
        elif t == 3 and c == 0x36:
            maxy = max(maxy, v); miny = min(miny, v)
            print('  Y=%d' % v)
print('events=%d  X range=[%d,%d]  Y range=[%d,%d]' % (n, minx, maxx, miny, maxy))
os.close(fd)
