#!/bin/sh
# On-screen keyboard for Lomiri/Mir on the A23 tablet.
#
# Mir 2.12 does NOT implement input-method-unstable-v1 (Debian maliit 2.3's
# protocol) and Lomiri 0.1.2 drives its keyboard via QtMir's private
# InputMethodManager, so the stock maliit keyboard never appears.  wvkbd uses
# zwp_virtual_keyboard_v1, which Mir DOES support, and its keys inject straight
# into whatever window has text focus.
#
# wvkbd must be started with --hidden: starting it visible sends an initial
# 0x0 layer-surface commit that Mir's window manager rejects ("width must be
# positive").  Once hidden, SIGUSR2 shows it cleanly at the proper size.
#
# Signals:
#   SIGUSR2  show keyboard
#   SIGUSR1  hide keyboard
#   SIGRTMIN toggle keyboard
#   SIGTERM  quit

LOG=/tmp/a23-keyboard.log
HIGHT=200

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

# Wait for Mir's Wayland socket (file node is created once user@0 is started
# before Mir by lomiri-native).
i=0
while [ ! -S /run/user/0/wayland-0 ] && [ "$i" -lt 60 ]; do
    sleep 1
    i=$((i + 1))
done

export XDG_RUNTIME_DIR=/run/user/0
export WAYLAND_DISPLAY=wayland-0
export HOME=/root

# No dictionaries / gestures needed; keep it light on this ARM board.
exec wvkbd-mobintl --hidden -H "$HIGHT" >>"$LOG" 2>&1
