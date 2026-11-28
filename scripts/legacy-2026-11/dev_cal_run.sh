rc-service mce stop 2>&1 | tail -3
sleep 2
fuser -v /dev/input/event2 2>&1 | head -5
rm -f /tmp/cal.log
nohup python3 /tmp/cal5.py > /tmp/cal.log 2>&1 &
sleep 1; cat /tmp/cal.log
