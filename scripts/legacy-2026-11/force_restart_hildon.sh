#!/bin/sh
echo "=== force restart hildon-desktop ==="
rc-service hildon-desktop stop 2>&1
sleep 2
rc-service hildon-desktop start 2>&1
sleep 6
echo "=== HILDON PROC ==="
ps aux | grep -E '[h]ildon-desktop' | head -3
echo "=== DONE ==="
