#!/usr/bin/env python3
"""Second half of the orientation patch: keep an accelerometer running and log."""
import sys

QML = '/usr/share/lomiri/qml/OrientedShell.qml'
text = open(QML).read()

if 'a23Accelerometer' in text:
    print('already has accelerometer')
    sys.exit(0)

anchor = '''    OrientationSensor {
        id: a23OrientationSensor'''

block = '''    // The generic orientation sensor is implemented as an accelerometer
    // filter: with no accelerometer running in this process the reading stays
    // Undefined, which is exactly what happened on first try.  Keep one alive.
    Accelerometer {
        id: a23Accelerometer
        active: true
        dataRate: 20
    }

'''

if anchor not in text:
    sys.exit('anchor missing')
text = text.replace(anchor, block + anchor, 1)

old_handler = '''    onPhysicalOrientationChanged: {
        if (!orientationLocked) {'''
new_handler = '''    onPhysicalOrientationChanged: {
        console.log("A23ORIENT physical=" + physicalOrientation
                    + " sensor=" + a23SensorOrientation
                    + " locked=" + orientationLocked)
        if (!orientationLocked) {'''
if old_handler in text:
    text = text.replace(old_handler, new_handler, 1)

open(QML, 'w').write(text)
print('patched accelerometer + log')
