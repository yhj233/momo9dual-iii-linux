#!/usr/bin/env python3
"""Switch the orientation source from QtSensors to the LocalStorage channel."""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()

start = t.find('    // A23: wayland-egl never updates Screen.orientation')
end = t.find('    property bool orientationLocked')
if start < 0 or end < 0 or end < start:
    raise SystemExit('anchors missing')

block = '''    // A23: the orientation comes from a23-accel.service through
    // QtQuick.LocalStorage, the same channel the Wi-Fi password dialog uses.
    // QtSensors was not usable inside lomiri: qtmir creates its own
    // QOrientationSensor and the QML instance then never gets a reading.
    property int a23DbOrientation: 0
    property int physicalOrientation: a23DbOrientation !== 0
                                        ? a23DbOrientation
                                        : QtQuickWindow.Screen.orientation

    Timer {
        interval: 200
        running: true
        repeat: true
        onTriggered: {
            var db = LocalStorage.openDatabaseSync("a23orient", "1.0",
                                                   "a23 orientation", 100000)
            db.transaction(function (tx) {
                try {
                    var rs = tx.executeSql("SELECT v FROM kv WHERE k='orient'")
                    if (rs.rows.length > 0) {
                        var v = parseInt(rs.rows.item(0).v, 10)
                        if (v > 0)
                            root.a23DbOrientation = v
                    }
                } catch (e) {
                }
            })
        }
    }

'''
t = t[:start] + block + t[end:]

if 'import QtSensors' in t:
    t = t.replace('import QtSensors 5.0', 'import QtQuick.LocalStorage 2.0', 1)

t = t.replace('''        console.log("A23ORIENT physical=" + physicalOrientation
                    + " sensor=" + a23SensorOrientation
                    + " locked=" + orientationLocked)
''', '')
open(QML, 'w').write(t)
print('switched to LocalStorage')
print(t[max(0,start-200):start+900])
