#!/bin/sh
# 切换 Xorg 从 fbdev(软件) 到 modesetting+glamor(Lima GPU)
set -x
cd /etc/X11/xorg.conf.d || exit 1

# 备份现有 fbdev 配置（保留可回退）
if [ -f 99-fbdev.conf ] && [ ! -f 99-fbdev.conf.bakgpu ]; then
  cp 99-fbdev.conf 99-fbdev.conf.bakgpu
fi
# 禁用 fbdev DDX：移走配置
[ -f 99-fbdev.conf ] && mv 99-fbdev.conf 99-fbdev.conf.disabled

# 写 modesetting 配置（simpledrm 提供 KMS connector，glamor 用 Lima render node）
cat > 20-modesetting.conf <<'EOF'
Section "Device"
    Identifier "modesetting"
    Driver "modesetting"
    Option "AccelMethod" "glamor"
    Option "DRI" "3"
EndSection
EOF

echo "=== configs now ==="
ls -la /etc/X11/xorg.conf.d/
echo "=== 20-modesetting.conf ==="
cat 20-modesetting.conf
echo "=== SWITCH_PREPARED ==="
