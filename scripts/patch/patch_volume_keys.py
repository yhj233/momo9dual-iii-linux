#!/usr/bin/env python3
"""Stop the shell from handling the volume keys.

On Qt 5.15 VolumeControl's `actionGroup.actionObject.activate()` does not
exist (QDBusActionGroup::action() hands back a plain map), so pressing a
volume key only produced a TypeError and never changed the mixer.  The keys
are handled by a23-power-key.py instead, which steps the PipeWire sink by 5%.
"""

QML = "/usr/share/lomiri/qml/Shell.qml"

OLD = """        onVolumeDownTriggered: volumeControl.volumeDown();
        onVolumeUpTriggered: volumeControl.volumeUp();"""

NEW = """        // Volume keys belong to a23-power-key.py (5% steps via wpctl).
        // VolumeControl.actionObject has no activate() on Qt 5.15, so these
        // bindings threw a TypeError and never touched the mixer.
        // onVolumeDownTriggered: volumeControl.volumeDown();
        // onVolumeUpTriggered: volumeControl.volumeUp();"""

text = open(QML).read()
if "Volume keys belong to a23-power-key.py" in text:
    print("already patched")
elif OLD in text:
    open(QML, "w").write(text.replace(OLD, NEW, 1))
    print("patched")
else:
    print("anchor missing")
