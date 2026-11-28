import io, re, shutil, sys

P = "/usr/share/lomiri/qml/Shell.qml"
shutil.copy2(P, P + ".a23-pre-nopower")
s = io.open(P, encoding="utf-8").read()

old = '''    Loader {
        id: a23PowerLoader
        z: 6000
        anchors.fill: parent
        asynchronous: false
        source: "Components/A23PowerMenu.qml"
        onStatusChanged: console.log("A23PWR loader status=" + status)
    }
'''

new = '''    // a23PowerLoader removed: the power menu now comes from Lomiri's own
    // EndSessionDialog (a23-power-key.py calls it on long press), so this
    // overlay just polled http://127.0.0.1:9531/state every 400 ms against a
    // closed port and flooded the journal with "Not connected to the internet".
'''

if old not in s:
    sys.exit("anchor not found")
s = s.replace(old, new)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("patched")
