#!/usr/bin/python3
"""NetworkManager secret agent for the A23 tablet.

Why this exists: this image ships no secret agent at all, so activating a
secured Wi-Fi profile that has no stored PSK fails with "secrets are required"
and NetworkManager drops back to the previous network.  Tapping an SSID in the
indicator therefore just kicked the user off the current AP with nothing on
screen.

The agent owns org.freedesktop.NetworkManager.SecretAgent on the system bus and
answers method calls from a message filter instead of dbus.service.method -- the
decorator in this dbus-python build miscounts arguments and refuses the standard
agent signature.

When NM asks for a WPA password the request is published on
http://127.0.0.1:9532/req and A23WifiDialog.qml is started in its own Wayland
window.  That window is a normal client surface, so the on-screen keyboard
(which injects through zwp_virtual_keyboard_v1) types into it directly.
"""
import json
import os
import signal
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

import dbus
import dbus.lowlevel
import dbus.service
import dbus.mainloop.glib
from gi.repository import GLib

BUS_NAME = "org.freedesktop.NetworkManager.SecretAgent"
IFACE = "org.freedesktop.NetworkManager.SecretAgent"
WIFI_SEC = "802-11-wireless-security"
PORT = 9532
DIALOG = "/usr/local/share/a23/A23WifiDialog.qml"
LOG = "/run/a23/wifi-agent.log"
WAIT_SEC = 150

_lock = threading.Lock()
_event = threading.Event()
_stat = {"req_hits": 0, "last_served": 0}
_req = {"id": 0, "ssid": ""}
_ans = {"id": 0, "psk": ""}
_seq = [0]
_dialog = [None]
_bus_name = None


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write("%s %s\n" % (time.strftime("%F %T"), msg))
    except Exception:
        pass


def ssid_of(connection):
    try:
        wifi = connection.get("802-11-wireless") or {}
        raw = wifi.get("ssid")
        if raw is None:
            return ""
        return bytes(bytearray(int(b) for b in raw)).decode("utf-8", "replace")
    except Exception:
        return ""


def launch_dialog():
    proc = _dialog[0]
    if proc is not None and proc.poll() is None:
        return
    env = os.environ.copy()
    env["XDG_RUNTIME_DIR"] = "/run/lomiri"
    env["WAYLAND_DISPLAY"] = "wayland-0"
    env["QT_QPA_PLATFORM"] = "wayland"
    try:
        _dialog[0] = subprocess.Popen(
            ["qmlscene", "--quit-on-error", DIALOG],
            env=env, stdout=open("/run/a23/wifi-dialog.log", "ab"),
            stderr=subprocess.STDOUT, start_new_session=True)
        log("dialog started pid=%d" % _dialog[0].pid)
    except Exception as exc:
        log("dialog launch failed: %s" % exc)


def stop_dialog():
    proc = _dialog[0]
    if proc is None or proc.poll() is not None:
        return
    try:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    except Exception:
        try:
            proc.terminate()
        except Exception:
            pass


REQ_FILE = "/run/a23/wifi-req.json"
_db_file = [None]

import glob as _glob
import sqlite3 as _sqlite3


def db_file():
    """Locate the SQLite database that QtQuick.LocalStorage created for the
    shell (QML side opens "a23wifi").  The file name is a hash, but the .ini
    sitting next to it carries the original name."""
    if _db_file[0] and os.path.exists(_db_file[0]):
        return _db_file[0]
    patterns = ["/root/.local/share/*/Databases/*.ini",
                "/root/.local/share/*/QML/OfflineStorage/Databases/*.ini",
                "/root/.local/share/*/*/QML/OfflineStorage/Databases/*.ini"]
    candidates = []
    for pat in patterns:
        candidates.extend(_glob.glob(pat))
    if not candidates:
        candidates = _glob.glob("/root/.local/share/**/Databases/*.ini",
                                recursive=True)
    for ini in candidates:
        try:
            with open(ini) as fh:
                txt = fh.read()
        except Exception:
            continue
        if "Name=a23wifi" in txt:
            cand = ini[:-4] + ".sqlite"
            if os.path.exists(cand):
                _db_file[0] = cand
                return cand
    return None


def db_write(k, v):
    path = db_file()
    if not path:
        return False
    try:
        con = _sqlite3.connect(path, timeout=3.0)
        con.execute("PRAGMA busy_timeout=3000")
        con.execute("CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)")
        con.execute("INSERT OR REPLACE INTO kv (k, v) VALUES (?, ?)", (k, v))
        con.commit()
        con.close()
        return True
    except Exception as exc:
        log("db_write failed: %s" % exc)
        return False


def db_read(k):
    path = db_file()
    if not path:
        return None
    try:
        con = _sqlite3.connect(path, timeout=3.0)
        con.execute("PRAGMA busy_timeout=3000")
        row = con.execute("SELECT v FROM kv WHERE k = ?", (k,)).fetchone()
        con.close()
        return row[0] if row else None
    except Exception as exc:
        log("db_read failed: %s" % exc)
        return None


def publish(state):
    """Hand the request to the shell dialog.  The shell cannot use HTTP while
    NetworkManager has the interface down - Qt marks the whole process offline
    and answers every XMLHttpRequest, even to 127.0.0.1, from cache - so the
    dialog reads this SQLite row instead.  The JSON file is kept for
    debugging."""
    payload = json.dumps(state)
    db_write("req", payload)
    try:
        tmp = REQ_FILE + ".tmp"
        with open(tmp, "w") as fh:
            fh.write(payload)
        os.replace(tmp, REQ_FILE)
    except Exception:
        pass


class Handler(BaseHTTPRequestHandler):
    # HTTP/1.0 => the server closes the socket after every response.  With
    # keep-alive the QML poller left several sockets in flight, the writer
    # blocked on a slow reader while holding _lock, and every later /req
    # stalled: the password dialog turned up ~120 s late, i.e. right after
    # NetworkManager had already given up.  Close-per-request is also what
    # this tiny poll endpoint wants.
    protocol_version = "HTTP/1.0"

    def log_message(self, *a):
        pass

    def _send(self, body, code=200):
        data = body.encode()
        try:
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "close")
            self.end_headers()
            self.wfile.write(data)
        except Exception:
            pass
        self.close_connection = True

    def do_GET(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        # Never build the response inside the lock: if one client reads slowly
        # the write blocks, the lock stays held and every other poll dies with
        # it.  Snapshot the state under the lock, write to the socket after.
        if u.path == "/req":
            with _lock:
                body = json.dumps(_req)
                _stat["req_hits"] += 1
                if _req["id"] and _stat["last_served"] != _req["id"]:
                    _stat["last_served"] = _req["id"]
                    log("req fetched by poller id=%d" % _req["id"])
            self._send(body)
            return
        if u.path == "/stat":
            with _lock:
                body = json.dumps(_stat)
            self._send(body)
            return
        if u.path == "/answer":
            try:
                rid = int(q.get("id", ["0"])[0])
            except ValueError:
                rid = -1
            psk = q.get("psk", [""])[0]
            with _lock:
                if rid == _req["id"]:
                    _ans["id"] = rid
                    _ans["psk"] = psk
                    _event.set()
                    log("answer id=%d len=%d" % (rid, len(psk)))
                else:
                    log("stale answer id=%s (want %s)" % (rid, _req["id"]))
            self._send("{}")
            return
        if u.path == "/cancel":
            with _lock:
                _ans["id"] = _req["id"]
                _ans["psk"] = ""
                _event.set()
                log("cancel id=%d" % _req["id"])
            self._send("{}")
            return
        if u.path == "/sim":
            with _lock:
                _seq[0] += 1
                _req.update(id=_seq[0], ssid=q.get("ssid", ["test"])[0])
                _ans.update(id=0, psk="")
                _event.clear()
                body = json.dumps(_req)
            self._send(body)
            return
        self._send("{}", 404)


def serve():
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    srv.daemon_threads = True
    srv.serve_forever()


def ask(ssid):
    with _lock:
        _seq[0] += 1
        _req.update(id=_seq[0], ssid=ssid)
        _ans.update(id=0, psk="")
        _event.clear()
    rid = _seq[0]
    publish({"id": rid, "ssid": ssid})
    log("ask id=%d ssid=%r" % (rid, ssid))
    # Wait for whichever arrives first: the SQLite row written by the shell
    # dialog, or an HTTP /answer (kept for testing).
    psk = None
    deadline = time.time() + WAIT_SEC
    while time.time() < deadline:
        if _event.wait(0.2):
            with _lock:
                psk = _ans["psk"] or None
            break
        row = db_read("ans")
        if row:
            try:
                o = json.loads(row)
            except Exception:
                o = {}
            if o.get("id") == rid:
                psk = o.get("psk") or None
                if not psk:
                    log("cancelled by user id=%d" % rid)
                break
    with _lock:
        # id 0 tells the dialog to close (answered, cancelled or timed out);
        # otherwise a stale "ask" would stay on screen.
        _req.update(id=0, ssid="")
    publish({"id": 0, "ssid": ""})
    if psk is None:
        log("no password for id=%d" % rid)
        return None
    return psk


def reply_return(bus, message, value=None):
    ret = dbus.lowlevel.MethodReturnMessage(message)
    try:
        if value is not None:
            ret.append(value, signature="a{sa{sv}}")
        bus.send_message(ret)
    except Exception as exc:
        log("reply failed: %s" % exc)


def reply_error(bus, message, name, text):
    try:
        bus.send_message(dbus.lowlevel.ErrorMessage(message, name, text))
    except Exception as exc:
        log("error reply failed: %s" % exc)


def handle_get_secrets(bus, message):
    """Wait for the on-screen password without freezing the GLib main loop.

    This used to run inline inside the message filter, so while the dialog was
    up the agent could not answer SaveSecrets/CancelGetSecrets.  The reply is
    now posted back through GLib.idle_add from a worker thread.
    """
    try:
        args = message.get_args_list()
        setting = str(args[2])
        if setting not in ("", WIFI_SEC):
            log("unexpected setting %r" % setting)
            GLib.idle_add(reply_return, bus, message,
                          dbus.Dictionary({}, signature="sa{sv}"))
            return
        psk = ask(ssid_of(args[0]))
        if psk is None:
            GLib.idle_add(reply_error, bus, message,
                          IFACE + ".Canceled", "cancelled by user")
        else:
            GLib.idle_add(reply_return, bus, message, dbus.Dictionary(
                {WIFI_SEC: dbus.Dictionary({"psk": psk}, signature="sv")},
                signature="sa{sv}"))
    except Exception as exc:
        log("GetSecrets failed: %s" % exc)
        GLib.idle_add(reply_error, bus, message, IFACE + ".Error", str(exc))


def on_message(bus, message):
    if message.get_type() != dbus.lowlevel.MESSAGE_TYPE_METHOD_CALL:
        return dbus.lowlevel.HANDLER_RESULT_NOT_YET_HANDLED
    member = message.get_member()
    iface = message.get_interface()
    if member not in ("GetSecrets", "RequestNewSecrets",
                      "SaveSecrets", "DeleteSecrets", "CancelGetSecrets"):
        return dbus.lowlevel.HANDLER_RESULT_NOT_YET_HANDLED
    if iface and iface != IFACE:
        return dbus.lowlevel.HANDLER_RESULT_NOT_YET_HANDLED
    # NetworkManager addresses the agent by the UNIQUE connection name it
    # recorded at registration (":1.x"), not by BUS_NAME, so filtering on
    # get_destination() == BUS_NAME silently dropped every request.  Anything
    # that reaches this connection and carries the agent interface is ours.
    log("%s from %s dest=%s path=%s" % (member, message.get_sender(),
                                        message.get_destination(),
                                        message.get_path()))
    if member == "CancelGetSecrets":
        # Drop the prompt immediately; NetworkManager no longer wants an answer.
        with _lock:
            _req.update(id=0, ssid="")
            _ans.update(id=0, psk="")
        _event.set()
        reply_return(bus, message)
        return dbus.lowlevel.HANDLER_RESULT_HANDLED
    if member in ("SaveSecrets", "DeleteSecrets"):
        reply_return(bus, message)
        return dbus.lowlevel.HANDLER_RESULT_HANDLED
    threading.Thread(target=handle_get_secrets, args=(bus, message),
                     daemon=True).start()
    return dbus.lowlevel.HANDLER_RESULT_HANDLED


def acquire_name(bus):
    """Own BUS_NAME and KEEP the object alive.

    dbus.service.BusName.__del__ calls ReleaseName(), so constructing it as a
    temporary - which is what this script used to do - releases the name on the
    very next garbage collection.  NetworkManager watches that name; once it
    loses its owner it drops the agent and every later request fails with
    "No agents were available for this request", i.e. tapping an SSID just
    kicked the user off the current AP.
    """
    global _bus_name
    for attempt in range(20):
        try:
            _bus_name = dbus.service.BusName(
                BUS_NAME, bus, allow_replacement=True,
                replace_existing=True, do_not_queue=True)
            log("bus name %s acquired (attempt %d)" % (BUS_NAME, attempt + 1))
            return True
        except Exception as exc:
            log("BusName attempt %d failed: %s" % (attempt + 1, exc))
            time.sleep(0.5)
    return False


def main():
    os.makedirs("/run/a23", exist_ok=True)
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    acquire_name(bus)
    bus.add_message_filter(on_message)
    threading.Thread(target=serve, daemon=True).start()
    mgr = bus.get_object("org.freedesktop.NetworkManager",
                         "/org/freedesktop/NetworkManager/AgentManager")
    # This NetworkManager predates RegisterWithFlags(); it exposes the 0.9-era
    # Register(identifier) / RegisterWithCapabilities(identifier, caps).
    AIF = "org.freedesktop.NetworkManager.AgentManager"
    for call, name in (
            (lambda: mgr.RegisterWithFlags(dbus.UInt32(2), dbus_interface=AIF),
             "RegisterWithFlags"),
            (lambda: mgr.RegisterWithCapabilities("a23-secrets", dbus.UInt32(0),
                                                  dbus_interface=AIF),
             "RegisterWithCapabilities"),
            (lambda: mgr.Register("a23-secrets", dbus_interface=AIF), "Register")):
        try:
            call()
            log("agent registered via %s" % name)
            break
        except Exception as exc:
            log("%s failed: %s" % (name, exc))
    GLib.MainLoop().run()


if __name__ == "__main__":
    sys.exit(main())
