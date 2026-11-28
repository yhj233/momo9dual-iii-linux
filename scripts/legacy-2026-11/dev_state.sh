uptime
pgrep -a Xorg | head -1 || echo NO_XORG
ps aux | grep -c "[h]ildon-desktop"
cat /sys/class/backlight/backlight/brightness
