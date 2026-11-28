import struct, time, select, signal

DEV = '/dev/input/event2'
FMT = '<llHHi'
SZ = struct.calcsize(FMT)
DUR = 45

stop = False


def on_alarm(signum, frame):
    global stop
    stop = True


signal.signal(signal.SIGALRM, on_alarm)
signal.alarm(DUR)

fd = open(DEV, 'rb')
minx = miny = 99999
maxx = maxy = -1
buf = b''
n = 0
last = time.time()
print("START: swipe along the 4 edges now", flush=True)
while not stop:
    r, _, _ = select.select([fd], [], [], 0.2)
    if not r:
        if time.time() - last > 3:
            print("LIVE X %d..%d  Y %d..%d  n=%d" % (minx, maxx, miny, maxy, n), flush=True)
            last = time.time()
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
            if val < minx: minx = val
            if val > maxx: maxx = val
            n += 1
        elif typ == 3 and code == 54:
            if val < miny: miny = val
            if val > maxy: maxy = val
            n += 1

print("FINAL EVENTS=%d" % n, flush=True)
print("XRAW %d..%d   YRAW %d..%d" % (minx, maxx, miny, maxy), flush=True)
print("DONE", flush=True)
