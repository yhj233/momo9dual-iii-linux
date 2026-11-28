#!/usr/bin/env python3
"""Export the QtSensors accelerometer backend variables into the Lomiri session."""

import shutil
import sys

SESSION = '/usr/local/bin/lomiri-session'
BLOCK = '''# BMA222E accelerometer -> QtSensors linuxsys backend (see a23-accel.service).
# The generic plugin turns this accelerometer into a QOrientationSensor, which
# OrientedShell.qml uses for physicalOrientation.
export QT_ACCEL_FILEPATH=/run/a23/accel
export QT_ACCEL_DATADIVISOR=1
export QT_ACCEL_DELIMITER=,
'''

text = open(SESSION).read()
if 'QT_ACCEL_FILEPATH' in text:
    print('already patched')
    sys.exit(0)
anchor = 'export QT_IM_MODULE=\n'
if anchor not in text:
    sys.exit('anchor missing in ' + SESSION)
shutil.copy2(SESSION, SESSION + '.a23-pre-accel')
text = text.replace(anchor, anchor + '\n' + BLOCK, 1)
open(SESSION, 'w').write(text)
print('patched', SESSION)
print(open(SESSION).read()[:1200])
