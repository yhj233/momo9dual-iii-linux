#!/bin/sh
# Show/hide the A23 on-screen keyboard from the Lomiri launcher.
# Running -> hide it; not running -> launch it.  Tap the launcher again to restore.
#
# The keyboard MUST be launched with DBUS_SESSION_BUS_ADDRESS cleared:
# inheriting Lomiri's dbus-run-session bus makes QtMir see the GTK surface as
# ownerless (parentSurface=nullptr) -> SIGABRT.  See a23-keyboard.service.

PY=/usr/local/bin/a23-softkeyboard.py
FIFO=/run/lomiri/a23-skb-fifo
PID=$(pgrep -f "^/usr/bin/python3 $PY$" | head -1)
[ -z "$PID" ] && PID=$(pgrep -f "^python3 $PY$" | head -1)

if [ -n "$PID" ]; then
    if [ -p "$FIFO" ]; then
        printf "HIDE\n" > "$FIFO" 2>/dev/null
    else
        kill "$PID" 2>/dev/null
    fi
    echo "keyboard hidden (pid $PID)"
    exit 0
fi

export XDG_RUNTIME_DIR=/run/lomiri
export WAYLAND_DISPLAY=wayland-0
export GDK_BACKEND=wayland
export HOME=/root
export DBUS_SESSION_BUS_ADDRESS=
rm -f "$FIFO"
# Lomiri launches .desktop apps as children of its own process/session; when
# the launcher's short-lived shell exits it tears down the child's wayland
# connection ("Gdk-Message: Error reading events from display: Broken pipe").
# setsid detaches the keyboard into its own session so it survives the launcher.
setsid python3 "$PY" >/tmp/a23-skb.out 2>&1 < /dev/null &
echo "keyboard started"
