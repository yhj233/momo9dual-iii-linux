#!/bin/sh
echo "=== GLX/DRI/DRM lines ==="
grep -iE 'glamor|DRI3|DRI2|simpledrm|card1|card0|renderD|modesetting|drmOpen|drm mode|drm:|Modesetting|GLX|egl|GBM' /tmp/Xorg.0.log | head -80
echo "=== ERRORS/WARNINGS ==="
grep -iE '\(EE\)|\(WW\)' /tmp/Xorg.0.log | head -40
echo "=== DONE ==="
