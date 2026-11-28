"""Two small fixes applied straight to the installed QML on the device.

1. A23Keyboard.qml  - start collapsed.  The on-screen keyboard used to cover the
   bottom of the screen at boot and had to be dismissed by hand every time.

2. background settings plugin - write org.gnome.desktop.background picture-uri.
   Lomiri's background panel stores the wallpaper through AccountsService
   (SetBackgroundFile), but this image ships the stock accounts-daemon which has
   no such property, so the call fails silently and the desktop never changes.
   The shell reads the GSettings key instead, so mirror the prepared file there.
"""

import io
import shutil
import sys

KB = "/usr/share/lomiri/qml/Components/A23Keyboard.qml"
MP = "/usr/share/lomiri-system-settings/qml-plugins/background/MainPage.qml"
UJ = "/usr/share/lomiri-system-settings/qml-plugins/background/utilities.js"

# ---------------------------------------------------------------- keyboard ----
shutil.copy2(KB, KB + ".a23-pre-collapsed")
s = io.open(KB, encoding="utf-8").read()

old = "    property bool collapsed: false"
new = "    property bool collapsed: true   // start as a strip; idle collapse stays"
if old not in s:
    sys.exit("keyboard anchor not found")
s = s.replace(old, new)

anchor = """    function poke() {
        idleTimer.restart();
    }"""
addition = """    function poke() {
        idleTimer.restart();
    }

    // Expand as soon as something on screen actually wants text input, so the
    // strip is the default state but typing still works without a manual tap.
    Timer {
        interval: 300
        running: true
        repeat: true
        onTriggered: {
            try {
                if (root.collapsed && Qt.inputMethod && Qt.inputMethod.visible) {
                    root.collapsed = false;
                    root.poke();
                }
            } catch (e) {
            }
        }
    }"""
if anchor not in s:
    sys.exit("poke anchor not found")
s = s.replace(anchor, addition)
io.open(KB, "w", encoding="utf-8", newline="\n").write(s)
print("keyboard patched")

# --------------------------------------------------------------- wallpaper ----
shutil.copy2(MP, MP + ".a23-pre-gsettings")
s = io.open(MP, encoding="utf-8").read()

anchor = """    // qml bindings for background stuff
    LomiriBackgroundPanel {
        id: backgroundPanel
    }"""
addition = """    // qml bindings for background stuff
    LomiriBackgroundPanel {
        id: backgroundPanel
    }

    // The shell resolves the wallpaper from this key.  SetBackgroundFile on
    // accounts-daemon does not exist on this image, so the panel would save
    // nothing visible; mirror the prepared file here as well.
    GSettings {
        id: bgSettings
        schema.id: "org.gnome.desktop.background"
    }

    function applyWallpaper(uri) {
        var s = "" + uri;
        if (s.length === 0)
            return;
        bgSettings.pictureUri = s;
        console.log("A23WALL set picture-uri=" + s);
    }"""
if anchor not in s:
    sys.exit("MainPage anchor not found")
s = s.replace(anchor, addition)
io.open(MP, "w", encoding="utf-8", newline="\n").write(s)

shutil.copy2(UJ, UJ + ".a23-pre-gsettings")
s = io.open(UJ, encoding="utf-8").read()

old = """function setBackground(uri) {
    backgroundPanel.backgroundFile = backgroundPanel.prepareBackgroundFile(uri, true);
}"""
new = """function setBackground(uri) {
    var prepared = backgroundPanel.prepareBackgroundFile(uri, true);
    // Do this first: assigning backgroundFile writes accounts-daemon, which
    // fails on this image and would otherwise be the last thing that happens.
    mainPage.applyWallpaper(prepared);
    backgroundPanel.backgroundFile = prepared;
}"""
if old not in s:
    sys.exit("utilities anchor not found")
s = s.replace(old, new)
io.open(UJ, "w", encoding="utf-8", newline="\n").write(s)
print("wallpaper patched")
