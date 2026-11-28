pkill -f /tmp/cal4.py 2>/dev/null; sleep 1
rm -f /tmp/hd.log
nohup timeout 40 hexdump -C -v /dev/input/event2 > /tmp/hd.log 2>&1 &
echo HD_STARTED; sleep 1; date
