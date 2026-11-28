#!/usr/bin/python3
"""A23 power / volume key daemon.

Backlight is wired with INVERTED PWM polarity on this panel: pwm-backlight is
asked for duty = level/10 * period and the line is inverted in hardware, so

    brightness 0  -> duty 0   -> line held high -> backlight at MAXIMUM
    brightness 10 -> duty 10  -> line held low  -> backlight OFF

i.e. the sysfs scale is upside down.  Anything that wants "dim" must write a
large number, and "screen off" is 10.

Keys:
    power short (<0.8 s) -> screen off / on (toggle)
    power long  (>=0.8 s) -> power menu drawn by the shell (A23PowerMenu.qml)
    volume up/down       -> PipeWire default sink volume, 5 % steps

The shell polls http://127.0.0.1:9531/state to learn the current mode and
calls /act?do=... for the menu buttons.
"""
import os
import select
import struct
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

DEV_POWER = "/dev/input/event1"   # axp20x-pek
DEV_VOLUME = "/dev/input/event0"  # 1c22800.lradc
KEY_POWER = 116
KEY_VOLUME_DOWN = 114
KEY_VOLUME_UP = 115

BL = "/sys/class/backlight/backlight/brightness"
BL_OFF = 10          # inverted scale: 10 == backlight off
BL_ON_DEFAULT = 6    # 40 % light; lower number = brighter (0 is maximum)
BL_ON_MIN = 4        # do not restore anything brighter than 60 %
BL_ON_MAX = 9        # 9 is the dimmest level that is still visible
BL_SAVED = "/run/a23/backlight-on"
STATE_FILE = "/run/a23/power-state"
LONG_SEC = 0.8
HTTP_PORT = 9531
LOG = "/run/a23/keyd.log"
SESSION_RUNTIME = "/run/lomiri"

_state = "on"
_lock = threading.Lock()


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write("%s %s\n" % (time.strftime("%F %T"), msg))
    except Exception:
        pass


def write_brightness(value):
    try:
        with open(BL, "w") as f:
            f.write(str(value))
        return True
    except Exception as exc:
        log("brightness %s failed: %s" % (value, exc))
        return False


def read_brightness():
    try:
        with open(BL) as f:
            return int(f.read().strip())
    except Exception:
        return BL_ON_DEFAULT


def set_state(value):
    global _state
    with _lock:
        _state = value
    try:
        with open(STATE_FILE, "w") as f:
            f.write(value)
    except Exception:
        pass
    log("state -> %s" % value)


def screen_off():
    cur = read_brightness()
    if cur != BL_OFF:
        try:
            with open(BL_SAVED, "w") as f:
                f.write(str(cur))
        except Exception:
            pass
    write_brightness(BL_OFF)
    set_state("off")


def screen_on():
    level = BL_ON_DEFAULT
    try:
        with open(BL_SAVED) as f:
            level = int(f.read().strip() or BL_ON_DEFAULT)
    except Exception:
        pass
    # 0 is maximum brightness on this inverted panel, and 10 is already off.
    # Anything outside the comfort window is replaced instead of restored, so a
    # stale "0" can no longer blind the user when they press power to wake up.
    if level < BL_ON_MIN or level >= BL_OFF:
        level = BL_ON_DEFAULT
    write_brightness(level)
    set_state("on")


def toggle_screen():
    if _state == "off":
        screen_on()
    else:
        screen_off()


def show_menu():
    set_state("menu")


def close_menu():
    if _state == "menu":
        set_state("on")


def volume_step(delta):
    env = os.environ.copy()
    env["XDG_RUNTIME_DIR"] = SESSION_RUNTIME
    arg = "%d%%%s" % (5, "+" if delta > 0 else "-")
    try:
        subprocess.run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", arg],
                       env=env, timeout=4, capture_output=True)
        log("volume %s" % arg)
    except Exception as exc:
        log("volume failed: %s" % exc)


def system_action(what):
    log("system action %s" % what)
    set_state("on")
    if what == "poweroff":
        subprocess.Popen(["systemctl", "poweroff"])
    elif what == "reboot":
        subprocess.Popen(["systemctl", "reboot"])


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def _send(self, body, code=200):
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        parsed = urlparse(self.path)
        if parsed.path == "/state":
            self._send(_state)
            return
        if parsed.path == "/act":
            action = parse_qs(parsed.query).get("do", [""])[0]
            if action == "wake" or action == "on":
                screen_on()
            elif action == "off":
                screen_off()
            elif action == "menu":
                show_menu()
            elif action == "close":
                close_menu()
            elif action in ("poweroff", "reboot"):
                system_action(action)
            else:
                self._send("unknown", 400)
                return
            self._send(_state)
            return
        self._send("a23-keyd\n")


def serve():
    srv = ThreadingHTTPServer(("127.0.0.1", HTTP_PORT), Handler)
    srv.daemon_threads = True
    srv.serve_forever()


def open_evdev(path):
    try:
        return os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    except OSError as exc:
        log("cannot open %s: %s" % (path, exc))
        return None


def main():
    try:
        os.makedirs("/run/a23", exist_ok=True)
    except Exception:
        pass
    if _state == "on" and read_brightness() == BL_OFF:
        # Left off by a previous run; do not boot into a black screen.
        write_brightness(BL_ON_DEFAULT)
    set_state("on")

    threading.Thread(target=serve, daemon=True).start()

    fp = open_evdev(DEV_POWER)
    fv = open_evdev(DEV_VOLUME)
    if fp is None and fv is None:
        log("no key devices available")
        return 1
    log("watching power=%s volume=%s" % (fp is not None, fv is not None))

    pressed_at = None
    menu_done = False

    while True:
        fds = [fd for fd in (fp, fv) if fd is not None]
        if pressed_at is not None and not menu_done and time.monotonic() - pressed_at >= LONG_SEC:
            menu_done = True
            log("long press -> menu")
            show_menu()
        try:
            ready, _, _ = select.select(fds, [], [], 0.1)
        except (OSError, ValueError):
            return 1
        for fd in ready:
            try:
                data = os.read(fd, 24 * 32)
            except OSError:
                continue
            for off in range(0, len(data) - 23, 24):
                _s, _us, etype, code, value = struct.unpack_from("llHHI", data, off)
                if etype != 1:
                    continue
                if fd == fp and code == KEY_POWER:
                    if value == 1:
                        if pressed_at is None:
                            pressed_at = time.monotonic()
                            menu_done = False
                    elif value == 0 and pressed_at is not None:
                        if not menu_done:
                            log("short press -> toggle screen")
                            toggle_screen()
                        pressed_at = None
                        menu_done = False
                elif fd == fv and code in (KEY_VOLUME_UP, KEY_VOLUME_DOWN):
                    if value == 1 or value == 2:
                        volume_step(1 if code == KEY_VOLUME_UP else -1)


if __name__ == "__main__":
    sys.exit(main())
