#!/bin/bash
# 下载串口 gadget 内核编译产物 (run 44865656918) 到 kernel_out7
set -e
cd "C:/Users/USER/WorkBuddy/2026-11-20-19-12-22"
TOKEN=$(printf "protocol=https\nhost=github.com\n\n" | git credential fill 2>/dev/null | grep '^password=' | cut -d= -f2-)
RUN_ID=44865656918
OUT="./images/kernel_out7"
mkdir -p "$OUT"

echo "=== 查询 artifacts ==="
ARTS=$(curl -s --noproxy '*' -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/yhj233/a23-kernelbuild/actions/runs/$RUN_ID/artifacts")
echo "$ARTS" | python -c "import sys,json;d=json.load(sys.stdin);[print(a['id'],a['name'],a.get('size_in_bytes','?')) for a in d.get('artifacts',[])]"

AID=$(echo "$ARTS" | python -c "import sys,json;d=json.load(sys.stdin);print([a['id'] for a in d.get('artifacts',[]) if 'a23-boot' in a['name']][0])")
echo "下载 artifact id=$AID"
curl -sL --noproxy '*' -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/yhj233/a23-kernelbuild/actions/artifacts/$AID/zip" \
  -o "$OUT/artifact.zip"

python - <<'PYEOF'
import zipfile,os
z=zipfile.ZipFile('./images/kernel_out7/artifact.zip')
z.extractall('./images/kernel_out7/')
print("解压文件:")
for f in os.listdir('./images/kernel_out7/'):
    p='./images/kernel_out7/'+f
    if os.path.isfile(p): print(" ",f,os.path.getsize(p))
PYEOF

echo "=== 验证 bootargs 含 ttyGS0 ==="
strings "$OUT/u-boot-sunxi-with-spl.bin" | grep -oE 'console=ttyGS0|console=ttyS0|root=/dev/mmcblk0p2|init=/bin/bash' | sort -u

echo "=== 验证内核是 g_serial ==="
grep -E '^CONFIG_USB_(G_SERIAL|F_ACM|ETH|ETH_RNDIS)=' "$OUT/kernel-final.config" || true

echo "=== U-Boot magic (期望 eGON.BT0) ==="
xxd -s 32 -l 16 "$OUT/u-boot-sunxi-with-spl.bin"
echo "DONE"
