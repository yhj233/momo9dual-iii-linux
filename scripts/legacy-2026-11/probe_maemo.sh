#!/bin/bash
# 在 WSL root 下运行：挂载 Maemo rootfs 分区并检查桌面组件
set -e
OFF=135266304
IMG=/tmp/maemo.img
LO=$(losetup -f --show -o $OFF "$IMG")
echo "loop device: $LO"
echo ""
echo "===== rootfs 顶层 ====="
debugfs -R "ls -p /" "$LO" 2>/dev/null | grep -v '^$' | tr '\n' ' '
echo ""
echo ""
echo "===== /usr/bin 桌面/X/播放器 组件 ====="
debugfs -R "ls -p /usr/bin" "$LO" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -iE 'Xorg|^X$|xinit|startx|hildon|matchbox|mplayer|vlc|totem|ffplay|mpv|sdl|xterm|xvfb|xxd|win' || echo "(none)"
echo ""
echo "===== /usr/bin 总数 ====="
debugfs -R "ls -p /usr/bin" "$LO" 2>/dev/null | tr ',' '\n' | grep -c . || echo "?"
echo ""
echo "===== /usr/sbin X/DM ====="
debugfs -R "ls -p /usr/sbin" "$LO" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -iE '^X|xdm|gdm|lightdm|nodm|xorg' || echo "(none)"
echo ""
echo "===== /usr/share/xsessions ====="
debugfs -R "ls -p /usr/share/xsessions" "$LO" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$' || echo "(none)"
echo ""
echo "===== /etc/X11 ====="
debugfs -R "ls -p /etc/X11" "$LO" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$' || echo "(none)"
echo ""
echo "===== /usr/lib/xorg/modules/drivers ====="
debugfs -R "ls -p /usr/lib/xorg/modules/drivers" "$LO" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -v '^$' || echo "(none)"
echo ""
echo "===== /usr/bin/hildon* /usr/bin/*-desktop ====="
debugfs -R "ls -p /usr/bin" "$LO" 2>/dev/null | tr ',' '\n' | sed 's/^ *//' | grep -iE 'hildon|desktop|osso|maemo|fremantle|browser|media' || echo "(none)"
echo ""
echo "===== /etc/os-release ====="
debugfs -R "cat /etc/os-release" "$LO" 2>/dev/null | grep -iE 'PRETTY|VERSION|ID=' || echo "(none)"
echo ""
echo "===== /sbin/init 链接 ====="
debugfs -R "stat /sbin/init" "$LO" 2>/dev/null | grep -iE 'Fast link|Size' || echo "(none)"

losetup -d "$LO"
echo ""
echo "DONE"
