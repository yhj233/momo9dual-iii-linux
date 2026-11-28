#!/bin/sh
# 给两处 insmod 加存在性判断：模块已加载时不再重复 insmod。
# 重复 insmod 会让内核每次打一条
#   "r8188eu: module is from the staging directory, the quality is unknown, you have been warned."
# 虽然无害，但 dmesg 会被刷满，看着像出事。
set -e
python3 - <<'PY'
import io

targets = [
    ('/etc/init.d/wifi-load',
     '      insmod /root/r8188eu.ko 2>/dev/null',
     '      [ -d /sys/module/r8188eu ] || insmod /root/r8188eu.ko 2>/dev/null'),
    ('/usr/local/bin/phosh-start',
     'insmod /root/r8188eu.ko; sleep 3',
     '[ -d /sys/module/r8188eu ] || insmod /root/r8188eu.ko; sleep 3'),
]

for path, old, new in targets:
    s = open(path).read()
    if new in s:
        print('already patched:', path)
        continue
    if old not in s:
        print('SKIP (pattern not found):', path)
        continue
    open(path, 'w').write(s.replace(old, new))
    print('patched:', path)
PY
sh -n /etc/init.d/wifi-load && sh -n /usr/local/bin/phosh-start && echo SYNTAX_OK
grep -n 'sys/module/r8188eu' /etc/init.d/wifi-load /usr/local/bin/phosh-start
