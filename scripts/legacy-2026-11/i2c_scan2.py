import ctypes, fcntl, os
class D(ctypes.Union):
    _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('blk',ctypes.c_uint8*34)]
class I(ctypes.Structure):
    _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('sz',ctypes.c_int),('dat',ctypes.c_void_p)]
def p(bus,addr):
    fd=os.open('/dev/i2c-%d'%bus,os.O_RDWR)
    try:
        fcntl.ioctl(fd,0x703,addr)
        d=D(); io=I(1,0,1,ctypes.addressof(d))
        fcntl.ioctl(fd,0x720,io)
        return True
    except:
        return False
    finally:
        os.close(fd)
for bus in (0,1):
    if not os.path.exists('/dev/i2c-%d'%bus): continue
    f=['0x%02x'%a for a in range(3,120) if p(bus,a)]
    print('i2c-%d:'%bus, ' '.join(f) if f else '(none)')
