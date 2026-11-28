#!/system/bin/sh
# Run inside Android root shell. Finds the SD card's ext4 root partition,
# mounts it, and replaces etc/init.d/dsme with a no-op so boot won't deadlock.
# The real dsme binary and all Maemo files stay intact - reversible.
su
set -e

echo "=== candidate block devices ==="
ls -l /dev/block/mmcblk* 2>/dev/null | head -30
echo

# Try common SD-card nodes. The Devuan root is the ext4 partition on the SD.
# On this tablet Android boots from eMMC and SD is usually mmcblk1.
MNT=/mnt/devuan_sd
mkdir -p $MNT

CANDIDATES="
/dev/block/mmcblk1p2
/dev/block/mmcblk1p1
/dev/block/mmcblk0p2
/dev/block/mmcblk0p1
/dev/block/sdcard/p2
/dev/block/sdcard/p1
"

MOUNTED=""
for dev in $CANDIDATES; do
    [ -e "$dev" ] || continue
    echo "trying $dev ..."
    if mount -t ext4 -o rw "$dev" $MNT 2>/dev/null; then
        if [ -f "$MNT/etc/init.d/dsme" ]; then
            MOUNTED="$dev"
            echo "FOUND Devuan root at $dev"
            break
        else
            umount $MNT 2>/dev/null
        fi
    fi
done

if [ -z "$MOUNTED" ]; then
    echo "FAILED: no Devuan ext4 root found."
    echo "Run 'ls -l /dev/block/mmcblk*' and edit CANDIDATES."
    exit 1
fi

# Backup original dsme script on the card, then install the no-op version.
cp -a "$MNT/etc/init.d/dsme" "$MNT/etc/init.d/dsme.bak-androidfix" 2>/dev/null || true
cat > "$MNT/etc/init.d/dsme" <<'DSME'
#!/sbin/openrc-run
# Patched from Android: dsme disabled, Lomiri is the only desktop.
# start_post returns immediately to avoid waitfordsme boot deadlock.
depend() {
	after bootmisc rsyslog
}
start() {
	return 0
}
start_post() {
	return 0
}
stop() {
	return 0
}
DSME
chmod 755 "$MNT/etc/init.d/dsme"
sync

echo "=== patched dsme ==="
cat "$MNT/etc/init.d/dsme" | head -20
echo
echo "DONE. Now: umount $MNT ; reboot"
echo "After reboot the tablet should boot straight to Lomiri."
