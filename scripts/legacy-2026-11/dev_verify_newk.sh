echo "=== KERNEL ==="
uname -a
echo "=== FEATURES in kernel (built-in) ==="
grep -E "CONFIG_(ZRAM|ZSMALLOC|WIRELESS_EXT|CFG80211_WEXT|R8188EU)=" /proc/config.gz 2>/dev/null || zcat /proc/config.gz 2>/dev/null | grep -E "^CONFIG_(ZRAM|ZSMALLOC|WIRELESS_EXT|CFG80211_WEXT|R8188EU)="
echo "=== WEXT symbols ==="
cat /proc/kallsyms 2>/dev/null | grep -wE "wireless_send_event|iwe_stream_add_event" | head -3 || echo NO
echo "=== ZRAM device ==="
ls -la /dev/zram0 2>/dev/null || echo "no /dev/zram0 (insmod needed if module)"
echo "=== LOAD r8188eu MODULE ==="
insmod /root/r8188eu.ko 2>&1; echo "insmod_rc=$?"
sleep 3
echo "=== WLAN0 ==="
ip link show wlan0 2>&1 | head -3
echo "=== DMESG ==="
dmesg 2>/dev/null | grep -iE "r8188|8188e|wlan0|usb 2-1" | tail -15
echo "=== DONE_VERIFY_NEWK ==="
