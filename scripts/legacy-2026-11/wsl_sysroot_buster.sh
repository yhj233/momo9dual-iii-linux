#!/bin/bash
# 用 apt 的独立目录从 buster 归档下载 armhf 开发包，解成 sysroot（空 status，纯 armhf 解析）
set -u
S=/root/sys-buster
A=/root/ab
LOG=/root/sysroot-buster.log
exec > >(tee -a "$LOG") 2>&1

rm -rf "$S" "$A"
mkdir -p "$S" "$A/lists/partial" "$A/cache/archives/partial" "$A/empty" "$A/etc"
: > "$A/status"

cat > "$A/sources.list" <<'EOF'
deb [trusted=yes] http://archive.debian.org/debian buster main
deb [trusted=yes] http://archive.debian.org/debian buster-updates main
EOF

O="-o Dir::State::lists=$A/lists -o Dir::State::status=$A/status \
   -o Dir::Etc::sourcelist=$A/sources.list -o Dir::Etc::sourceparts=$A/empty \
   -o Dir::Cache=$A/cache -o APT::Architecture=armhf \
   -o Acquire::Languages=none -o Acquire::Check-Valid-Until=false \
   -o Acquire::AllowInsecureRepositories=true -o APT::Get::AllowUnauthenticated=true"

echo "=== update ==="
apt-get $O update 2>&1 | tail -3

PKGS="libc6-dev libstdc++-8-dev libsdl2-dev libmpv-dev libcurl4-openssl-dev \
libfreetype6-dev libgl1-mesa-dev libegl1-mesa-dev libgbm-dev libdrm-dev \
libssl-dev libwebp-dev zlib1g-dev libfontconfig1-dev libass-dev"

echo "=== download ==="
apt-get $O --download-only -y --no-install-recommends install $PKGS 2>&1 | tail -10

echo "=== extract ==="
n=0
for d in "$A"/cache/archives/*.deb; do
  [ -f "$d" ] || continue
  dpkg-deb -x "$d" "$S" && n=$((n+1))
done
echo "extracted=$n debs"

echo "=== key files ==="
ls -l "$S/usr/include/SDL2/SDL.h" "$S/usr/include/mpv/client.h" "$S/usr/lib/arm-linux-gnueabihf/libc.so" 2>&1 | head
echo "=== glibc ver ==="
strings "$S"/lib/arm-linux-gnueabihf/libc.so.6 2>/dev/null | grep -m1 "GNU C Library"
du -sh "$S"
echo "=== DONE ==="
