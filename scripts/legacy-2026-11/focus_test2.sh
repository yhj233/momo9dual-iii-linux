#!/bin/bash
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export GDK_BACKEND=wayland

pkill -f gtk_kb 2>/dev/null
pkill -x foot 2>/dev/null
sleep 1
rm -f /tmp/r1.txt

# Phase 1: foot alone, wtype directly -> should land in r1
nohup foot -- sh -c 'cat > /tmp/r1.txt' >/dev/null 2>&1 &
sleep 4
wtype "ONE"
sleep 1
# force flush by sending newline via wtype
wtype -k Return
sleep 1
echo "PHASE1 result: [$(cat /tmp/r1.txt 2>&1)]"

# Phase 2: with GTK keyboard window present
nohup python3 /tmp/gtk_kb_focus_test.py >/tmp/gtk-focus2.log 2>&1 &
sleep 5
wtype "TWO"
sleep 1
echo "PHASE2 result: [$(cat /tmp/r1.txt 2>&1)]"

grim /tmp/focus-screen2.png 2>&1
echo done
