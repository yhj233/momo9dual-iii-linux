python3 - <<'PY'
p = '/etc/init.d/silead-reprobe'
s = open(p).read()
if 'backlight/brightness' not in s:
    s = s.replace('start() {\n', 'start() {\n\techo 10 > /sys/class/backlight/backlight/brightness 2>/dev/null\n', 1)
    open(p, 'w').write(s)
    print('patched silead-reprobe: set backlight at boot')
else:
    print('already patched')
PY
grep -n -A3 "^start()" /etc/init.d/silead-reprobe
echo "=== MCE_SVC ==="; ls /etc/init.d/ | grep -i mce
