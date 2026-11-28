echo "=== GCONF_TOOL ==="; command -v gconftool-2 || echo NO
echo "=== DISPLAY_KEYS ==="; gconftool-2 -R /system/osso/dsm/display 2>&1 | head -40
echo "=== DSME_KEYS ==="; gconftool-2 -R /system/osso/dsm 2>&1 | head -20
echo "=== MCE_TKLOCK ==="; sed -n '/\[TKLock\]/,/^\[/p' /etc/mce/mce.ini | grep -v '^#' | grep -v '^$'
echo "=== MCE_INACT ==="; grep -n -i -A6 "inactiv" /etc/mce/mce.ini | head -40
echo "=== DBUS ==="; command -v dbus-send || echo NO_DBUSSEND
