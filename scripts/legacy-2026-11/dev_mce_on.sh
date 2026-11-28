rc-service mce start 2>&1 | tail -2
sleep 1
pgrep -c mce
