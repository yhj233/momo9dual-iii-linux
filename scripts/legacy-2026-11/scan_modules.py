import re, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"

# 搜索所有镜像里 .ko 模块路径 与 insmod 触摸相关
for fn in ["nanda.img", "nandg.img", "nandb.img", "nandj.img"]:
    data = open(os.path.join(base, fn), "rb").read()
    strings = re.findall(rb"[ -~]{4,}", data)
    hits = set()
    for s in strings:
        sl = s.lower()
        if (b".ko" in sl and any(k in sl for k in [b"ts", b"touch", b"ctp", b"gt", b"ft", b"gsl", b"i2c"])) or \
           (any(k in sl for k in [b"insmod", b"modprobe"]) and any(k in sl for k in [b"ts", b"touch", b"ctp", b"gt9", b"gsl"])):
            try: t = s.decode("ascii")
            except: continue
            if len(t) < 150: hits.add(t)
    if hits:
        print("===== %s =====" % fn)
        for h in sorted(hits)[:60]:
            print("  ", h)
