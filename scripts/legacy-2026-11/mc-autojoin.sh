#!/bin/sh
# 无人值守进世界：主菜单 -> Singleplayer -> 选世界 -> Play -> 开 F3 -> 抓图
# 这台机器没有键盘鼠标，全靠 XTest 注入；坐标是 800x480 全屏下量出来的。
set -u
MC=/opt/mc
OUT=${1:-/tmp/fps.raw}

sleep 3
python3 $MC/mc-input.py click 400 238      # Singleplayer
sleep 5
python3 $MC/mc-input.py click 240 185      # 选中 "New World"
sleep 2
python3 $MC/mc-input.py click 240 393      # Play Selected World
sleep 32
python3 $MC/mc-input.py key F3             # 打开调试屏
sleep 6
python3 $MC/mc-grab.py "$OUT"
echo AUTOJOIN_DONE
