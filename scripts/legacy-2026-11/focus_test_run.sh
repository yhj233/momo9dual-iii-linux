#!/bin/bash
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export GDK_BACKEND=wayland

pkill -f gtk_window_test.py 2>/dev/null
pkill -f gtk_kb 2>/dev/null
pkill -x foot 2>/dev/null
sleep 1

rm -f /tmp/focus-result.txt
# start foot that captures typing into a file
nohup foot -- sh -c 'cat > /tmp/focus-result.txt' >/tmp/footcap.log 2>&1 &
sleep 4
echo "foot started: $(pgrep -x foot | head -1)"

# start GTK keyboard window that does NOT accept focus
nohup python3 /tmp/gtk_kb_focus_test.py >/tmp/gtk-focus.log 2>&1 &
sleep 6

echo "=== GTK LOG ==="
grep -v dbind /tmp/gtk-focus.log 2>/dev/null | head -10
echo "=== RESULT ==="
cat /tmp/focus-result.txt 2>&1
echo "=== END ==="
