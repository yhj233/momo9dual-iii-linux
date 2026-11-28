#!/usr/bin/env python3
"""Drop the diagnostic block; keep a plain accelerometer."""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()
start = t.find('    Accelerometer {')
end = t.find('    OrientationSensor {')
if start < 0 or end < 0 or end < start:
    raise SystemExit('anchors missing')
block = """    Accelerometer {
        id: a23Accelerometer
        active: true
        dataRate: 20
    }

"""
t = t[:start] + block + t[end:]
open(QML, 'w').write(t)
print('cleaned')
print(t[start:start+200])
