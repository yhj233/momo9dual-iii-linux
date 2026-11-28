#!/bin/sh
# Restart the a23 volume indicator inside the live Lomiri session.
# Kept in a file on purpose: `pkill -f` run through `ssh '...'` also matches
# the remote shell's own command line and kills the connection.
set -u
export PAGER=cat

LOMIRI_PID=$(pgrep -f "lomiri --mode" | head -1)
if [ -z "${LOMIRI_PID}" ]; then
    echo "lomiri not running"
    exit 1
fi

DBUS=$(tr '\0' '\n' < /proc/$LOMIRI_PID/environ | grep DBUS_SESSION | cut -d= -f2-)
export DBUS_SESSION_BUS_ADDRESS=$DBUS
export XDG_RUNTIME_DIR=/run/lomiri
export PULSE_SERVER=unix:/run/lomiri/pulse/native

# stop the Debian indicator and any previous instance of ours
pkill -f "ayatana-indicator-sound-serv"
pkill -f "a23-indicator-sound"
sleep 1

nohup /usr/local/bin/a23-indicator-sound.py >/tmp/a23-ind-sound.log 2>&1 &
echo $! > /run/a23-indicator-sound.pid
sleep 3

echo "=== log ==="
cat /tmp/a23-ind-sound.log
echo "=== pid ==="
cat /run/a23-indicator-sound.pid
echo "=== describe volume ==="
gdbus call --session --dest org.ayatana.indicator.sound \
    --object-path /org/ayatana/indicator/sound \
    --method org.gtk.Actions.Describe volume 2>&1
echo "=== menu ==="
gdbus call --session --dest org.ayatana.indicator.sound \
    --object-path /org/ayatana/indicator/sound/phone \
    --method org.gtk.Menus.Start "[0]" 2>&1 | head -4
