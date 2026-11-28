#!/bin/bash
# 下载 GitHub Actions 编译的内核产物
set -e
TOKEN=$(printf "protocol=https\nhost=github.com\n\n" | git credential fill 2>/dev/null | grep '^password=' | cut -d= -f2-)
RUN_ID="${1:-44751996102}"
OUT="./images/kernel_out"
mkdir -p "$OUT"

echo "=== 查询 artifacts ==="
ARTS=$(curl -s --noproxy '*' -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/yhj233/a23-kernelbuild/actions/runs/$RUN_ID/artifacts")
echo "$ARTS" | python -c "import sys,json;d=json.load(sys.stdin);[print(a['id'],a['name'],a['size']) for a in d.get('artifacts',[])]"

AID=$(echo "$ARTS" | python -c "import sys,json;d=json.load(sys.stdin);print([a['id'] for a in d.get('artifacts',[]) if 'a23-kernel' in a['name']][0])")
echo "下载 artifact id=$AID"
curl -sL --noproxy '*' -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/yhj233/a23-kernelbuild/actions/artifacts/$AID/zip" \
  -o "$OUT/artifact.zip"

python - <<'PYEOF'
import zipfile,os
z=zipfile.ZipFile('./images/kernel_out/artifact.zip')
z.extractall('./images/kernel_out/')
print("解压文件:")
for f in os.listdir('./images/kernel_out/'):
    p='./images/kernel_out/'+f
    if os.path.isfile(p): print(" ",f,os.path.getsize(p))
PYEOF
echo "=== 完成 ==="
