#!/bin/sh
# 验证 NM 独占网卡：先杀干净 icd2/wpa/NM，再按 "chroot wpa -u -> NM" 顺序起
R=/opt/phosh/rootfs
IF=wlx007e0e0849e6
LOG=/root/net-result.txt

echo "start $(date)" > $LOG

pkill -x icd2 2>/dev/null
pkill -x wpa_supplicant 2>/dev/null
pkill -x NetworkManager 2>/dev/null
sleep 3

mkdir -p $R/run/wpa_supplicant $R/run/NetworkManager
mountpoint -q $R/run/dbus || mount --bind /run/dbus $R/run/dbus
ifconfig $IF up 2>/dev/null
sleep 1

echo "-- start wpa(-u) --" >> $LOG
chroot $R /usr/sbin/wpa_supplicant -u -s -B -i $IF -D wext -c /root/wpa.conf >> $LOG 2>&1
sleep 4
pgrep -a wpa_supplicant >> $LOG 2>&1

echo "-- start NM --" >> $LOG
setsid chroot $R /usr/sbin/NetworkManager --no-daemon > /tmp/nm.log 2>&1 < /dev/null &
sleep 28

{
  echo "== ip =="
  ip -br a
  echo "== route =="
  ip route | head -4
  echo "== nmcli state =="
  chroot $R nmcli -t -f STATE general 2>&1
  echo "== nmcli device =="
  chroot $R nmcli -t -f DEVICE,STATE,CONNECTION device 2>&1
  echo "== iwconfig =="
  iwconfig $IF 2>&1 | head -4
  echo "== nm log tail =="
  tail -6 /tmp/nm.log 2>&1
  echo "done $(date)"
} >> $LOG 2>&1
