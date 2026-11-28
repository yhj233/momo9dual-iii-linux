#!/bin/sh
echo "=== restarting xorg ==="
rc-service xorg restart 2>&1
echo "=== rc=$? ==="
sleep 3
echo "=== X PROC ==="
ps aux | grep -E '[X]org' | head -3
echo "=== RESTART_DONE ==="
