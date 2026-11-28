#!/bin/sh
DRI=/usr/lib/arm-linux-gnueabihf/dri/lima_dri.so
echo "=== simpledrm string present? ==="
grep -aoc 'simpledrm' $DRI || echo 0
echo "=== simple-framebuffer present? ==="
grep -aoc 'simple-framebuffer' $DRI || echo 0
echo "=== kmsro present? ==="
grep -aoc 'kmsro' $DRI || echo 0
echo "=== lima present? ==="
grep -aoc 'lima' $DRI || echo 0
echo "=== sun4i-drm present? ==="
grep -aoc 'sun4i-drm' $DRI || echo 0
echo "=== meson/vc4 (known kmsro) ==="
grep -aoc 'meson' $DRI || echo 0
echo "=== DONE ==="
