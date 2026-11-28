set -e
echo "=== BEFORE ==="
grep -n "^Modules" /etc/mce/mce.ini.d/99-user.ini
cp /etc/mce/mce.ini.d/99-user.ini /etc/mce/mce.ini.d/99-user.ini.bak
cat > /etc/mce/mce.ini.d/99-user.ini <<'EOF'
# Override: no display control at all (no dim / no blank / no lock)
[Modules]
Modules=rtconf-gconf;lock-devlock;power-dsme;battery-upower;alarm;callstate;state-dbus
[TKLock]
BlankImmediately=0
DimImmediately=0
DimDelay=0
[LockGeneric]
Autolock=0
AutolockTimout=0
[Battery]
DimToBlankTimeout=0
[Display]
DimToBlankTimeout=0
[DisplayBrightness]
Dim=100
EOF
echo "=== AFTER ==="
cat /etc/mce/mce.ini.d/99-user.ini
echo "=== SILEAD_SVC ==="
cat /etc/init.d/silead-reprobe
