#!/bin/sh
echo "=== all user/hildon procs ==="
ps aux | grep -iE 'hildon|user ' | head -15
echo "=== hildon init script ==="
cat /etc/init.d/hildon-desktop 2>/dev/null | head -40
echo "=== try manual as user, capture err ==="
su user -c 'DISPLAY=:0 timeout 6 hildon-desktop' 2>&1 | head -25
echo "=== DONE ==="
