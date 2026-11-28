#!/usr/bin/env python3
"""Add one-shot diagnostics: is the accelerometer backend alive inside lomiri?"""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()
if 'A23ACCEL init' in t:
    print('already'); raise SystemExit
old = """    Accelerometer {
        id: a23Accelerometer
        active: true
        dataRate: 20
    }"""
new = """    Accelerometer {
        id: a23Accelerometer
        active: true
        dataRate: 20
        property int seen: 0
        Component.onCompleted: console.log("A23ACCEL init ident=" + identifier
                                            + " err=" + error + " active=" + active)
        onErrorChanged: console.log("A23ACCEL err=" + error)
        onReadingChanged: {
            if (seen < 3) {
                seen++
                console.log("A23ACCEL xyz " + reading.x + " " + reading.y + " " + reading.z)
            }
        }
    }"""
assert old in t, 'anchor missing'
open(QML, 'w').write(t.replace(old, new, 1))
print('diagnostics added')
