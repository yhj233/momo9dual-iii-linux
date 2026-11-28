#!/system/bin/sh
# 深度探测：X11/SDL/视频/包管理/framebuffer 工具
R=/mnt/extroot
mkdir -p $R
mount -t ext4 /dev/block/mmcblk0p2 $R || { echo "挂载失败"; exit 1; }

echo "===== A. dpkg 已装包 (X/SDL/视频/图形相关) ====="
$R/usr/bin/dpkg -l 2>/dev/null | grep -iE 'xserver|xorg|x11|sdl|weston|wayland|mesa|lima|ffmpeg|mplayer|vlc|fbset|tslib|directfb|pixman|cairo' || echo "(dpkg 无匹配或不可用)"

echo ""
echo "===== B. /usr/bin 里所有 x/X/fb/wayland/sdl/播放器 相关 ====="
ls $R/usr/bin/ 2>/dev/null | grep -iE '^x|^X|fb|wayland|weston|sdl|mplayer|ffplay|vlc|mpv|xine|totem|eog|gst-' | head -100

echo ""
echo "===== C. /usr/sbin 相关 ====="
ls $R/usr/sbin/ 2>/dev/null | grep -iE '^X|xorg|fb|gdm|lightdm|sdl' | head -50

echo ""
echo "===== D. X 库与 server 二进制 ====="
ls -la $R/usr/lib/xorg/ 2>/dev/null || echo "(无 /usr/lib/xorg)"
echo "--- Xorg/Xfbdev 二进制搜索 ---"
find $R/usr -maxdepth 3 -type f \( -name 'Xorg' -o -name 'X' -o -name 'Xfbdev' -o -name 'Xvfb' -o -name 'startx' -o -name 'xinit' \) 2>/dev/null | head -30

echo ""
echo "===== E. SDL / 图形库 ====="
ls $R/usr/lib/arm-linux-gnueabihf/libSDL* 2>/dev/null || echo "(无 SDL1)"
ls $R/usr/lib/arm-linux-gnueabihf/libEGL* $R/usr/lib/arm-linux-gnueabihf/libGLES* 2>/dev/null || echo "(无 EGL/GLES)"
ls $R/usr/lib/arm-linux-gnueabihf/libdrm* 2>/dev/null || echo "(无 libdrm)"

echo ""
echo "===== F. 视频/音频播放器 ====="
for f in mplayer ffplay ffmpeg mpv vlc omxplayer xine mpg123; do
  [ -e "$R/usr/bin/$f" ] && echo "有: $f"
done

echo ""
echo "===== G. framebuffer/控制台工具 ====="
for f in fbset fbi fbcat con2fbmap chvt openvt setterm; do
  [ -e "$R/usr/bin/$f" ] || [ -e "$R/bin/$f" ] || [ -e "$R/usr/sbin/$f" ] && echo "有: $f"
done

echo ""
echo "===== H. 包管理器 / 源 / 网络工具 ====="
for f in apt apt-get dpkg wget curl busybox; do
  [ -e "$R/usr/bin/$f" ] && echo "有: /usr/bin/$f"
done
echo "--- sources.list ---"
cat $R/etc/apt/sources.list 2>/dev/null | grep -v '^#' | grep -v '^$' | head -20 || echo "(无 sources.list)"

echo ""
echo "===== I. /usr/bin 文件总数 ====="
ls $R/usr/bin/ 2>/dev/null | wc -l

echo ""
echo "===== J. /bin 内容(前80) ====="
ls $R/bin/ 2>/dev/null | head -80

echo ""
echo "===== K. root shadow ====="
grep '^root:' $R/etc/shadow 2>/dev/null || echo "(无 shadow 或无权限读)"

echo ""
echo "===== L. systemd 服务里和 getty/X 相关的 ====="
ls $R/etc/systemd/system/ 2>/dev/null | grep -iE 'getty|x|xorg|display|lightdm' | head -30 || echo "(无)"

sync
umount $R 2>/dev/null
echo "DONE2"
