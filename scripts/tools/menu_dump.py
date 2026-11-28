import os
import re
import subprocess

# The indicator runs inside the lomiri session; its bus address must be taken
# from its own environ because our shell has no session bus exported.
addr = None
pid = subprocess.check_output(
    ["pgrep", "-f", "lomiri-indicator-network-service"]).split()[0].decode()
with open("/proc/%s/environ" % pid, "rb") as fh:
    for item in fh.read().split(b"\0"):
        if item.startswith(b"DBUS_SESSION_BUS_ADDRESS="):
            addr = item.split(b"=", 1)[1].decode()
print("bus:", addr)
os.environ["DBUS_SESSION_BUS_ADDRESS"] = addr or ""

import dbus  # noqa: E402

bus = dbus.SessionBus()
names = [str(n) for n in bus.list_names() if "indicator" in str(n) or "network" in str(n)]
print("names:", names)

for name in names:
    obj = bus.get_object(name, "/")
    try:
        xml = obj.Introspect(dbus_interface="org.freedesktop.DBus.Introspectable")
    except Exception as exc:
        print(name, "introspect failed", exc)
        continue
    paths = re.findall(r'<node name="([^"]+)"', xml)
    print(name, "children:", paths[:8])
