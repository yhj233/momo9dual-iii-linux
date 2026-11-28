echo "=== 1 mce_on ==="
dbus-send --system --type=method_call --dest=com.nokia.mce /com/nokia/mce/request com.nokia.mce.request.req_display_state_on 2>&1 | head -3
echo "=== 2 backlight ==="
cat /sys/class/backlight/backlight/brightness
echo 10 > /sys/class/backlight/backlight/brightness
cat /sys/class/backlight/backlight/brightness
echo "=== 3 xset ==="
su user -c "DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xset dpms force on" 2>&1
su user -c "DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xrefresh" 2>&1
echo "=== 4 state ==="
dbus-send --system --print-reply --dest=com.nokia.mce /com/nokia/mce/request com.nokia.mce.request.get_display_state 2>&1 | head -6
echo "=== 5 fbblank ==="
cat /sys/class/graphics/fb0/blank 2>&1
