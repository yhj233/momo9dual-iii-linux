export DEBIAN_FRONTEND=noninteractive
echo "=== apt policy ==="
apt-cache policy mesa-utils mesa-utils-extra glmark2-es2 2>/dev/null | grep -E '^[a-z]|Candidate:' | head -24
echo "=== installing ==="
timeout 150 apt-get install -y --no-install-recommends mesa-utils mesa-utils-extra >/tmp/apt_gpu.log 2>&1
echo "APT_RC=$?"
tail -10 /tmp/apt_gpu.log
echo "=== tools ==="
for t in glxinfo eglinfo es2_info glxgears; do printf '%s: ' "$t"; command -v "$t" || echo MISSING; done
echo "=== gcc ==="
command -v gcc || echo NO_GCC
echo "=== DONE ==="
