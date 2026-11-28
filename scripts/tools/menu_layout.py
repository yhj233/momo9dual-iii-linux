import os
import re
import subprocess

pid = subprocess.check_output(
    ["pgrep", "-f", "lomiri-indicator-network-service"]).split()[0].decode()
with open("/proc/%s/environ" % pid, "rb") as fh:
    for item in fh.read().split(b"\0"):
        if item.startswith(b"DBUS_SESSION_BUS_ADDRESS="):
            os.environ["DBUS_SESSION_BUS_ADDRESS"] = item.split(b"=", 1)[1].decode()

import dbus  # noqa: E402

bus = dbus.SessionBus()
name = "com.lomiri.indicator.network"

found = []


def walk(path, depth=0):
    if depth > 5:
        return
    try:
        xml = bus.get_object(name, path).Introspect(
            dbus_interface="org.freedesktop.DBus.Introspectable")
    except Exception:
        return
    if "com.canonical.dbusmenu" in xml:
        found.append(path)
    for child in re.findall(r'<node name="([^"]+)"', xml):
        walk(path.rstrip("/") + "/" + child, depth + 1)


walk("/")
print("menu objects:", found)

for path in found:
    try:
        menu = dbus.Interface(bus.get_object(name, path), "com.canonical.dbusmenu")
        rev, layout = menu.GetLayout(0, -1, dbus.Array([], signature="s"))
    except Exception as exc:
        print(path, "ERR", exc)
        continue
    print("== %s rev=%s" % (path, rev))

    def show(node, depth=0):
        nid, props, children = node
        label = str(props.get("label", ""))
        if label:
            extra = []
            if props.get("toggle-type"):
                extra.append("toggle=%s/%s" % (props.get("toggle-state"),
                                               props.get("toggle-type")))
            print("  " * depth + "- " + label + ("  [" + ",".join(extra) + "]" if extra else ""))
        for child in children:
            show(child, depth + 1)

    show(layout)
