import re, os
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"

# 在所有镜像里找 fex 文本段 [ctp] / ctp_name = / twi_id / int_port
for fn in ["nanda.img","nandb.img","nandg.img","nandj.img","boot.img"]:
    data = open(os.path.join(base,fn),"rb").read()
    low = data.lower()
    # 找 [ctp] 段落
    hits = []
    for kw in [b"[ctp]", b"ctp_name", b"ctp_used", b"ctp_twi_id", b"ctp_int_port", b"screen_max_x"]:
        idx = 0
        while True:
            i = low.find(kw, idx)
            if i < 0: break
            hits.append((i, kw))
            idx = i + 1
            if len(hits) > 50: break
    if not hits: continue
    print("===== %s: %d hits =====" % (fn, len(hits)))
    seen = set()
    for i, kw in hits[:30]:
        ctx = data[max(0,i-60):i+200]
        txt = re.sub(rb"[^\x20-\x7e\r\n]", b".", ctx).decode("ascii","ignore")
        key = txt[:100]
        if key in seen: continue
        seen.add(key)
        print("  @0x%x: %s" % (i, txt.replace("\n"," | ")[:260]))
