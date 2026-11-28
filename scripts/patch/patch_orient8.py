#!/usr/bin/env python3
"""One-shot diagnostics: which orientations does the shell actually accept?"""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()

if 'A23D ' in t:
    print('already patched')
    raise SystemExit

anchor = "    property bool orientationLocked: OrientationLock.enabled"
assert anchor in t, 'anchor missing'

block = '''    // A23 diagnostics: print only when something changes, so the log stays short.
    Timer {
        interval: 2000
        running: true
        repeat: true
        property string last: ""
        onTriggered: {
            var s = "sup=" + supportedOrientations
                    + "/" + shell.supportedOrientations
                    + " dev=" + deviceConfiguration.supportedOrientations
                    + " native=" + orientations.native_
                    + " prim=" + deviceConfiguration.primaryOrientation
                    + " ori=" + orientation
                    + " phys=" + physicalOrientation
                    + " acc=" + acceptedOrientationAngle
                    + " lock=" + orientationLocked
                    + " chgEnabled=" + orientationChangesEnabled
            if (s !== last) {
                last = s
                console.log("A23D " + s)
            }
        }
    }

'''

t = t.replace(anchor, block + anchor, 1)
open(QML, 'w').write(t)
print('diagnostics inserted')
