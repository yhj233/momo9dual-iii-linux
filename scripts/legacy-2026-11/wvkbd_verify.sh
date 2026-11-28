#!/bin/bash
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0

pkill -x wvkbd-mobintl 2>/dev/null
pkill -x foot 2>/dev/null
sleep 1
rm -f /tmp/wv-result.txt

# start foot with unbuffered capture focus
nohup foot -- sh -c 'stdbuf -oL cat > /tmp/wv-result.txt' >/dev/null 2>&1 &
sleep 4

# start wvkbd hidden then show via SIGUSR2
nohup wvkbd-mobintl --hidden -H 200 >/tmp/wvkbd-v.log 2>&1 &
sleep 3
WPID=$(pgrep -x wvkbd-mobintl | head -1)
[ -n "$WPID" ] && kill -USR2 $WPID
sleep 2

# wvkbd is a keyboard layer; send chars via wtype (same protocol wvkbd uses)
wtype "LAYEROK"
sleep 2

grim /tmp/wv-verify.png 2>&1
echo "wvkbd pid=$WPID done"
