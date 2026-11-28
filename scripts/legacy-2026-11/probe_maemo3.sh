#!/bin/bash
IMG=/tmp/maemo_rootfs.img
D() { debugfs -R "$1" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$'; }

echo "===== /usr/bin 桌面/X/播放器/浏览器 ====="
D "ls -p /usr/bin" | grep -iE 'Xorg|^X |xinit|startx|hildon|matchbox|mplayer|vlc|totem|ffplay|mpv|sdl|xterm|xvfb|browser|media|osso|maemo|microb|xul|firefox|clutter' | head -50
echo ""
echo "===== /usr/bin 总数 ====="
D "ls -p /usr/bin" | wc -l
echo ""
echo "===== /usr/sbin X/DM 相关 ====="
D "ls -p /usr/sbin" | grep -iE '^X|xdm|gdm|lightdm|nodm|xorg|hildon|dm$|display' | head -30
echo ""
echo "===== /usr/share/xsessions ====="
D "ls -p /usr/share/xsessions" | head -20
echo ""
echo "===== xorg drivers ====="
D "ls -p /usr/lib/xorg/modules/drivers" | head -20
echo ""
echo "===== /usr/bin 里 x 开头全部 ====="
D "ls -p /usr/bin" | grep -iE '^x' | head -40
echo ""
echo "===== /etc/os-release ====="
debugfs -R "cat /etc/os-release" "$IMG" 2>/dev/null | grep -iE 'PRETTY|VERSION|ID=|NAME=' | head -8
echo ""
echo "===== /usr/bin/hildon-desktop 是否存在 ====="
debugfs -R "stat /usr/bin/hildon-desktop" "$IMG" 2>&1 | grep -iE 'Inode|Size|not found' | head -3
echo ""
echo "===== /usr/bin 前40 抽样 ====="
D "ls -p /usr/bin" | head -40
echo ""
echo "DONE"
