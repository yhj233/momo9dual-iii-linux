import struct, time, select, signal

DEV = '/dev/input/event2'
FMT = '<llHHi'
SZ = struct.calcsize(FMT)
DUR = 50

stop = False


def on_alarm(signum, frame):
    global stop
    stop = True


signal.signal(signal.SIGALRM, on_alarm)
signal.alarm(DUR)

fd = open(DEV, 'rb', buffering=0)
x = y = 0
cur = None
pts = []
buf = b''
print("TAP: CENTER -> TOP-LEFT -> BOTTOM-RIGHT", flush=True)
while not stop:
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
        elif typ == 3 and code == 54:
            y = val
        elif typ == 1 and code == 330:
            if val == 1:
                cur = [x, y]
            else:
                if cur:
                    pts.append((cur[0], cur[1]))
                    print("TAP%d = (%d, %d)" % (len(pts), cur[0], cur[1]), flush=True)
                cur = None

print("COUNT=%d" % len(pts), flush=True)
print("DONE", flush=True)
