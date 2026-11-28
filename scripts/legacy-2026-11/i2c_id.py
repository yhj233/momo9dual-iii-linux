import ctypes, fcntl, os
class D(ctypes.Union):
    _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('blk',ctypes.c_uint8*64)]
class I(ctypes.Structure):
    _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('sz',ctypes.c_int),('dat',ctypes.c_void_p)]

def rdbyte(fd, reg):
    d=D()
    io=I(1,reg,1,ctypes.addressof(d))  # SMBUS_BYTE read from reg
    try:
        fcntl.ioctl(fd,0x720,io)
        return d.b
    except Exception as e:
        return None

def rdblock(fd, reg, n):
    d=D()
    # SMBUS_I2C_BLOCK: size=5, block[0]=len, block[1..]=data
    d.blk[0]=n
    io=I(1,reg,5,ctypes.addressof(d))
    try:
        fcntl.ioctl(fd,0x720,io)
        return bytes(d.blk[1:1+n])
    except Exception as e:
        return None

fd=os.open('/dev/i2c-1',os.O_RDWR)
fcntl.ioctl(fd,0x703,0x19)
print('=== read bytes 0x00-0x10 ===')
for reg in range(0x00,0x11):
    print('  0x%02x = 0x%02x' % (reg, rdbyte(fd,reg) or 0))
print('=== Goodix ID @0x8140 ===')
# Goodix uses 16-bit register, need byte writes
def wrbyte(fd,reg,val):
    d=D(); d.b=val
    io=I(0,reg,1,ctypes.addressof(d))
    try: fcntl.ioctl(fd,0x720,io); return True
    except: return False
# try read 4 bytes from 0x8140 via block (may not work for 16bit)
print('=== FT5x06 vendor id reg 0xA3,0xA6,0xA8 ===')
for reg in [0xA3,0xA6,0xA7,0xA8]:
    print('  0x%02x = 0x%02x' % (reg, rdbyte(fd,reg) or 0))
os.close(fd)
