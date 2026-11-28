#!/bin/bash
# 下载桌面版编译产物 (run 44862779432) 到 kernel_out6
set -e
cd "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22"
TOKEN=$(printf "protocol=https\nhost=github.com\n\n" | git credential fill 2>/dev/null | grep '^password=' | cut -d= -f2-)
RUN_ID=44862779432
OUT="./images/kernel_out6"
mkdir -p "$OUT"

echo "=== 查询 artifacts ==="
ARTS=$(curl -s -x http://127.0.0.1:6112 -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/yhj233/a23-kernelbuild/actions/runs/$RUN_ID/artifacts")
echo "$ARTS" | python -c "import sys,json;d=json.load(sys.stdin);[print(a['id'],a['name'],a.get('size_in_bytes','?')) for a in d.get('artifacts',[])]"

AID=$(echo "$ARTS" | python -c "import sys,json;d=json.load(sys.stdin);print([a['id'] for a in d.get('artifacts',[]) if 'a23-boot' in a['name']][0])")
echo "下载 artifact id=$AID"
curl -sL -x http://127.0.0.1:6112 -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/yhj233/a23-kernelbuild/actions/artifacts/$AID/zip" \
  -o "$OUT/artifact.zip"

python - <<'PYEOF'
import zipfile,os
z=zipfile.ZipFile('./images/kernel_out6/artifact.zip')
z.extractall('./images/kernel_out6/')
print("解压文件:")
for f in os.listdir('./images/kernel_out6/'):
    p='./images/kernel_out6/'+f
    if os.path.isfile(p): print(" ",f,os.path.getsize(p))
PYEOF

echo "=== 验证 bootcmd 无 init=/bin/bash ==="
strings "$OUT/u-boot-sunxi-with-spl.bin" | grep -oE 'init=/bin/bash|root=/dev/mmcblk0p2|console=ttyS0' | sort -u

echo "=== U-Boot magic (期望 eGON.BT0) ==="
xxd -s 32 -l 16 "$OUT/u-boot-sunxi-with-spl.bin"
echo "DONE"
