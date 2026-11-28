import lzma, re, struct, sys

f = 'C:/Users/USER/AppData/Local/Temp/mseg_maemo/seg0000'
out = lzma.LZMADecompressor().decompress(open(f, 'rb').read())
print('raw len:', len(out))

# boot partition: p1 @ LBA 2048 = 0x100000, size 128MB
boot = out[0x100000:0x100000 + 128 * 1024 * 1024]
print('boot len:', len(boot))

# ext4 superblock at partition + 1024; check magic
sb = boot[1024:1024 + 1024]
magic = struct.unpack('<H', sb[0x38:0x3a])[0]
print('ext magic: 0x%04x' % magic)

# brute search for .dtb strings anywhere in boot partition
for pat in [b'.dtb', b'sun8i', b'a23', b'q8h', b'fdtfile', b'dtbs']:
    poses = [m.start() for m in re.finditer(re.escape(pat), boot, re.I)]
    print('\n=== %s : %d hits ===' % (pat.decode(), len(poses)))
    for p in poses[:15]:
        ctx = boot[max(0, p - 60):p + 80]
        printable = re.findall(rb'[ -~]{3,}', ctx)
        print('  @%d: %s' % (p, b' | '.join(printable).decode('ascii', 'ignore')))
