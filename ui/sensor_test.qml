import QtQuick 2.12
import QtSensors 5.0

Item {
    width: 100; height: 100
    Accelerometer {
        id: acc
        active: true
        dataRate: 10
        onReadingChanged: console.log("ACCEL", reading.x.toFixed(2), reading.y.toFixed(2), reading.z.toFixed(2))
    }
    OrientationSensor {
        id: ori
        active: true
        onReadingChanged: console.log("ORIENT", reading.orientation)
    }
    Timer { interval: 3000; running: true; onTriggered: Qt.quit() }
}
