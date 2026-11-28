import lzma, struct, sys

f = 'C:/Users/USER/AppData/Local/Temp/mseg_maemo/seg0000'
img = lzma.LZMADecompressor().decompress(open(f, 'rb').read())
BASE = 0x100000  # boot partition offset
part = img[BASE:]

# Superblock @ 1024
sb = part[1024:2048]
s_log_block_size = struct.unpack('<I', sb[24:28])[0]
block_size = 1024 << s_log_block_size
s_blocks_per_group = struct.unpack('<I', sb[32:36])[0]
s_inodes_per_group = struct.unpack('<I', sb[40:44])[0]
s_inodes_count = struct.unpack('<I', sb[0:4])[0]
s_first_data_block = struct.unpack('<I', sb[20:24])[0]
s_inode_size = struct.unpack('<H', sb[88:90])[0] or 128
print('block_size=%d blocks_per_group=%d inodes_per_group=%d inode_size=%d first_data_block=%d'
      % (block_size, s_blocks_per_group, s_inodes_per_group, s_inode_size, s_first_data_block))

def read_block(n):
    return part[n * block_size:(n + 1) * block_size]

# Group descriptor table starts at block (first_data_block + 1)
gdt_block = s_first_data_block + 1
gdt = read_block(gdt_block)
bg_inode_table = struct.unpack('<I', gdt[8:12])[0]
print('inode_table block =', bg_inode_table)

def read_inode(num):
    # num is 1-based
    idx = num - 1
    grp = idx // s_inodes_per_group
    off_in_grp = idx % s_inodes_per_group
    # group desc for grp
    gd = gdt[grp * 32:grp * 32 + 32]
    itbl = struct.unpack('<I', gd[8:12])[0]
    byte_off = itbl * block_size + off_in_grp * s_inode_size
    return part[byte_off:byte_off + s_inode_size]

def inode_blocks(inode):
    """Return list of data block numbers from inode i_block (extents or direct)."""
    flags = struct.unpack('<I', inode[32:36])[0]
    ib = inode[40:100]
    blocks = []
    if flags & 0x80000:  # EXT4_EXTENTS_FL
        # extent header
        eh_magic, eh_entries, eh_max, eh_depth, eh_gen = struct.unpack('<HHHHI', ib[0:12])
        # parse first-level extents (depth 0 assumed for typical small dirs)
        pos = 12
        for _ in range(eh_entries):
            ext = ib[pos:pos + 12]
            ee_block, ee_len, ee_start_hi, ee_start_lo = struct.unpack('<IHHII', ext)
            start = ee_start_lo | (ee_start_hi << 32)
            for k in range(ee_len):
                blocks.append(start + k)
            pos += 12
    else:
        # direct blocks 0-11
        for i in range(12):
            b = struct.unpack('<I', ib[i * 4:i * 4 + 4])[0]
            if b:
                blocks.append(b)
    return blocks

def list_dir(inode_num, path=''):
    inode = read_inode(inode_num)
    out = []
    for b in inode_blocks(inode):
        data = read_block(b)
        pos = 0
        while pos + 8 <= len(data):
            ino, rec_len, name_len, ftype = struct.unpack('<IHB B', data[pos:pos + 8])
            if rec_len < 8:
                break
            name = data[pos + 8:pos + 8 + name_len]
            try:
                nm = name.decode('utf-8')
            except:
                nm = repr(name)
            if ino and nm not in ('.', '..'):
                out.append((nm, ino, ftype, path))
            pos += rec_len
    return out

def walk(inode_num, path='', depth=0, maxdepth=3):
    for nm, ino, ftype, _ in list_dir(inode_num, path):
        full = path + '/' + nm
        print('  ' * depth + nm + ('/' if ftype == 2 else ''))
        if ftype == 2 and depth < maxdepth:
            walk(ino, full, depth + 1, maxdepth)

print('=== root dir ===')
walk(2, '', 0, 2)
