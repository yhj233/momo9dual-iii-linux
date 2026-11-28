import ctypes, fcntl, os, time
class D(ctypes.Union):
    _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('blk',ctypes.c_uint8*64)]
class I(ctypes.Structure):
    _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('sz',ctypes.c_int),('dat',ctypes.c_void_p)]

def rdbyte(fd,reg):
    d=D(); io=I(1,reg,1,ctypes.addressof(d))
    try:
        fcntl.ioctl(fd,0x720,io); return d.b
    except: return None

def probe(addr):
    fd=os.open('/dev/i2c-1',os.O_RDWR)
    try:
        fcntl.ioctl(fd,0x703,addr)
        d=D(); io=I(1,0,1,ctypes.addressof(d))
        fcntl.ioctl(fd,0x720,io)
        return fd
    except:
        os.close(fd); return None

print('=== GPIO chips ===')
for g in os.listdir('/sys/class/gpio'):
    if g.startswith('gpiochip'):
        try:
            base=open('/sys/class/gpio/%s/base'%g).read().strip()
            ngpio=open('/sys/class/gpio/%s/ngpio'%g).read().strip()
            print('  %s base=%s ngpio=%s' % (g,base,ngpio))
        except: pass

# 尝试复位触摸芯片：导出几个候选 GPIO 拉低再拉高
# A23: PA3=3, PA6=6, PH7=(7*32+7)=231 等
candidates = [3, 6, 231, 224, 225]
print('=== try GPIO reset pulse ===')
for gpio in candidates:
    try:
        if not os.path.exists('/sys/class/gpio/gpio%d'%gpio):
            open('/sys/class/gpio/export','w').write(str(gpio))
            time.sleep(0.05)
        gp='/sys/class/gpio/gpio%d'%gpio
        if os.path.exists(gp):
            open(gp+'/direction','w').write('out')
            open(gp+'/value','w').write('0'); time.sleep(0.02)
            open(gp+'/value','w').write('1'); time.sleep(0.05)
            print('  gpio%d pulsed' % gpio)
    except Exception as e:
        pass

time.sleep(0.2)
print('=== I2C1 detailed probe after reset ===')
for addr in [0x19,0x14,0x5d,0x38,0x3a,0x40,0x41,0x48,0x4a,0x2c]:
    fd = probe(addr)
    if fd:
        vals = [rdbyte(fd,r) for r in range(0,8)]
        nz = [v for v in vals if v not in (0,None)]
        print('  0x%02x: ACK values=%s %s' % (addr, [hex(v) if v is not None else 'ERR' for v in vals], 'NONZERO' if nz else 'all-zero'))
        os.close(fd)
    else:
        print('  0x%02x: no ACK' % addr)
