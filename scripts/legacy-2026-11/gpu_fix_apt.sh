export DEBIAN_FRONTEND=noninteractive
echo "=== backup sources ==="
[ -f /etc/apt/sources.list.bakgpu ] || cp /etc/apt/sources.list /etc/apt/sources.list.bakgpu
cat /etc/apt/sources.list
echo "=== write archive sources ==="
cat > /etc/apt/sources.list <<'EOF'
deb [trusted=yes] https://archive.devuan.org/merged beowulf main contrib non-free
deb [trusted=yes] https://archive.devuan.org/merged beowulf-updates main contrib non-free
deb [trusted=yes] https://archive.devuan.org/merged beowulf-security main contrib non-free
deb [trusted=yes] https://maedevu.maemo.org/leste beowulf main contrib non-free lima sunxi
deb [trusted=yes] https://maedevu.maemo.org/extras beowulf main contrib non-free
EOF
echo "=== apt update ==="
timeout 200 apt-get update >/tmp/aptupd2.log 2>&1
echo "UPDATE_RC=$?"
tail -15 /tmp/aptupd2.log
echo "=== install tools ==="
timeout 200 apt-get install -y --allow-unauthenticated --no-install-recommends mesa-utils mesa-utils-extra >/tmp/apt_gpu3.log 2>&1
echo "INSTALL_RC=$?"
tail -12 /tmp/apt_gpu3.log
echo "=== tools ==="
for t in glxinfo eglinfo es2_info glxgears es2gears; do printf '%s: ' "$t"; command -v "$t" || echo MISSING; done
echo "=== DONE ==="
