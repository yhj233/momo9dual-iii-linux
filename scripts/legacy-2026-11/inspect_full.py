import lzma, re, struct

f = 'C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/maemo-leste-1.0-armhf-sunxi-20230122.img.xz'
print('Decompressing full image (this may take a while)...')
with lzma.open(f, 'rb') as fh:
    # boot partition starts at 1MB, read first 130MB
    fh.read(0x100000)
    boot = fh.read(128 * 1024 * 1024)
print('boot partition read:', len(bytes(boot)))
boot = bytes(boot)

# ext4 superblock
sb = boot[1024:2048]
magic = struct.unpack('<H', sb[0x38:0x3a])[0]
log_bs = struct.unpack('<I', sb[24:28])[0]
bs = 1024 << log_bs
bpg = struct.unpack('<I', sb[32:36])[0]
ipg = struct.unpack('<I', sb[40:44])[0]
isize = struct.unpack('<H', sb[88:90])[0] or 128
first = struct.unpack('<I', sb[20:24])[0]
print('ext magic=0x%04x bs=%d isize=%d' % (magic, bs, isize))

gdt = boot[(first+1)*bs:(first+1)*bs+bs]

def read_inode(num):
    idx = num-1; grp = idx//ipg; off = idx%ipg
    gd = gdt[grp*32:grp*32+32]
    itbl = struct.unpack('<I', gd[8:12])[0]
    pos = itbl*bs + off*isize
    return boot[pos:pos+isize]

def inode_blocks(inode):
    flags = struct.unpack('<I', inode[32:36])[0]
    ib = inode[40:100]; blocks=[]
    if flags & 0x80000:
        eh_magic, entries, eh_max, depth, gen = struct.unpack('<HHHHI', ib[0:12])
        pos=12
        for _ in range(entries):
            ee_block, ee_len, hi, lo = struct.unpack('<IHHII', ib[pos:pos+12])
            start = lo | (hi<<32)
            for k in range(ee_len): blocks.append(start+k)
            pos+=12
    else:
        for i in range(12):
            b=struct.unpack('<I', ib[i*4:i*4+4])[0]
            if b: blocks.append(b)
    return blocks

def listdir(num):
    inode = read_inode(num); out=[]
    for b in inode_blocks(inode):
        data = boot[b*bs:(b+1)*bs]; pos=0
        while pos+8 <= len(data):
            ino, reclen, namelen, ftype = struct.unpack('<IHBB', data[pos:pos+8])
            if reclen<8: break
            nm = data[pos+8:pos+8+namelen].decode('utf-8','ignore')
            if ino and nm not in ('.','..'): out.append((nm,ino,ftype))
            pos+=reclen
    return out

def walk(num, path='', depth=0, maxd=4):
    for nm, ino, ft in listdir(num):
        full=path+'/'+nm
        print('  '*depth+nm+('/' if ft==2 else ''))
        if ft==2 and depth<maxd: walk(ino, full, depth+1, maxd)

print('=== boot 分区文件树 ===')
walk(2)

print('\n=== 搜 dtb magic (0xd00dfeed) ===')
poses=[m.start() for m in re.finditer(b'\xd0\x0d\xfe\xed', boot)]
print('dtb count:', len(poses))
print('=== 搜 a23/q8 相关字符串 ===')
for kw in [b'sun8i-a23', b'q8h', b'.dtb', b'zImage']:
    p=[m.start() for m in re.finditer(re.escape(kw), boot, re.I)]
    print(kw.decode(), len(p), p[:10])
