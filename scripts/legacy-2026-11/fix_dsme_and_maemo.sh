#!/system/bin/sh
# Run on-device via ADB root. Disables Maemo/dsme/hildon boot services so
# the default runlevel no longer blocks on `waitfordsme` and boots Lomiri only.
M=/mnt/devuan
BK="$M/root/maemo-disabled-$(busybox date +%Y%m%d-%H%M)"
busybox mkdir -p "$BK"

echo "== backup dir: $BK =="

# 1. record full default runlevel BEFORE
busybox ls -1 "$M/etc/runlevels/default/" > "$BK/default-runlevel-before.txt" 2>&1

# 2. backup dsme original + openrc dependency cache
busybox cp -a "$M/etc/init.d/dsme" "$BK/dsme.orig" 2>&1
for d in .depend.start .depend.stop; do
  busybox cp -a "$M/etc/init.d/$d" "$BK/$d" 2>&1
done

# 3. move (not delete) Maemo/dsme/hildon service links -> recoverable
for s in af-services alarmd clockd dbus-user dsme dsme-dbus dsme-thermal \
         dundee hildon-control-panel-personalisation hildon-desktop \
         hildon-env-setup ke-recv maemo-launcher mce ofono welcome; do
  if [ -e "$M/etc/runlevels/default/$s" ] || [ -L "$M/etc/runlevels/default/$s" ]; then
    busybox mv "$M/etc/runlevels/default/$s" "$BK/" 2>&1
    echo "  disabled: $s"
  fi
done

# 4. make dsme script a complete no-op, in case anything still sources it
busybox cat > "$M/etc/init.d/dsme" <<'EOF'
#!/sbin/openrc-run

depend() {
    after bootmisc rsyslog
}

start() { return 0; }
start_post() { return 0; }
stop() { return 0; }
EOF
busybox chmod 755 "$M/etc/init.d/dsme"

# 5. drop stale openrc dependency cache so it regenerates on next boot
busybox rm -f "$M/etc/init.d/.depend.start" "$M/etc/init.d/.depend.stop"

busybox sync
echo "== DONE. Remaining default runlevel: =="
busybox ls -1 "$M/etc/runlevels/default/" 2>&1
