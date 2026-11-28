#!/bin/sh
# WirePlumber needs the Lomiri session bus; its address is generated per boot by
# dbus-run-session, so look it up from the running shell process instead of
# hardcoding it in the unit.
export XDG_RUNTIME_DIR=/run/lomiri

i=0
while [ $i -lt 60 ]; do
    pid=$(pgrep -f 'lomiri --mode=' | head -1)
    if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
        addr=$(tr '\0' '\n' < "/proc/$pid/environ" | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
        if [ -n "$addr" ]; then
            export DBUS_SESSION_BUS_ADDRESS="$addr"
            exec /usr/bin/wireplumber
        fi
    fi
    i=$((i + 1))
    sleep 2
done

echo "no Lomiri session bus found" >&2
exit 1
