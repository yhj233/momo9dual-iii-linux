#!/usr/bin/env python3
"""Loopback HTTP -> key injection for the on-screen keyboard in the shell.

The keyboard is a QML item inside the Lomiri shell, so it cannot open a FIFO or
talk Wayland directly (QML has no fd / protocol API).  It issues one tiny GET
per key press instead; this process hands the payload to the injector.

The injector (a23-kbd2 in A23_KBD_HEADLESS=1 mode) is started on demand and
only while typing: it is not a systemd unit, it has no window, and it is not
running when nobody types.  That keeps the desktop clean without having to
reimplement zwp_virtual_keyboard_v1 injection in Python (the kernel here has no
CONFIG_INPUT_UINPUT, so uinput is not an option).
"""
import http.server
import os
import socketserver
import subprocess
import threading
import time
import urllib.parse

FIFO = "/run/lomiri/a23-kbd2-fifo"
INJECTOR = "/usr/local/bin/a23-kbd2"
PORT = 9530
IDLE_EXIT = 120.0     # stop the injector after this long without a key
_last_key = time.time()


def injector_pids():
    pids = []
    for name in os.listdir("/proc"):
        if not name.isdigit():
            continue
        try:
            with open("/proc/%s/cmdline" % name, "rb") as fh:
                cmd = fh.read()
        except OSError:
            continue
        if b"a23-kbd2" in cmd and b"a23-kbd-bridge" not in cmd:
            pids.append(int(name))
    return pids


def start_injector():
    env = dict(os.environ)
    env.update({
        "XDG_RUNTIME_DIR": "/run/lomiri",
        "WAYLAND_DISPLAY": "wayland-0",
        "HOME": "/root",
        "A23_KBD_HEADLESS": "1",
    })
    try:
        log = open("/tmp/a23-kbd2.log", "ab")
    except OSError:
        log = subprocess.DEVNULL
    try:
        subprocess.Popen([INJECTOR], env=env, stdin=subprocess.DEVNULL,
                         stdout=log, stderr=subprocess.STDOUT,
                         start_new_session=True)
    except OSError:
        return
    # Give it a moment to create the FIFO and connect to the compositor.
    for _ in range(25):
        if os.path.exists(FIFO) and injector_pids():
            return
        time.sleep(0.1)


def push(payload):
    """Write one key to the injector, starting it if needed."""
    global _last_key
    _last_key = time.time()
    for attempt in range(2):
        try:
            fd = os.open(FIFO, os.O_WRONLY | os.O_NONBLOCK)
        except OSError:
            if attempt == 0:
                start_injector()
                continue
            return
        try:
            os.write(fd, (payload + "\n").encode())
            return
        except OSError:
            # No reader left (injector died with the compositor): restart once.
            if attempt == 0:
                for pid in injector_pids():
                    try:
                        os.kill(pid, 9)
                    except OSError:
                        pass
                time.sleep(0.2)
                start_injector()
            continue
        finally:
            os.close(fd)


def reap_idle():
    """Nothing should be left running once the user stops typing."""
    while True:
        time.sleep(15)
        if time.time() - _last_key < IDLE_EXIT:
            continue
        pids = injector_pids()
        if not pids:
            continue
        for pid in pids:
            try:
                os.kill(pid, 15)
            except OSError:
                pass
        # Its FIFO goes with it; the next key press recreates both.
        try:
            os.unlink(FIFO)
        except OSError:
            pass


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"

    def do_GET(self):
        url = urllib.parse.urlparse(self.path)
        if url.path == "/k":
            params = urllib.parse.parse_qs(url.query)
            value = params.get("c", [""])[0]
            if value:
                push(value)
        self.send_response(204)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def log_message(self, *args):
        pass


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


if __name__ == "__main__":
    threading.Thread(target=reap_idle, daemon=True).start()
    with Server(("127.0.0.1", PORT), Handler) as server:
        server.serve_forever()
