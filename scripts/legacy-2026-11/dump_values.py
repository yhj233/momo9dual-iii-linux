import struct, os, re
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
data = open(os.path.join(base, "nanda.img"), "rb").read()

# 键槽: name[32] + [u32 value_offset, u32 (type|count<<16)]
# ctp_used @0x5b69f0 offset=0x1f3a(7994)
# 假设值池基址 = X, 值地址 = X + offset*4  或 X + offset
# 尝试解出 ctp_used 的值: 它是数字(1=启用). 找哪个位置存着 1
# 先 dump 0x5b0000-0x5c0000 所有 "短字符串"(值池可能是字符串如 ctp_name="gslX680")
print("=== all short strings near sysconfig 0x5b4000-0x5c0000 ===")
region = data[0x5b4000:0x5c0000]
for m in re.finditer(rb"[ -~]{2,24}", region):
    s = m.group().decode("ascii","ignore")
    # 过滤掉键名表那些长键名，保留短值
    if len(s) <= 20:
        print("  0x%x: %s" % (0x5b4000+m.start(), s))
