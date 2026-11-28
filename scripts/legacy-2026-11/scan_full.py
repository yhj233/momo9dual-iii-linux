import lzma, re, struct

f = 'C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/maemo-leste-1.0-armhf-sunxi-20230122.img.xz'
print('Streaming full image scan...')

dtb_pos = []
gz_pos = []
chunk_idx = 0
total = 0
CARRY = 16
carry = b''

with lzma.open(f, 'rb') as fh:
    while True:
        chunk = fh.read(8 * 1024 * 1024)
        if not chunk:
            break
        data = carry + chunk
        base = total - len(carry)
        # dtb magic big-endian
        for m in re.finditer(b'\xd0\x0d\xfe\xed', data):
            dtb_pos.append(base + m.start())
        # gzip magic
        for m in re.finditer(b'\x1f\x8b\x08', data):
            gz_pos.append(base + m.start())
        total += len(chunk)
        carry = data[-CARRY:]
        chunk_idx += 1
        if chunk_idx % 40 == 0:
            print('  scanned %d MB...' % (total // (1024*1024)))

print('total raw bytes:', total)
print('dtb magic count:', len(dtb_pos), 'first 20:', dtb_pos[:20])
print('gzip count:', len(gz_pos), 'first 20:', gz_pos[:20])

# dtb regions: print first bytes to read the dtb strings (model/compatible)
print('\n=== dtb details (first 20) ===')
with lzma.open(f, 'rb') as fh:
    for p in dtb_pos[:20]:
        fh.seek(p)
        hdr = fh.read(256)
        # dtb strings near start
        strs = re.findall(rb'[ -~]{4,}', hdr)
        print('  @%d: %s' % (p, b' | '.join(strs[:3]).decode('ascii','ignore')))
