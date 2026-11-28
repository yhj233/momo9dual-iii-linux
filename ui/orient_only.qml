import QtQuick 2.12
import QtSensors 5.0
Item {
    width: 100; height: 100
    OrientationSensor {
        id: ori
        active: true
        onReadingChanged: console.log("ORIENT_ONLY", reading.orientation)
    }
    Timer { interval: 2500; running: true; onTriggered: { console.log("DONE"); Qt.quit() } }
}
