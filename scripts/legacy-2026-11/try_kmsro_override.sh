#!/bin/sh
XOPT="-dpms -s 0 -logfile /tmp/Xorg.0.log -logverbose 1 -nolisten tcp -noreset -s 0 -core"
echo "=== restart X with kmsro override ==="
pkill -f '/usr/lib/xorg/Xorg' 2>/dev/null
sleep 2
MESA_LOADER_DRIVER_OVERRIDE=kmsro LIBGL_ALWAYS_SOFTWARE=0 /usr/bin/Xorg $XOPT >/tmp/Xstart.out 2>&1 &
sleep 12
echo "=== LOG (glamor/dri) ==="
grep -iE 'glamor|Refusing|kmsro|using drv|MESA-LOADER|failed to open' /tmp/Xorg.0.log | tail -15
echo "=== GLX RESULT ==="
GLX=$(DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'renderer string|Accelerated')
echo "$GLX"
echo "$GLX" | grep -qi llvmpipe && FAIL=1 || FAIL=0
if [ "$FAIL" = 1 ]; then
  echo "=== FAILED -> restore default X ==="
  pkill -f '/usr/lib/xorg/Xorg' 2>/dev/null
  sleep 2
  /usr/bin/Xorg $XOPT >/tmp/Xstart.out 2>&1 &
  sleep 10
  echo "restored. X proc:"
  ps aux | grep -E '[X]org' | head -1
else
  echo "=== KMSRO_SUCCESS ==="
fi
echo "=== DONE ==="
