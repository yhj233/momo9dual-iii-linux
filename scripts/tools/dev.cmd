IF=$(ls /sys/class/net/ | grep '^wl' | head -1); echo IF=$IF
[ -d /sys/module/r8188eu ] || insmod /root/r8188eu.ko 2>/dev/null
ip link set $IF up 2>/dev/null
(wpa_supplicant -i $IF -c /root/.wifi/wpa.conf -D wext >/tmp/wpa.log 2>&1 </dev/null &)
sleep 7
dhclient -v $IF >/tmp/dh.log 2>&1
ip -4 addr show $IF | grep inet
