import re, os, struct
base = "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/backup/momo9"

# 全志 script.bin 结构: 32字节header "script  file  for dragon board" (有空格) 然后段
# 搜索特征: "main  key" / "ctp_para" 段名 / script  magic
for fn in ["nanda.img","nandb.img","nandg.img","nandj.img","boot.img"]:
    data = open(os.path.join(base,fn),"rb").read()
    print("===== %s =====" % fn)
    for kw in [b"ctp_para", b"main  key", b"main key", b"script", b"dragon", b"[ctp]", b"gslX680", b"GT82X", b"ctp_used\x00"]:
        poss=[]
        idx=0
        while True:
            i=data.find(kw,idx)
            if i<0: break
            poss.append(i); idx=i+1
            if len(poss)>8: break
        if poss:
            print("  %-16s %s" % (kw.decode('ascii','ignore'), [hex(x) for x in poss[:8]]))
