#!/usr/bin/env python3
"""Rewrite the diagnostic timer with per-field try/catch so one bad property
cannot swallow the whole log line."""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()

start = t.find('    // A23 diagnostics: print only when something changes')
end = t.find('    property bool orientationLocked: OrientationLock.enabled')
if start < 0 or end < 0:
    raise SystemExit('anchors missing')

block = '''    // A23 diagnostics: print only when something changes, so the log stays short.
    Timer {
        interval: 2000
        running: true
        repeat: true
        property string last: ""
        property int count: 0
        function v(name, getter) {
            try {
                return " " + name + "=" + getter()
            } catch (e) {
                return " " + name + "=ERR(" + e + ")"
            }
        }
        onTriggered: {
            count++
            var s = ""
            s += v("sup", function () { return supportedOrientations })
            s += v("shellSup", function () { return shell.supportedOrientations })
            s += v("devSup", function () { return deviceConfiguration.supportedOrientations })
            s += v("native", function () { return orientations.native_ })
            s += v("prim", function () { return deviceConfiguration.primaryOrientation })
            s += v("ori", function () { return orientation })
            s += v("phys", function () { return physicalOrientation })
            s += v("acc", function () { return acceptedOrientationAngle })
            s += v("lock", function () { return orientationLocked })
            s += v("chg", function () { return orientationChangesEnabled })
            if (s !== last || count < 3) {
                last = s
                console.log("A23D" + s)
            }
        }
    }

'''

t = t[:start] + block + t[end:]
open(QML, 'w').write(t)
print('rewritten')
