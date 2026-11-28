#!/bin/sh
# GL 能力探测 v2：显式用 /dev/dri/card2（sun4i-drm 显示引擎）起 Xorg，跑 glxinfo。
exec >/tmp/gl-probe.log 2>&1
echo "=== $(date) gl probe v2 ==="

# 确认没人在占 card2，否则必定 drmAuthMagic 失败
holders=$(for p in /proc/[0-9]*; do
    ls -l "$p/fd" 2>/dev/null | grep -q 'dri/card2' && cat "$p/comm" 2>/dev/null
done | tr '\n' ' ')
echo "card2 holders: ${holders:-none}"

pkill -x phosh 2>/dev/null
pkill -x phoc 2>/dev/null
sleep 8

Xorg :0 -noreset -nolisten tcp -novtswitch -config /tmp/xorg-lima.conf -logfile /tmp/xorg.log &
XPID=$!
sleep 10

if kill -0 $XPID 2>/dev/null; then
    echo "--- Xorg OK ---"
    echo "--- glxinfo -B ---"
    DISPLAY=:0 glxinfo -B 2>&1 | head -20
    echo "--- key lines ---"
    DISPLAY=:0 glxinfo 2>&1 | grep -E "OpenGL renderer|OpenGL version|OpenGL core profile version|direct rendering"
else
    echo "--- Xorg EXITED ---"
    grep -E "EE|No devices|no screens" /tmp/xorg.log | tail -8
fi

kill $XPID 2>/dev/null
sleep 4
pkill -x Xorg 2>/dev/null
sleep 2

setsid env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root /usr/local/bin/phosh-start \
    >/tmp/phosh-relaunch.log 2>&1 </dev/null &
echo "=== $(date) done, phosh relaunching ==="
