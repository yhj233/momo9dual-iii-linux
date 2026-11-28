echo "===== CMDLINE ====="
cat /proc/cmdline
echo "===== MODEL ====="
cat /proc/device-tree/model 2>/dev/null; echo
echo "===== ALL DT NODES (depth4) ====="
find /proc/device-tree -maxdepth 4 -type d 2>/dev/null | sed 's#/proc/device-tree##' | grep -iE 'display|mixer|tcon|hdmi|lcd|gpu|frame|de$|backlight|pwm|panel' | head -80
echo "===== DT SOC CHILDREN ====="
ls /proc/device-tree/soc@1c00000/ 2>/dev/null | tr '\0' '\n' | grep -iE 'display|mixer|tcon|hdmi|lcd|gpu|de|pwm|frame' 
echo "===== FDT / BOOT ====="
ls -l /boot/ 2>/dev/null
echo "===== KMSRO SHIM CHECK ====="
strings /usr/lib/arm-linux-gnueabihf/dri/sun4i-drm_dri.so 2>/dev/null | grep -iE 'lima|kmsro|sun4i' | sort -u | head -30
echo "===== EGL VENDOR LIBS ====="
ls -l /usr/lib/arm-linux-gnueabihf/libEGL* /usr/lib/arm-linux-gnueabihf/libGLES* 2>/dev/null
echo "===== PROBE4 DONE ====="
