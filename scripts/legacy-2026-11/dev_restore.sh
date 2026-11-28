rc-service mce start 2>&1 | tail -2
rc-service xorg start 2>&1 | tail -4
sleep 4
pgrep -a Xorg || echo NO_XORG
ps aux | grep -c '[h]ildon-desktop'
