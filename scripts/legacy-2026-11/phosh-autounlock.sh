#!/bin/bash
# phosh-autounlock.sh —— 检测到 phosh 锁屏就自动注入密码解锁
# 需在 dbus-run-session 内部启动（依赖 DBUS_SESSION_BUS_ADDRESS）
export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export HOME=/root
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

PASS=${A23_PASS:?set A23_PASS}

# 等 wayland socket 就绪
for i in $(seq 1 30); do
  [ -S /run/user/0/wayland-0 ] && break
  sleep 1
done

BS=""
for i in $(seq 1 16); do BS="$BS -k BackSpace"; done

while true; do
  a=$(gdbus call -e -d org.gnome.ScreenSaver -o /org/gnome/ScreenSaver \
        -m org.gnome.ScreenSaver.GetActive 2>/dev/null)
  case "$a" in
    *true*)
      wtype a >/dev/null 2>&1          # 唤出 Enter Passcode（会多输入一个 a）
      sleep 0.5
      wtype $BS >/dev/null 2>&1        # 清空
      sleep 0.3
      wtype -d 120 "$PASS" >/dev/null 2>&1
      sleep 0.4
      wtype -k Return >/dev/null 2>&1
      sleep 3
      ;;
  esac
  sleep 2
done
