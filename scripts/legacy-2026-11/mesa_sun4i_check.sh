DRI=/usr/lib/arm-linux-gnueabihf/dri
echo "=== dri drivers ==="
ls -l "$DRI"/*sun4i* "$DRI"/*lima* 2>/dev/null
echo "=== sun4i strings in fat binary (kmsro support?) ==="
FAT=$(ls "$DRI"/sun4i-drm_dri.so 2>/dev/null | head -1)
[ -z "$FAT" ] && FAT=$(ls "$DRI"/*_dri.so 2>/dev/null | head -1)
echo "FAT=$FAT"
grep -a -o -E 'sun4i[^[:space:]]{0,30}|kmsro|simpledrm|allwinner,sun8i-a23-display-engine| drm_mode_create' "$FAT" 2>/dev/null | sort -u | head -30
echo "=== count sun4i hits ==="
grep -a -c 'sun4i' "$FAT" 2>/dev/null
echo "=== DONE_MESA_SUN4I ==="
