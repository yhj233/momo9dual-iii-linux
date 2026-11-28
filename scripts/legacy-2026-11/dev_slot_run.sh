rc-service mce stop 2>&1 | tail -1
sleep 2
rm -f /tmp/slot.log
cat > /tmp/slot.py <<'PYEOF'
import struct, select, signal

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

fd = open(DEV, 'rb', buffering=0)
buf = b''
cur_slot = 0
slots = {}
btn = 0
pend = False
prints = 0
print("TAP 5 TIMES (45s)", flush=True)
while not stop and prints < 25:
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
        if typ == 3:
            if code == 47:
                cur_slot = val
            elif code == 53:
                slots.setdefault(cur_slot, {})['x'] = val
            elif code == 54:
                slots.setdefault(cur_slot, {})['y'] = val
            elif code == 57:
                if val == -1:
                    slots.setdefault(cur_slot, {})['active'] = False
                else:
                    slots.setdefault(cur_slot, {})['active'] = True
                    pend = True
        elif typ == 1 and code == 330:
            btn = val
        elif typ == 0:
            if pend and btn:
                act = [(k, v.get('x'), v.get('y')) for k, v in slots.items() if v.get('active')]
                act.sort()
                line = "DOWN n=%d " % len(act)
                for k, x, y in act:
                    line += "[s%d %s,%s] " % (k, x, y)
                print(line, flush=True)
                prints += 1
                pend = False

print("END", flush=True)
PYEOF
nohup python3 /tmp/slot.py > /tmp/slot.log 2>&1 &
sleep 1
cat /tmp/slot.log
