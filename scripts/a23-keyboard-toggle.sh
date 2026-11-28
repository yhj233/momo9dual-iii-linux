#!/bin/sh
# Launcher entry for the A23 on-screen keyboard (a23-kbd2).
#
# a23-kbd2 is a resident layer-shell panel that lomiri-session starts at boot,
# anchored to the bottom of the screen and visible by default.  This icon is
# the manual fallback:
#
#   * panel running  -> send BLINK: the panel disappears for ~160 ms and comes
#     back.  That is the visible proof the icon works.  It must NOT restart or
#     remap the panel: Mir 2.12 re-places an already-arranged layer surface (or
#     a new client) at the top-left, which is exactly the "keyboard jumped to
#     the middle of the screen" bug.
#   * panel missing  -> start it fresh.
#
# The FIFO write is wrapped in timeout: a stale FIFO with no reader would block
# forever and the icon would look dead.

FIFO=/run/lomiri/a23-kbd2-fifo

export XDG_RUNTIME_DIR=/run/lomiri
export WAYLAND_DISPLAY=wayland-0
export HOME=/root
export QT_IM_MODULE=

# Wait briefly for the compositor socket (icon may be tapped during startup).
i=0
while [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && [ "$i" -lt 20 ]; do
    sleep 0.5
    i=$((i + 1))
done

if pgrep -x a23-kbd2 >/dev/null 2>&1 && [ -p "$FIFO" ]; then
    timeout 2 sh -c "printf 'BLINK\n' > '$FIFO'" 2>/dev/null && exit 0
fi

rm -f "$FIFO" 2>/dev/null
exec /usr/local/bin/a23-kbd2 >/tmp/a23-kbd2.out 2>&1
