import ctypes, fcntl, os, time, struct, mmap

# --- GPIO via /dev/mem (A23 sun8i) ---
GPIO_BASE = 0x01C20800
# PA group: CFG at +0x00, DATA at +0x10
# PA dat at GPIO_BASE+0x10
def gpio_pulse(pin):
    try:
        fd = os.open('/dev/mem', os.O_RDWR)
        m = mmap.mmap(fd, 0x1000, offset=GPIO_BASE & ~0xfff)
        off = (GPIO_BASE - (GPIO_BASE & ~0xfff)) + 0x10  # PA DATA
        # read current
        cur = struct.unpack_from('<I', m, off)[0]
        # set pin as output via CFG (pin*4)
        cfg_off = (GPIO_BASE - (GPIO_BASE & ~0xfff)) + 0x00
        cfg = struct.unpack_from('<I', m, cfg_off)[0]
        cfg &= ~(0xf << (pin*4))
        cfg |= (0x1 << (pin*4))  # output
        struct.pack_into('<I', m, cfg_off, cfg)
        # pulse low then high
        struct.pack_into('<I', m, off, cur & ~(1<<pin)); time.sleep(0.02)
        struct.pack_into('<I', m, off, cur | (1<<pin)); time.sleep(0.05)
        m.close(); os.close(fd)
        return True
    except Exception as e:
        return False

print('=== /dev/mem GPIO pulse ===')
for pin in [3, 6, 7, 11, 12]:
    ok = gpio_pulse(pin)
    print('  PA%d: %s' % (pin, 'OK' if ok else 'FAIL'))

time.sleep(0.2)

# --- I2C scan ---
class D(ctypes.Union):
    _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('blk',ctypes.c_uint8*64)]
class I(ctypes.Structure):
    _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('sz',ctypes.c_int),('dat',ctypes.c_void_p)]

def rdbyte(fd,reg):
    d=D(); io=I(1,reg,1,ctypes.addressof(d))
    try:
        fcntl.ioctl(fd,0x720,io); return d.b
    except: return None

print('=== I2C scan after reset (all addrs) ===')
for bus in [0,1]:
    if not os.path.exists('/dev/i2c-%d'%bus): continue
    found=[]
    for addr in range(0x08,0x78):
        fd=os.open('/dev/i2c-%d'%bus,os.O_RDWR)
        try:
            fcntl.ioctl(fd,0x703,addr)
            d=D(); io=I(1,0,1,ctypes.addressof(d))
            fcntl.ioctl(fd,0x720,io)
            vals=[rdbyte(fd,r) for r in range(0,4)]
            found.append((addr,vals))
        except: pass
        finally: os.close(fd)
    print('  i2c-%d:'%bus)
    for addr,vals in found:
        print('    0x%02x: %s' % (addr, [hex(v) if v is not None else 'E' for v in vals]))
