#!/bin/bash
IMG=/tmp/maemo_rootfs.img
D() { debugfs -R "$1" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$'; }

echo "===== /lib/firmware 里的触控固件 ====="
D "ls -p /lib/firmware" | grep -iE 'gsl|silead|x680|1680|1688' | head -30
echo "--- /lib/firmware/silead 目录 ---"
D "ls -p /lib/firmware/silead" | head -30
echo ""
echo "===== /etc/X11 内容 ====="
D "ls -p /etc/X11" | head -30
echo "--- xorg.conf 内容（若存在）---"
debugfs -R "cat /etc/X11/xorg.conf" "$IMG" 2>/dev/null | head -60
echo ""
echo "===== /usr/share/hildon-desktop 存在? ====="
D "ls -p /usr/share/hildon-desktop" | head -10
echo ""
echo "===== /etc/init.d 里 X/hildon 启动脚本 ====="
D "ls -p /etc/init.d" | grep -iE 'x|hildon|hildon-desktop|display|dm' | head -30
echo ""
echo "===== /etc/rc2.d 启动链接 ====="
D "ls -p /etc/rc2.d" | grep -iE 'x|hildon|display' | head -30
echo ""
echo "===== /usr/bin/Xorg 是脚本还是二进制(274字节疑为wrapper) ====="
debugfs -R "cat /usr/bin/Xorg" "$IMG" 2>/dev/null | head -30
echo ""
echo "===== /etc/passwd root ====="
debugfs -R "cat /etc/passwd" "$IMG" 2>/dev/null | grep '^root:'
echo ""
echo "===== /etc/os-release 全内容 ====="
debugfs -R "cat /etc/os-release" "$IMG" 2>/dev/null | head -20
echo ""
echo "DONE"
