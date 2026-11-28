#!/usr/bin/env python3
"""Drive Lomiri's physicalOrientation from the BMA222E accelerometer.

The stock OrientedShell.qml takes physicalOrientation straight from
QtQuickWindow.Screen.orientation, which the wayland-egl platform never
updates on this board, so the shell can never rotate.

QtSensors is already linked into lomiri.  The linuxsys backend reads raw
accelerometer values from a file, and the generic plugin turns that
accelerometer into a QOrientationSensor (QAccelerometerFilter).  a23-accel
writes /run/a23/accel every 100 ms, so all that is missing is binding the
two together here.

QOrientationReading::Orientation values (NOT the Qt.ScreenOrientation bits):
    1 Portrait, 2 Landscape, 3 InvertedPortrait, 4 InvertedLandscape,
    5 FaceUp, 6 FaceDown
FaceUp / FaceDown leave the last orientation in place, so laying the tablet
on a table does not flip the screen.
"""

import os
import re
import shutil
import sys

QML = '/usr/share/lomiri/qml/OrientedShell.qml'
BACKUP = QML + '.a23-pre-orient'

OLD_PROP = '    property int physicalOrientation: QtQuickWindow.Screen.orientation'

NEW_PROP = '''    // A23: wayland-egl never updates Screen.orientation, so follow the
    // BMA222E accelerometer (a23-accel -> QT_ACCEL_FILEPATH -> linuxsys
    // backend -> generic orientation filter).
    property int a23SensorOrientation: 0
    property int physicalOrientation: a23SensorOrientation !== 0
                                        ? a23SensorOrientation
                                        : QtQuickWindow.Screen.orientation

    OrientationSensor {
        id: a23OrientationSensor
        active: true
        onReadingChanged: {
            var o = reading.orientation
            if (o === 1)
                root.a23SensorOrientation = Qt.PortraitOrientation
            else if (o === 2)
                root.a23SensorOrientation = Qt.LandscapeOrientation
            else if (o === 3)
                root.a23SensorOrientation = Qt.InvertedPortraitOrientation
            else if (o === 4)
                root.a23SensorOrientation = Qt.InvertedLandscapeOrientation
            // 5 = FaceUp, 6 = FaceDown: keep the current orientation
        }
    }'''


def main():
    text = open(QML).read()
    if 'a23SensorOrientation' in text:
        print('already patched')
        return 0
    if OLD_PROP not in text:
        sys.exit('anchor not found in ' + QML)
    if not os.path.exists(BACKUP):
        shutil.copy2(QML, BACKUP)
        print('backup ->', BACKUP)

    # QtSensors import next to the other imports
    if 'import QtSensors' not in text:
        text = text.replace('import GSettings 1.0',
                            'import GSettings 1.0\nimport QtSensors 5.0', 1)
    text = text.replace(OLD_PROP, NEW_PROP, 1)
    open(QML, 'w').write(text)
    print('patched', QML)
    # sanity: the OrientationSensor must not shadow root's id
    for i, line in enumerate(text.splitlines(), 1):
        if 'a23SensorOrientation' in line:
            print('%4d: %s' % (i, line))
    return 0


if __name__ == '__main__':
    sys.exit(main())
