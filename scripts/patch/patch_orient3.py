#!/usr/bin/env python3
"""FaceUp/FaceDown -> landscape, so laying the tablet flat is always upright."""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()
old = """            else if (o === 4)
                root.a23SensorOrientation = Qt.InvertedLandscapeOrientation
            // 5 = FaceUp, 6 = FaceDown: keep the current orientation"""
new = """            else if (o === 4)
                root.a23SensorOrientation = Qt.InvertedLandscapeOrientation
            else if (o === 5 || o === 6)
                // flat on a table carries no direction; the panel is landscape
                root.a23SensorOrientation = Qt.LandscapeOrientation"""
if 'o === 5 || o === 6' in t:
    print('already patched')
else:
    assert old in t, 'anchor missing'
    open(QML, 'w').write(t.replace(old, new, 1))
    print('patched flat -> landscape')
