p = "/usr/share/lomiri/qml/Shell.qml"
s = open(p).read()

marker = "    // non-visual objects"
block = """    // A23 on-screen keyboard.  Lomiri renders the entire screen through its own
    // Qt scene and hands that buffer straight to KMS, so a layer-shell surface
    // owned by a separate client never reaches the panel.  Drawing it here is the
    // only way to have it visible, bottom-anchored, and without stealing focus.
    Loader {
        id: a23KeyboardLoader
        z: 5000
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 170
        asynchronous: false
        source: "Components/A23Keyboard.qml"
        onStatusChanged: console.log("A23KBD loader status=" + status + " h=" + height)
    }

"""

if "a23KeyboardLoader" in s:
    print("ALREADY_PATCHED")
elif marker not in s:
    print("MARKER_NOT_FOUND")
else:
    s = s.replace(marker, block + marker, 1)
    open(p, "w").write(s)
    print("PATCHED")
