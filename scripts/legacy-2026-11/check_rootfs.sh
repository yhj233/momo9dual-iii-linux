#!/system/bin/sh
# 探测 SD 卡 rootfs 中的 X11 / 触控组件，为自动启动桌面做准备
echo "===== 1. 分区表 /proc/partitions ====="
cat /proc/partitions

echo ""
echo "===== 2. mmcblk 设备节点 ====="
ls -l /dev/block/mmcblk* 2>/dev/null

echo ""
echo "===== 3. 挂载 p2 到 /mnt/extroot ====="
mkdir -p /mnt/extroot
MOUNTED=""
for dev in /dev/block/mmcblk1p2 /dev/block/mmcblk0p2 /dev/block/mmcblk1p1 /dev/block/mmcblk0p1; do
  if [ -e "$dev" ]; then
    if mount -t ext4 "$dev" /mnt/extroot 2>/dev/null; then
      echo "OK: 挂载 $dev -> /mnt/extroot"
      MOUNTED="$dev"
      break
    else
      echo "FAIL: $dev 不是 ext4 或挂载失败"
    fi
  fi
done

if [ -z "$MOUNTED" ]; then
  echo "!!! 所有候选设备都挂载失败，检查 SD 卡是否在位"
  exit 1
fi

echo ""
echo "===== 4. rootfs 顶层目录 ====="
ls /mnt/extroot

echo ""
echo "===== 5. X server / xinit 组件 ====="
for f in usr/bin/Xorg usr/bin/X usr/bin/Xfbdev usr/bin/startx usr/bin/xinit usr/bin/xauth usr/bin/Xvfb; do
  [ -e "/mnt/extroot/$f" ] && echo "有: $f"
done

echo ""
echo "===== 6. 窗口管理器候选 ====="
ls /mnt/extroot/usr/bin/ 2>/dev/null | grep -iE 'openbox|matchbox|fluxbox|blackbox|icewm|jwm|twm|xfwm|metacity|mutter|kwin|awesome|dwm' || echo "(未在 /usr/bin 找到常见 WM)"

echo ""
echo "===== 7. X11 配置目录 ====="
ls -la /mnt/extroot/etc/X11/ 2>/dev/null || echo "(无 /etc/X11)"

echo ""
echo "===== 8. xorg.conf 内容（若存在） ====="
cat /mnt/extroot/etc/X11/xorg.conf 2>/dev/null || echo "(无 xorg.conf)"

echo ""
echo "===== 9. 输入/触控相关文件 ====="
ls /mnt/extroot/usr/share/X11/xorg.conf.d/ 2>/dev/null || echo "(无 xorg.conf.d)"
ls /mnt/extroot/usr/bin/ 2>/dev/null | grep -iE 'xinput|xcalib|ts_calibrate|evtest' || echo "(无 xinput/校准工具)"

echo ""
echo "===== 10. /etc/passwd root 行 ====="
grep '^root:' /mnt/extroot/etc/passwd 2>/dev/null

echo ""
echo "===== 11. inittab（若存在） ====="
cat /mnt/extroot/etc/inittab 2>/dev/null | head -30 || echo "(无 inittab)"

echo ""
echo "===== 12. /sbin/init 与 bash 信息 ====="
ls -l /mnt/extroot/sbin/init /mnt/extroot/bin/bash 2>/dev/null

echo ""
echo "===== 完成，卸载 ====="
sync
umount /mnt/extroot 2>/dev/null
echo "DONE"
