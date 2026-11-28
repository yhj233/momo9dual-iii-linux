#!/bin/sh
# Write the wallpaper key from a QML program, using the live Lomiri session bus,
# to prove the GSettings QML type can be written from inside the settings app.
set -e
PID=$(pgrep -f 'lomiri --mode' | head -1)
ADDR=$(tr '\0' '\n' < /proc/$PID/environ | grep '^DBUS_SESSION_BUS_ADDRESS=' | cut -d= -f2-)
echo "bus=$ADDR"
echo "before=$(gsettings get org.gnome.desktop.background picture-uri)"
DBUS_SESSION_BUS_ADDRESS="$ADDR" QT_QPA_PLATFORM=offscreen qmlscene /tmp/gstest.qml 2>&1 | grep -i gstest || true
echo "after=$(gsettings get org.gnome.desktop.background picture-uri)"
