#!/bin/bash
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export DISPLAY=:99

# ensure Xwayland
pgrep -x Xwayland >/dev/null || nohup Xwayland :99 -rootless -noreset -nolisten tcp >/tmp/xw.log 2>&1 &
sleep 2

# start wvkbd hidden, then show
pkill -x wvkbd-mobintl 2>/dev/null
sleep 1
nohup wvkbd-mobintl --hidden -H 200 -o >/tmp/wvkbd-click.log 2>&1 &
sleep 3
WPID=$(pgrep -x wvkbd-mobintl | head -1)
[ -n "$WPID" ] && kill -USR2 $WPID
sleep 2

# click keys via XTEST pointer
python3 /tmp/click_test.py 2>&1
sleep 2

echo "=== wvkbd key log ==="
grep -iE "pressed|key|q|w|e|DOWN|UP" /tmp/wvkbd-click.log | tail -20
echo "=== full tail ==="
tail -15 /tmp/wvkbd-click.log
