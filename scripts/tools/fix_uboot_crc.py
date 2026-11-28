#!/usr/bin/env python3
# 修复前 1MB 内 u-boot proper 的 uImage 头 CRC（payload 被原位改过 14 字节）
import os, struct, zlib, sys

OFF = 0xA000

def crc(b):
    return zlib.crc32(b) & 0xFFFFFFFF

fd = os.open('/dev/mmcblk0', os.O_RDWR)
try:
    hdr = os.pread(fd, 64, OFF)
    magic, hcrc, tm, size, load, ep, dcrc = struct.unpack('>7I', hdr[:28])
    assert magic == 0x27051956, hex(magic)
    print("uImage @0x%x size=0x%x load=0x%x ep=0x%x" % (OFF, size, load, ep))
    print("old dcrc=0x%08x hcrc=0x%08x" % (dcrc, hcrc))

    payload = os.pread(fd, size, OFF + 64)
    assert len(payload) == size, "short read"
    new_dcrc = crc(payload)

    h = bytearray(hdr)
    struct.pack_into('>I', h, 24, new_dcrc)   # ih_dcrc
    struct.pack_into('>I', h, 4, 0)           # ih_hcrc = 0 before hashing
    new_hcrc = crc(bytes(h))
    struct.pack_into('>I', h, 4, new_hcrc)

    os.pwrite(fd, bytes(h), OFF)
    os.fsync(fd)
    print("new dcrc=0x%08x hcrc=0x%08x" % (new_dcrc, new_hcrc))

    # 回读校验
    h2 = os.pread(fd, 64, OFF)
    p2 = os.pread(fd, size, OFF + 64)
    hh = bytearray(h2); hh[4:8] = b'\0\0\0\0'
    ok_d = struct.unpack('>I', h2[24:28])[0] == crc(p2)
    ok_h = struct.unpack('>I', h2[4:8])[0] == crc(bytes(hh))
    print("verify: dcrc_ok=%s hcrc_ok=%s" % (ok_d, ok_h))
    # 顺带确认补丁字符串还在
    idx = p2.find(b'cma=48M')
    print("patch present at file offset 0x%x" % (OFF + 64 + idx) if idx >= 0 else "PATCH MISSING")
    sys.exit(0 if (ok_d and ok_h and idx >= 0) else 1)
finally:
    os.close(fd)
