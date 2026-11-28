#!/bin/sh
# 临时探测：phosh 让出 DRM 后，用 Xorg(modesetting) 起一个 X，看 lima 的桌面 GL 能力。
# 结果落 /tmp/gl-probe.log，结束后自动把 phosh 拉回来。
exec >/tmp/gl-probe.log 2>&1
echo "=== $(date) gl probe start ==="

pkill -x phosh 2>/dev/null
pkill -x phoc 2>/dev/null
for n in gsd-power gsd-color gsd-datetime gsd-media-keys gsd-rfkill gsd-xsettings; do
    pkill -x "$n" 2>/dev/null
done
sleep 4
chvt 2 2>/dev/null

Xorg :0 -noreset -nolisten tcp -novtswitch -logfile /tmp/xorg.log &
XPID=$!
sleep 10

echo "--- xorg alive? ---"
kill -0 $XPID 2>/dev/null && echo "Xorg running" || echo "Xorg EXITED"

echo "--- glxinfo -B ---"
DISPLAY=:0 glxinfo -B 2>&1 | head -25

echo "--- glxinfo key lines ---"
DISPLAY=:0 glxinfo 2>&1 | grep -E "OpenGL renderer|OpenGL version|OpenGL core profile version|direct rendering"

kill $XPID 2>/dev/null
sleep 3
pkill -x Xorg 2>/dev/null
sleep 1

setsid env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root /usr/local/bin/phosh-start \
    >/tmp/phosh-relaunch.log 2>&1 </dev/null &
echo "=== $(date) gl probe done, phosh relaunching ==="
