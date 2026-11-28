import re, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
data = open(os.path.join(base, "nanda.img"), "rb").read()

# 打印 0x5b6800 - 0x5b6e00 区域的所有 ASCII 字符串及其偏移
start, end = 0x5b6800, 0x5b6f00
print("=== strings in sysconfig region ===")
for m in re.finditer(rb"[ -~]{2,}", data[start:end]):
    s = m.group().decode("ascii", "ignore")
    off = start + m.start()
    print("  0x%x: %s" % (off, s))

# 也搜索所有 "INet" / "gsl" / "ft5x" / "gt82x" 出现位置
print("=== specific chip names everywhere ===")
for kw in [b"gslX680", b"gslx680", b"ft5x_ts", b"gt82x", b"gt811", b"gt9xx", b"INet", b"PA3_EINT", b"ctp_name"]:
    idx = 0
    poss = []
    while True:
        i = data.lower().find(kw.lower(), idx)
        if i < 0: break
        poss.append(i)
        idx = i+1
        if len(poss) > 20: break
    if poss:
        print("  %s: %s" % (kw.decode(), [hex(x) for x in poss[:10]]))
