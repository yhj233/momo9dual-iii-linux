#!/bin/sh
echo "=== /etc/init.d/xorg ==="
cat /etc/init.d/xorg
echo "=== /tmp/Xorg.0.log tail ==="
tail -30 /tmp/Xorg.0.log 2>/dev/null
echo "=== DONE ==="
