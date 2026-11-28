#!/usr/bin/python3
"""Exercise the full Wi-Fi secret flow: activate -> agent asks -> answer."""
import json
import os
import subprocess
import time
import urllib.request

import dbus

NM = "org.freedesktop.NetworkManager"
TARGET = os.environ.get("A23_WIFI_SSID", "TEST-SSID")


def log(m):
    print(m, flush=True)


bus = dbus.SystemBus()
mgr = bus.get_object(NM, "/org/freedesktop/NetworkManager")
settings = bus.get_object(NM, "/org/freedesktop/NetworkManager/Settings")

conn_path = None
for p in settings.ListConnections(dbus_interface=NM + ".Settings"):
    c = bus.get_object(NM, p)
    s = c.GetSettings(dbus_interface=NM + ".Settings.Connection")
    cid = str(s["connection"]["id"])
    log("connection %s -> %s" % (p, cid))
    if cid == TARGET:
        conn_path = p

if conn_path is None:
    log("TARGET not found")
    raise SystemExit(1)

dev_path = "/org/freedesktop/NetworkManager/Devices/2"
log("activating %s on %s" % (conn_path, dev_path))
mgr.ActivateConnection(conn_path, dbus.ObjectPath(dev_path), dbus.ObjectPath("/"),
                       dbus_interface=NM)

for i in range(12):
    time.sleep(1)
    try:
        req = json.load(urllib.request.urlopen("http://127.0.0.1:9532/req", timeout=2))
    except Exception as exc:
        log("req error: %s" % exc)
        continue
    log("req=%s" % req)
    if req.get("id"):
        url = "http://127.0.0.1:9532/answer?id=%d&psk=wrongtest123" % req["id"]
        log("answering %s" % url)
        urllib.request.urlopen(url, timeout=3).read()
        break

time.sleep(10)
_conn = os.environ.get("A23_WIFI_CONN", "")
if _conn:
    log("restoring %s" % _conn)
    subprocess.run(["nmcli", "c", "up", _conn], capture_output=True, timeout=60)
else:
    log("A23_WIFI_CONN unset; skip restoring Wi-Fi")
log("done")
