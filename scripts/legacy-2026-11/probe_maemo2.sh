#!/bin/bash
# 用 debugfs 指定 superblock 块号读取 Maemo rootfs
IMG=/tmp/maemo.img
DBG="debugfs -b 4096 -s 33025 -R"

echo "===== 测试超块 ====="
$DBG "stats" "$IMG" 2>&1 | head -8
echo ""

echo "===== rootfs 顶层 ====="
$DBG "ls -p /" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$' | head -40
echo ""

echo "===== /usr/bin 桌面/X/播放器 ====="
$DBG "ls -p /usr/bin" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -iE 'Xorg|^X$|xinit|startx|hildon|matchbox|mplayer|vlc|totem|ffplay|mpv|sdl|xterm|xvfb|browser|media|osso|maemo' || echo "(none)"
echo ""

echo "===== /usr/bin 总数 ====="
$DBG "ls -p /usr/bin" "$IMG" 2>/dev/null | tr ',' '\n' | grep -c .
echo ""

echo "===== /usr/sbin X/DM ====="
$DBG "ls -p /usr/sbin" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -iE '^X|xdm|gdm|lightdm|nodm|xorg|hildon' || echo "(none)"
echo ""

echo "===== /usr/share/xsessions ====="
$DBG "ls -p /usr/share/xsessions" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$' || echo "(none)"
echo ""

echo "===== xorg modules drivers ====="
$DBG "ls -p /usr/lib/xorg/modules/drivers" "$IMG" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$' || echo "(none)"
echo ""

echo "===== /etc/os-release ====="
$DBG "cat /etc/os-release" "$IMG" 2>/dev/null | grep -iE 'PRETTY|VERSION|ID=' || echo "(none)"
echo ""

echo "DONE"
