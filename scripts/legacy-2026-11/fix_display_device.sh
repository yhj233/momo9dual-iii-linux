#!/bin/sh
# 修复 Maemo 桌面显示：禁用 DPMS 黑屏 + 强制 fbdev 驱动 + 默认 800x480
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null || { echo "MOUNT FAIL"; exit 1; }

mkdir -p /mnt/extroot/etc/X11

cat > /mnt/extroot/etc/X11/xorg.conf <<'XEOF'
Section "Monitor"
    Identifier "Default Monitor"
    Option "DPMS" "false"
EndSection

Section "Device"
    Identifier "FBDEV"
    Driver "fbdev"
    Option "fbdev" "/dev/fb0"
EndSection

Section "Screen"
    Identifier "Default Screen"
    Device "FBDEV"
    Monitor "Default Monitor"
    DefaultDepth 24
    SubSection "Display"
        Depth 24
        Modes "800x480"
    EndSubSection
EndSection

Section "ServerLayout"
    Identifier "Default Layout"
    Screen "Default Screen"
EndSection

Section "ServerFlags"
    Option "BlankTime" "0"
    Option "StandbyTime" "0"
    Option "SuspendTime" "0"
    Option "OffTime" "0"
EndSection
XEOF

echo "=== xorg.conf 已写入 ==="
cat /mnt/extroot/etc/X11/xorg.conf

# 同时修改 xorg init 脚本，加 -dpms -s 0 参数确保禁用屏保
cp /mnt/extroot/etc/init.d/xorg /mnt/extroot/etc/init.d/xorg.bak 2>/dev/null
sed -i 's|XORG_OPTIONS="-logfile|XORG_OPTIONS="-dpms -s 0 -logfile|' /mnt/extroot/etc/init.d/xorg 2>/dev/null
echo ""
echo "=== 改后 xorg init ==="
grep XORG_OPTIONS /mnt/extroot/etc/init.d/xorg

sync
umount /mnt/extroot 2>/dev/null
echo DONE
