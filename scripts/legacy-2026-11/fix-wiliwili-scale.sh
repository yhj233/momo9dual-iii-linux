#!/bin/sh
# 让布局基准宽度可随时调：读 /root/.wiliwili-base-width，缺省 960。
# 数值越大 -> windowScale = 800/基准 越小 -> 元素越小、一屏内容越多。
set -e
python3 - <<'PY'
p = '/usr/local/bin/wiliwili-kms'
s = open(p).read()
old = '''# UI 布局基准宽度：borealis 默认按 1280 布局，800 宽屏会压到 62.5%，字发虚。
# 800 => windowScale = 1.0（元素最大、字最清楚），实测观感最好。
export WILIWILI_BASE_WIDTH=${WILIWILI_BASE_WIDTH:-800}'''
new = '''# UI 布局基准宽度：borealis 默认按 1280 布局。
# windowScale = 屏宽 / 基准，所以基准越大元素越小、一屏内容越多。
#   800  -> 1.00（元素最大、字最清楚，但内容少）
#   960  -> 0.83（当前默认，元素小一号）
#   1280 -> 0.625（设计原生比例，字最虚）
# 想临时试别的值：echo 880 > /root/.wiliwili-base-width
UIW=$(cat /root/.wiliwili-base-width 2>/dev/null)
export WILIWILI_BASE_WIDTH=${WILIWILI_BASE_WIDTH:-${UIW:-960}}'''
if old not in s:
    raise SystemExit('pattern not found')
open(p, 'w').write(s.replace(old, new))
print('patched wiliwili-kms')
PY
sh -n /usr/local/bin/wiliwili-kms && echo SYNTAX_OK
grep -n 'WILIWILI_BASE_WIDTH\|UIW=' /usr/local/bin/wiliwili-kms
