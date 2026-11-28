#!/bin/bash
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export DISPLAY=:99

for p in $(pgrep -f "python3 /tmp/gtk"); do kill $p 2>/dev/null; done
pkill -x foot 2>/dev/null
sleep 1
rm -f /tmp/r3.txt

# ensure Xwayland running
pgrep -x Xwayland >/dev/null || nohup Xwayland :99 -rootless -noreset -nolisten tcp >/tmp/xw.log 2>&1 &
sleep 3

# foot alone captures focus
nohup foot -- sh -c 'cat > /tmp/r3.txt' >/dev/null 2>&1 &
sleep 4
wtype "BASE"
sleep 1

# now add X11 keyboard window (Xwayland) - should not steal Wayland kbd focus
nohup matchbox-keyboard >/tmp/mb.log 2>&1 &
sleep 3
wtype "XAFT"
sleep 1

# capture
grim /tmp/fs-x.png 2>&1
echo done
