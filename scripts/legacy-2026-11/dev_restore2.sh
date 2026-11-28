rc-service xorg restart 2>&1 | tail -6
sleep 6
pgrep -a Xorg || echo NO_XORG
ps aux | grep -c '[h]ildon-desktop'
cat /sys/class/backlight/backlight/brightness
