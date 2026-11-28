import struct, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
data = open(os.path.join(base, "nanda.img"), "rb").read()

# script.bin fex format. ctp_para section name at 0x5b4e20 (nanda) 
# fex bin: header 32 bytes; section = name[16] + u32 nkeys + keys(name[32]+type[4]+elements[4]+data)
# nanda.img 里 sysconfig 出现两次 (0x5b4e20 和 0x5bde20, 差0x9000) - 可能两个副本
for sec_off in [0x5b4e20, 0x5bde20]:
    print("===== try section at %s =====" % hex(sec_off))
    # 段名16字节
    name = data[sec_off:sec_off+16].split(b"\x00")[0]
    print("  section name:", name)
    nkeys = struct.unpack_from("<I", data, sec_off+16)[0]
    print("  nkeys:", nkeys)
    if nkeys > 100: continue
    p = sec_off + 20
    for k in range(min(nkeys,40)):
        if p+40 > len(data): break
        kname = data[p:p+32].split(b"\x00")[0].decode("ascii","ignore")
        typ, cnt = struct.unpack_from("<II", data, p+32)
        p += 40
        nbytes = cnt*4
        if p+nbytes > len(data): break
        val = data[p:p+nbytes]
        p += nbytes
        if typ == 1:  # string
            vs = val.split(b"\x00")[0].decode("ascii","ignore")
        else:
            try: vs = " ".join(str(x) for x in struct.unpack("<%dI"%cnt, val[:cnt*4]))
            except: vs = val.hex()
        print("     %-28s = %-20s (t=%d c=%d)" % (kname, vs, typ, cnt))
