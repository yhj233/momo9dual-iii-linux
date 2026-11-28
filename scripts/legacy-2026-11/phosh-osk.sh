#!/bin/bash
# phosh-osk.sh —— 在 phosh 会话里拉起 squeekboard
# 布局数据在 /usr/share/squeekboard/keyboards（已从上游 v1.21.0 补齐）
# squeekboard 注册的 dbus 名就是 sm.puri.OSK0，phosh 右下角图标直接控制它
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export HOME=/root
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

# 等 phoc 把 wayland socket 建出来
for i in $(seq 1 60); do
  [ -S /run/user/0/wayland-0 ] && break
  sleep 1
done
sleep 2

exec squeekboard
