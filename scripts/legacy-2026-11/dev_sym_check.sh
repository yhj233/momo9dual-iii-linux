echo "=== current kernel WEXT symbols ==="
cat /proc/kallsyms 2>/dev/null | grep -E "wireless_send_event|iwe_stream_add_event|iwe_stream_add_point" | head -5 || echo NO_WEXT_SYMBOLS
echo "=== try load r8188eu again (current kernel) ==="
insmod /root/r8188eu.ko 2>&1; echo "insmod_rc=$?"
echo "=== try load zram ==="
insmod /root/zram.ko 2>&1; echo "zram_rc=$?"
dmesg 2>/dev/null | grep -iE "zram|r8188" | tail -8
echo "=== DONE_SYMCHECK ==="
