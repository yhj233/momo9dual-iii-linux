import struct, os, zlib

base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
out = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/boot_extract"
os.makedirs(out, exist_ok=True)

data = open(os.path.join(base, "boot.img"), "rb").read()
magic = data[:8]
print("magic:", magic)
# Android bootimg v1 header
kernel_size, kernel_addr = struct.unpack_from("<II", data, 8)
ramdisk_size, ramdisk_addr = struct.unpack_from("<II", data, 16)
second_size, second_addr = struct.unpack_from("<II", data, 24)
tags_addr, page_size = struct.unpack_from("<II", data, 32)
print("kernel_size=%d ramdisk_size=%d page_size=%d" % (kernel_size, ramdisk_size, page_size))

def align(x, p):
    return (x + p - 1) // p * p

off = 2048
kernel = data[off:off+kernel_size]
open(os.path.join(out, "kernel.gz" if kernel[:2]==b"\x1f\x8b" else "kernel.bin"), "wb").write(kernel)
print("kernel head:", kernel[:8].hex())

off = align(off + kernel_size, page_size)
ramdisk = data[off:off+ramdisk_size]
rdpath = os.path.join(out, "ramdisk.gz" if ramdisk[:2]==b"\x1f\x8b" else "ramdisk.bin")
open(rdpath, "wb").write(ramdisk)
print("ramdisk head:", ramdisk[:8].hex(), "saved:", rdpath)

# 尝试解压 ramdisk (gzip)
if ramdisk[:2] == b"\x1f\x8b":
    try:
        dec = zlib.decompress(ramdisk, 16+zlib.MAX_WBITS)
        rdir = os.path.join(out, "ramdisk")
        os.makedirs(rdir, exist_ok=True)
        # cpio newc
        p = 0
        count = 0
        while p < len(dec):
            if dec[p:p+6] == b"070701":
                # newc header 110 bytes
                hdr = dec[p:p+110]
                try:
                    name_len = int(hdr[94:102].decode(), 16)
                    fsize = int(hdr[54:62].decode(), 16)
                except:
                    break
                name = dec[p+110:p+110+name_len-1].decode("utf-8", "ignore")
                fdata = dec[p+110+name_len:p+110+name_len+fsize]
                # align to 4
                start = p+110+name_len+fsize
                p = (start + 3)//4*4
                if name in ("TRAILER!!!",) or not name:
                    continue
                fp = os.path.join(rdir, name)
                os.makedirs(os.path.dirname(fp), exist_ok=True) if os.path.dirname(fp) else None
                if fsize > 0:
                    open(fp, "wb").write(fdata)
                count += 1
            elif dec[p:p+6] == b"070702":
                break
            else:
                p += 1
        print("ramdisk extracted files:", count)
    except Exception as e:
        print("ramdisk decompress fail:", e)
