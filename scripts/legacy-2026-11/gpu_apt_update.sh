export DEBIAN_FRONTEND=noninteractive
echo "=== apt update ==="
timeout 180 apt-get update >/tmp/aptupd.log 2>&1
echo "UPDATE_RC=$?"
tail -20 /tmp/aptupd.log
echo "=== retry install ==="
timeout 180 apt-get install -y --no-install-recommends mesa-utils mesa-utils-extra >/tmp/apt_gpu2.log 2>&1
echo "INSTALL_RC=$?"
tail -12 /tmp/apt_gpu2.log
echo "=== tools ==="
for t in glxinfo eglinfo es2_info glxgears es2gears; do printf '%s: ' "$t"; command -v "$t" || echo MISSING; done
echo "=== DONE ==="
