#!/bin/bash
# 从 buster 归档取 Debian 官方 armhf 交叉工具链（gcc-8），解包到 /opt/armhf-tc
set -u
A=/root/ab-amd64
P=/opt/armhf-tc
LOG=/root/toolchain.log
exec > >(tee -a "$LOG") 2>&1

rm -rf "$A"; mkdir -p "$A/lists/partial" "$A/cache/archives/partial" "$A/empty" "$A/etc"; : > "$A/status"
cat > "$A/sources.list" <<'EOF'
deb [trusted=yes] http://archive.debian.org/debian buster main
EOF

O="-o Dir::State::lists=$A/lists -o Dir::State::status=$A/status \
   -o Dir::Etc::sourcelist=$A/sources.list -o Dir::Etc::sourceparts=$A/empty \
   -o Dir::Cache=$A/cache -o APT::Architecture=amd64 \
   -o Acquire::Languages=none -o Acquire::Check-Valid-Until=false \
   -o Acquire::AllowInsecureRepositories=true -o APT::Get::AllowUnauthenticated=true"

echo "=== update ==="
apt-get $O update 2>&1 | grep -E "^(Hit|Get|Err|E:)" | tail -3

echo "=== download toolchain ==="
apt-get $O --download-only -y --no-install-recommends install \
  gcc-8-arm-linux-gnueabihf g++-8-arm-linux-gnueabihf 2>&1 | grep -E "^(Get|Fetched|E:)" | tail -6

echo "=== extract ==="
rm -rf "$P"; mkdir -p "$P"
n=0
for d in "$A"/cache/archives/*.deb; do
  [ -f "$d" ] || continue
  # 绝不把 buster 的 amd64 libc 放进运行路径
  case "$(basename "$d")" in libc6_*|libc-bin_*|locales_*) echo "skip $(basename $d)"; continue;; esac
  dpkg-deb -x "$d" "$P" && n=$((n+1))
done
echo "extracted=$n"

echo "=== binaries ==="
ls "$P"/usr/bin/arm-linux-gnueabihf-gcc-8 "$P"/usr/bin/arm-linux-gnueabihf-g++-8 2>&1
echo "=== test run ==="
export LD_LIBRARY_PATH="$P/usr/lib/x86_64-linux-gnu:$P/lib/x86_64-linux-gnu"
"$P"/usr/bin/arm-linux-gnueabihf-gcc-8 --version 2>&1 | head -2
"$P"/usr/bin/arm-linux-gnueabihf-gcc-8 -print-sysroot 2>&1
echo "=== DONE ==="
