#!/bin/sh
# Enlightenment (E22) X 会话
# 由 /etc/init.d/xsession 在 /etc/x-session-mode 内容为 enlightenment 时调用
# 回退：rm /etc/x-session-mode && rc-update add hildon-desktop default && reboot

export DISPLAY=:0
export HOME=/home/user
export USER=user

XDG_DIR=/tmp/xdg-runtime-user
[ -d "$XDG_DIR" ] || {
    mkdir -p "$XDG_DIR"
    chown user:user "$XDG_DIR"
}
chmod 700 "$XDG_DIR"
export XDG_RUNTIME_DIR="$XDG_DIR"

# EFL 渲染后端：gl = 走 lima/Mali-400 硬件加速；不稳可改 software_x11
export ECORE_EVAS_ENGINE="${ECORE_EVAS_ENGINE:-gl}"

# 触屏相关
export ELM_TOUCH=1

# E 的配置目录 ~/.e 由 E 自己创建
exec /usr/bin/enlightenment
