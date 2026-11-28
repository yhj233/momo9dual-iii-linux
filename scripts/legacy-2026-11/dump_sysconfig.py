import struct, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
data = open(os.path.join(base, "nanda.img"), "rb").read()

# 键名表: 每个键名固定 0x28=40 字节槽位 (从 0x5b69f0 开始)
print("=== key slot raw dump (name[32] + 8 bytes) ===")
for i, off in enumerate([0x5b69f0, 0x5b6a18, 0x5b6a40, 0x5b6a68, 0x5b6b30, 0x5b6bd0, 0x5b6c20, 0x5b6c70]):
    slot = data[off:off+40]
    name = slot[:32].split(b"\x00")[0].decode("ascii","ignore")
    extra = slot[32:40]
    # 尝试把 extra 解析成 u32 pair
    try: a,b = struct.unpack("<II", extra)
    except: a=b=0
    print("  0x%x %-22s extra=%s u32=(%d,%d)" % (off, name, extra.hex(), a, b))

# 全志 script.bin: 段结构 = name[16] + key_count(u32) + [key...]
# key = name[32] + type(u32) + elements(u32) + data(elements*4)
# 键名表从 0x5b69f0 是"键名池"，真正的段在别处。搜索 "ctp_para" 后跟 key_count
print("=== ctp_para occurrences with following bytes ===")
idx=0
while True:
    i = data.find(b"ctp_para\x00", idx)
    if i<0: break
    idx=i+1
    after = data[i+16:i+28]
    try: nk=struct.unpack_from("<I",data,i+16)[0]
    except: nk=-1
    print("  ctp_para @0x%x next16=%s nkeys@+16=%d" % (i, data[i+8:i+32].hex(), nk))

# 查找 script.bin 段开始: 通常是 "main  key" (两个空格) 
for pat in [b"main  key", b"main key\x00", b"main\x00\x00\x00\x00", b"ctp_para\x00\x00\x00\x00\x00\x00\x00\x00"]:
    i=data.find(pat)
    print("  pat %-16s @%s" % (repr(pat), hex(i) if i>=0 else None))
