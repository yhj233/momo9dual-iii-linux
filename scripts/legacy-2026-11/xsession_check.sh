#!/bin/sh
echo "=== hildon procs (all) ==="
ps -eo user,pid,comm,args | grep -i hildon | grep -v grep | head -15
echo "=== xsession init ==="
cat /etc/init.d/xsession 2>/dev/null | grep -iE 'hildon|start|launch|su ' | head -25
echo "=== stamp ==="
ls -l /tmp/hildon-desktop/ 2>/dev/null
echo "=== ACT_DEAD? ==="
ls -l /tmp/ACT_DEAD 2>/dev/null || echo "no ACT_DEAD (good)"
echo "=== DONE ==="
