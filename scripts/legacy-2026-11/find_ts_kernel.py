import re, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/boot_extract"
kf = os.path.join(base, "kernel.bin")
data = open(kf, "rb").read()
print("kernel size:", len(data), "head:", data[:16].hex())

# 内核可能是 gzip 压缩（头不对），试解压
if data[:2] == b"\x1f\x8b":
    import zlib
    data = zlib.decompress(data, 16+zlib.MAX_WBITS)
    print("decompressed to", len(data))
elif data[:4] == b"\x1f\x8b\x08":
    import zlib
    data = zlib.decompress(data)

strings = re.findall(rb"[ -~]{4,}", data)
print("total strings:", len(strings))

# 触摸相关：驱动名、i2c 地址、模组名
pats = [b"gt9", b"gt8", b"gt911", b"gt927", b"gt968", b"gt1151", b"goodix",
        b"ft5x06", b"ft6236", b"focaltech", b"ctp_", b"chip_name", b"touch",
        b"ctp_name", b"cpt", b"ts_i2c", b"ili2", b"sitronix", b"melfas",
        b"synaptics", b"0x5d", b"0x14", b"hid-", b"goodix_ts", b"gtp"]
found = set()
for s in strings:
    sl = s.lower()
    if any(p in sl for p in pats):
        try: t = s.decode("ascii")
        except: continue
        if len(t) < 180:
            found.add(t)
for t in sorted(found):
    print("  ", t)
