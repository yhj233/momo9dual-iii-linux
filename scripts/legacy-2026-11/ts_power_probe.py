import os, mmap, struct, fcntl, ctypes, time

PIO = 0x01C20800
BANK = 0x24
# PH bank base
PH = 0xFC

fdm = os.open('/dev/mem', os.O_RDWR | os.O_SYNC)
PAGE = 0x1000
base = PIO & ~(PAGE - 1)
off = PIO - base
m = mmap.mmap(fdm, PAGE * 2, mmap.MAP_SHARED, mmap.PROT_READ | mmap.PROT_WRITE, offset=base)

def rd(a):
    return struct.unpack('<I', m[off + a: off + a + 4])[0]

def wr(a, v):
    m[off + a: off + a + 4] = struct.pack('<I', v & 0xFFFFFFFF)

def bankcfg(n):
    return n * BANK

def gpio_cfg(n, pin):
    return bankcfg(n) + (pin // 8) * 4

def gpio_data(n):
    return bankcfg(n) + 0x10

def gpio_pull(n):
    return bankcfg(n) + 0x1C

print('=== PIO snapshot (bank cfg regs) ===')
for name, n in [('PA', 0), ('PB', 1), ('PC', 2), ('PD', 3), ('PE', 4), ('PF', 5), ('PG', 6), ('PH', 7)]:
    print('%s cfg0=0x%08x cfg1=0x%08x data=0x%08x pull0=0x%08x' % (
        name, rd(gpio_cfg(n, 0)), rd(gpio_cfg(n, 8)), rd(gpio_data(n)), rd(gpio_pull(n))))

def get_mode(n, pin):
    v = rd(gpio_cfg(n, pin))
    return (v >> ((pin % 8) * 4)) & 0xF

def set_mode(n, pin, mode):
    a = gpio_cfg(n, pin)
    v = rd(a)
    sh = (pin % 8) * 4
    v = (v & ~(0xF << sh)) | ((mode & 0xF) << sh)
    wr(a, v)

print('=== key pins current mode ===')
for nm, n, p in [('PA3', 0, 3), ('PB5', 1, 5), ('PH1', 7, 1), ('PH2', 7, 2), ('PH3', 7, 3)]:
    print('%s mode=%d (0=in,1=out,2/3=alt)' % (nm, get_mode(n, p)))

# ---- power on touch: PH1 as output, drive high ----
print('=== drive PH1 high (touch power) ===')
set_mode(7, 1, 1)         # PH1 = output
time.sleep(0.05)
d = rd(gpio_data(7))
wr(gpio_data(7), d | (1 << 1))
print('PH1 cfg0=0x%08x data=0x%08x' % (rd(gpio_cfg(7, 0)), rd(gpio_data(7))))
time.sleep(0.30)

# ---- i2c scan ----
I2C_SLAVE = 0x0703
I2C_RDWR = 0x0707

class i2c_msg(ctypes.Structure):
    _fields_ = [('addr', ctypes.c_uint16), ('flags', ctypes.c_uint16),
                ('len', ctypes.c_uint16), ('buf', ctypes.c_void_p)]

class i2c_rdwr_ioctl_data(ctypes.Structure):
    _fields_ = [('msgs', ctypes.POINTER(i2c_msg)), ('nmsgs', ctypes.c_uint32)]

def probe(fd, addr):
    """Write 0 bytes (SMBus quick) then read 1 byte to test ACK"""
    buf = ctypes.create_string_buffer(1)
    msgs = (i2c_msg * 1)()
    msgs[0].addr = addr
    msgs[0].flags = 1  # I2C_M_RD
    msgs[0].len = 1
    msgs[0].buf = ctypes.cast(buf, ctypes.c_void_p)
    d = i2c_rdwr_ioctl_data(ctypes.cast(msgs, ctypes.POINTER(i2c_msg)), 1)
    try:
        fcntl.ioctl(fd, I2C_RDWR, d)
        return buf.raw[0]
    except OSError:
        return None

for busname in ['/dev/i2c-0', '/dev/i2c-1']:
    try:
        fdi = os.open(busname, os.O_RDWR)
    except Exception as e:
        print('%s open fail %s' % (busname, e))
        continue
    found = []
    for a in range(0x08, 0x78):
        v = probe(fdi, a)
        if v is not None:
            found.append((a, v))
    print('%s found: %s' % (busname, ', '.join('0x%02x=0x%02x' % (a, v) for a, v in found) or 'NONE'))
    os.close(fdi)

print('=== done ===')
