#!/bin/sh
# 修两处：phosh 重启时必须丢掉 Wayland 会话环境变量，否则 phoc 会选 wayland 后端。
set -e

K=/usr/local/bin/wiliwili-kms
cp -a "$K" "$K.bak-env"
python3 - "$K" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = '  setsid /usr/local/bin/phosh-start >/tmp/phosh-relaunch.log 2>&1 < /dev/null &'
new = '  setsid env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root /usr/local/bin/phosh-start >/tmp/phosh-relaunch.log 2>&1 < /dev/null &'
if old not in s:
    sys.exit('pattern not found in wiliwili-kms')
open(p, 'w').write(s.replace(old, new))
print('patched wiliwili-kms')
PY

P=/usr/local/bin/phosh-start
cp -a "$P" "$P.bak-env"
python3 - "$P" <<'PY'
import sys
p = sys.argv[1]
lines = open(p).read().split('\n')
out = []
done = False
for l in lines:
    out.append(l)
    if not done and l.startswith('export WLR_RENDERER='):
        out.append('unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY')
        done = True
if not done:
    sys.exit('WLR_RENDERER line not found in phosh-start')
open(p, 'w').write('\n'.join(out))
print('patched phosh-start')
PY

sh -n "$P"
echo SYNTAX_OK
grep -n 'unset WAYLAND_DISPLAY' "$P"
grep -n 'phosh-start' "$K"
