#!/bin/sh
echo "=== restore hildon desktop ==="
rc-service hildon-desktop start 2>&1
sleep 5
echo "=== HILDON PROC ==="
ps aux | grep -E '[h]ildon-desktop' | head -2
echo "=== DONE ==="
