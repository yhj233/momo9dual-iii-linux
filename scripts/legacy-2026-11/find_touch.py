import re, sys, os

base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"
files = ["boot.img", "nanda.img", "nandb.img", "nandg.img", "nandj.img"]

# 触摸芯片/驱动关键字
kw = [b"ft5x06", b"ft6236", b"ft6x36", b"focaltech", b"gt82x", b"gt811", b"gt91xx",
      b"goodix", b"gt9xx", b"edt-ft5x06", b"ctp", b"touchscreen", b"touch_panel",
      b"sunxi-ts", b"ts_i2c", b"sitronix", b"ilitek", b"ili210x", b"melfas",
      b"chrts", b"cypress", b"synaptics", b"zinitix", b"touchscreen@"]

for fn in files:
    path = os.path.join(base, fn)
    if not os.path.exists(path):
        continue
    data = open(path, "rb").read()
    hits = {}
    for k in kw:
        n = data.lower().count(k)
        if n:
            hits[k.decode()] = n
    print(f"=== {fn} ({len(data)} bytes) ===")
    for k, n in sorted(hits.items(), key=lambda x: -x[1]):
        print(f"  {k}: {n}")

    # 提取包含关键字的 ASCII 字符串片段
    if fn == "boot.img":
        strings = re.findall(rb"[ -~]{5,}", data)
        touch_strings = [s.decode("ascii", "ignore") for s in strings
                         if any(k in s.lower() for k in kw)]
        print("  --- 触摸相关字符串 (boot.img) ---")
        for s in sorted(set(touch_strings))[:80]:
            print("   ", s[:200])
