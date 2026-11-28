#!/bin/sh
set -x
DRI=/usr/lib/arm-linux-gnueabihf/dri
cd $DRI || exit 1
# fat binary: all *_dri.so share one inode. Add the missing kmsro driver names
# so simpledrm KMS card can bind to Lima renderer instead of falling back to llvmpipe.
[ -e simpledrm_dri.so ] || ln lima_dri.so simpledrm_dri.so
[ -e kmsro_dri.so ] || ln lima_dri.so kmsro_dri.so
ls -li $DRI/simpledrm_dri.so $DRI/kmsro_dri.so $DRI/lima_dri.so
echo "=== KMSRO_ADDED ==="
