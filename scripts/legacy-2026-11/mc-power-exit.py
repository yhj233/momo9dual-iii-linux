#!/usr/bin/env python3
"""监听电源键：按一下就把 Minecraft 结束掉，让启动器回到桌面。

平板上没有键盘，也没有窗口管理器，游戏里退不出来，所以用物理电源键当退出键。
（AXP221 的电源键走 input 子系统，事件码 KEY_POWER=116。）

只监听按键，短按退出；长按照旧由 PMIC 处理（电源管理没接管，不会误关机）。
"""
import glob
import os
import select
import struct
import subprocess
import sys

KEY_POWER = 116
EV_KEY = 1
FMT = "IIHHi"          # 32 位 ARM 的 struct input_event
SIZE = struct.calcsize(FMT)

fds = {}
for path in glob.glob("/dev/input/event*"):
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
        fds[fd] = path
    except OSError:
        continue

if not fds:
    sys.exit("no input devices")

print("watching:", ",".join(sorted(fds.values())), flush=True)

while True:
    ready, _, _ = select.select(list(fds), [], [], 1.0)
    for fd in ready:
        try:
            data = os.read(fd, SIZE * 32)
        except OSError:
            continue
        for off in range(0, len(data) - SIZE + 1, SIZE):
            _, _, etype, code, value = struct.unpack(FMT, data[off:off + SIZE])
            if etype == EV_KEY and code == KEY_POWER and value == 1:
                print("power key -> terminating Minecraft", flush=True)
                subprocess.call(["pkill", "-x", "java"])
                sys.exit(0)
