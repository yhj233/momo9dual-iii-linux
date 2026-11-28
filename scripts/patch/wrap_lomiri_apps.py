#!/usr/bin/env python3
"""Route Lomiri apps through a23-app so they get the session environment.

Apps launched from the grid inherit the shell's environment, which lacks
WAYLAND_DISPLAY and PULSE_SERVER here; without them Qt picks a platform plugin
that cannot create a surface and the window stays on the blue splash colour.
"""

import glob
import re

APPS = [
    "lomiri-filemanager-app",
    "lomiri-clock-app",
    "lomiri-calculator-app",
    "lomiri-music-app",
    "lomiri-docviewer-app",
    "lomiri-mediaplayer-app",
    "lomiri-terminal-app",
    "lomiri-system-settings",
    "lomiri-camera-app",
]

WRAPPER = "/usr/local/bin/a23-app"

for name in APPS:
    path = "/usr/share/applications/%s.desktop" % name
    try:
        text = open(path).read()
    except OSError:
        continue
    if WRAPPER in text:
        print("%-28s already wrapped" % name)
        continue
    new, n = re.subn(
        r"^Exec=(?!/usr/local/bin/a23-app)(\S+)",
        lambda m: "Exec=%s %s" % (WRAPPER, m.group(1)),
        text,
        count=1,
        flags=re.MULTILINE,
    )
    if n:
        open(path, "w").write(new)
        print("%-28s wrapped" % name)
    else:
        print("%-28s no Exec line" % name)
