echo "===== GL/EGL TOOLS ====="
for t in glxinfo glxgears eglinfo es2_info es2gears eglgears_fbdev; do printf '%-18s' "$t"; which $t 2>/dev/null || echo MISSING; done
echo "===== XORG LOG DRIVERS ====="
grep -iE 'LoadModule|glamor|fbdev|modesetting|DRI|GLX|lima|swrast|AIGLX' /var/log/Xorg.0.log 2>/dev/null | head -50
echo "===== XORG VERSION ====="
Xorg -version 2>&1 | head -6
echo "===== GLAMOR MODULE ====="
find /usr/lib/xorg -iname '*glamor*' 2>/dev/null
echo "===== MESA PKGS ====="
dpkg -l 2>/dev/null | grep -iE 'mesa|libgl|libegl|glamor' | awk '{print $2, $3}' | head -40
echo "===== APT SOURCES ====="
cat /etc/apt/sources.list 2>/dev/null | grep -v '^#' | head; ls /etc/apt/sources.list.d/ 2>/dev/null
echo "===== SSHD ====="
which sshd 2>/dev/null; ps aux 2>/dev/null | grep -i sshd | grep -v grep
echo "===== PROBE2 DONE ====="
