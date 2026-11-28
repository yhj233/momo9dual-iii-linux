import ctypes, fcntl, os, time, struct, mmap

GPIO_BASE = 0x01C20800
PORT_OFF = {'A':0x00,'B':0x24,'C':0x48,'D':0x6c,'E':0x90,'F':0xb4,'G':0xd8,'H':0xfc,'I':0x120}
def gpio_op(bank, pin, action):
    try:
        fd=os.open('/dev/mem',os.O_RDWR)
        base=GPIO_BASE & ~0xfff
        voff=(GPIO_BASE-base)+PORT_OFF[bank]
        doff=voff+0x10
        m=mmap.mmap(fd,0x2000,offset=base)
        cfg=struct.unpack_from('<I',m,voff)[0]
        if action=='out':
            cfg &= ~(0xf<<(pin*4)); cfg |= (1<<(pin*4))
            struct.pack_into('<I',m,voff,cfg)
        cur=struct.unpack_from('<I',m,doff)[0]
        if action=='low': struct.pack_into('<I',m,doff,cur & ~(1<<pin))
        elif action=='high': struct.pack_into('<I',m,doff,cur | (1<<pin))
        elif action=='in':
            cfg &= ~(0xf<<(pin*4)); struct.pack_into('<I',m,voff,cfg)
        m.close(); os.close(fd); return True
    except Exception as e:
        return False

class D(ctypes.Union):
    _fields_=[('b',ctypes.c_uint8),('w',ctypes.c_uint16),('blk',ctypes.c_uint8*64)]
class I(ctypes.Structure):
    _fields_=[('rw',ctypes.c_uint8),('cmd',ctypes.c_uint8),('sz',ctypes.c_int),('dat',ctypes.c_void_p)]
def rdbyte(fd,reg):
    d=D(); io=I(1,reg,1,ctypes.addressof(d))
    try: fcntl.ioctl(fd,0x720,io); return d.b
    except: return None
def scan():
    r=[]
    for addr in range(0x08,0x78):
        fd=os.open('/dev/i2c-1',os.O_RDWR)
        try:
            fcntl.ioctl(fd,0x703,addr)
            d=D(); io=I(1,0,1,ctypes.addressof(d)); fcntl.ioctl(fd,0x720,io)
            vals=[rdbyte(fd,x) for x in range(0,4)]
            if any(v not in (0,None) for v in vals) or addr in [0x40,0x5d,0x14]:
                r.append((addr,vals))
        except: pass
        finally: os.close(fd)
    return r

print('before reset:', [(hex(a),[hex(v) if v is not None else 'E' for v in vs]) for a,vs in scan()])
# 尝试不同 RESET 引脚，长复位 200ms
for bank,pin in [('A',6),('A',3),('A',7),('H',7),('A',2)]:
    gpio_op(bank,pin,'out'); gpio_op(bank,pin,'low'); time.sleep(0.25)
    gpio_op(bank,pin,'high'); time.sleep(0.3)
    r=scan()
    print('%s%d long-reset:'%(bank,pin), [(hex(a),[hex(v) if v is not None else 'E' for v in vs]) for a,vs in r])
