import struct, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
data = open(os.path.join(base, "boot.img"), "rb").read()

# script.bin header region ~0x5ece00. Find header magic
# 全志 fex script.bin: magic "script  file  for dragon board" 32 bytes
magic = b"script"
pos = data.find(b"main key")
print("main key at", hex(pos))
# header is usually 32 bytes before first section; section starts with 16-byte name
# Let's scan backwards for a plausible header: 32-byte block then "main  key" padded
for m in [b"script  file  for", b"script file", b"DRAGON", b"dragon"]:
    i = data.find(m)
    print(m, hex(i) if i>=0 else None)

# Try: parse from around 0x5ece00 - find where 16-byte section name "main  key" appears aligned
# Full script.bin header = 32 bytes. Sections follow.
# Section: name[16] + u32 key_count + keys
# Key: name[32] + u32 type + u32 count + value(4 bytes per count)

def try_parse(start):
    out = []
    p = start
    for sec in range(60):
        if p + 20 > len(data): break
        name = data[p:p+16].split(b"\x00")[0]
        try:
            nkeys = struct.unpack_from("<I", data, p+16)[0]
        except: break
        if nkeys > 200 or nkeys == 0: 
            break
        p += 20
        sec_keys = []
        ok = True
        for k in range(nkeys):
            if p + 40 > len(data): ok=False; break
            kname = data[p:p+32].split(b"\x00")[0]
            try:
                typ, cnt = struct.unpack_from("<II", data, p+32)
            except: ok=False; break
            p += 40
            nbytes = cnt*4
            val = data[p:p+nbytes]
            p += nbytes
            sec_keys.append((kname, typ, cnt, val))
        if not ok: break
        out.append((name, sec_keys))
    return out, p

# 尝试多个起始点
for start in [0x5ece40, 0x5ece60, 0x5ece80, 0x5ecea0, 0x5ecec0, 0x5ecee0, 0x5ecf00, 0x5ecf20, 0x5ecf40]:
    sections, endp = try_parse(start)
    if sections and any(b"ctp" in s[0] or b"main" in s[0] for s in sections):
        print("=== PARSED from %s, %d sections, end %s ===" % (hex(start), len(sections), hex(endp)))
        for name, keys in sections:
            if b"ctp" in name.lower() or b"main" in name.lower():
                print("  [%s]" % name.decode("ascii","ignore"))
                for kname, typ, cnt, val in keys:
                    kd = kname.decode("ascii","ignore")
                    if typ == 1:  # string
                        vs = val.split(b"\x00")[0].decode("ascii","ignore")
                    else:
                        try: vs = " ".join(str(x) for x in struct.unpack("<%dI"%cnt, val[:cnt*4]))
                        except: vs = val.hex()
                    print("     %s = %s (type=%d cnt=%d)" % (kd, vs, typ, cnt))
        break
