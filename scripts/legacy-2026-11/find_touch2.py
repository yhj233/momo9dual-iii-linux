import re, os

base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"

# 在 boot.img 和 nandg.img 里找 ctp 驱动名/型号字符串
for fn in ["boot.img", "nandg.img"]:
    data = open(os.path.join(base, fn), "rb").read()
    print(f"===== {fn} =====")
    strings = re.findall(rb"[ -~]{4,}", data)
    # Goodix / gt 系列 / ctp 型号
    pats = [b"gt9", b"gt8", b"gt911", b"gt927", b"gt968", b"gt1151", b"goodix",
            b"ctp_name", b"ctp_para", b"ctp_twi", b"ctp_int", b"ctp_wakeup",
            b"CTP_", b"touch_panel", b"ts_screen", b"i2c", b"0x5d", b"0x14"]
    found = set()
    for s in strings:
        sl = s.lower()
        if any(p in sl for p in pats):
            try:
                txt = s.decode("ascii")
            except:
                continue
            if len(txt) < 200:
                found.add(txt)
    for t in sorted(found)[:150]:
        print("  ", t)

# nanda.img 里找 gt9xx.ko 模块名和固件
data = open(os.path.join(base, "nanda.img"), "rb").read()
print("===== nanda.img gt9xx context =====")
for m in re.finditer(rb"gt9xx|gt82x|gt811|goodix", data.lower()):
    start = max(0, m.start()-40)
    end = min(len(data), m.end()+40)
    ctx = data[start:end]
    txt = re.sub(rb"[^\x20-\x7e]", b".", ctx).decode("ascii", "ignore")
    print("  ", txt)
