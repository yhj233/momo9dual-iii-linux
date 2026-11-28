/*
 * A23 power overlay, drawn inside the Lomiri shell scene (same reason as
 * A23Keyboard.qml: Mir's own scene never reaches the panel).
 *
 * a23-keyd watches the PMIC power key and publishes a mode on
 * http://127.0.0.1:9531/state :
 *      on    - normal desktop
 *      off   - backlight killed, black cover swallows taps, any tap wakes
 *      menu  - power menu (shutdown / restart / cancel)
 *
 * Button presses are sent back to the daemon with /act?do=...
 */
import QtQuick 2.12

Item {
    id: root

    property string mode: "on"
    readonly property string api: "http://127.0.0.1:9531"

    function poll() {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", root.api + "/state", true);
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (xhr.status !== 200)
                return;
            var s = String(xhr.responseText).replace(/\s+/g, "");
            if (s === "on" || s === "off" || s === "menu")
                root.mode = s;
        };
        xhr.send();
    }

    function act(what) {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", root.api + "/act?do=" + what, true);
        xhr.send();
        if (what === "wake" || what === "close")
            root.mode = "on";
    }

    Timer {
        interval: 400
        running: true
        repeat: true
        onTriggered: root.poll()
    }

    // ---- screen off -------------------------------------------------------
    // No black cover any more: the daemon drives the backlight to its real off
    // level, and covering the screen with a rectangle while the panel stayed
    // lit only produced a "black but glowing" screen.  Waking is done with the
    // power key, so nothing has to be drawn here for the off state.

    // ---- power menu -------------------------------------------------------
    Rectangle {
        id: veil
        anchors.fill: parent
        color: "#b4000000"
        visible: root.mode === "menu"

        MouseArea {
            anchors.fill: parent
            onClicked: root.act("close")
        }

        Rectangle {
            id: panel
            width: parent.width
            height: 150
            anchors.bottom: parent.bottom
            color: "#14161c"

            MouseArea {
                anchors.fill: parent
                // swallow taps so they do not reach the veil behind
            }

            Row {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                Repeater {
                    model: [
                        { t: "关机", k: "poweroff", c: "#c2565a" },
                        { t: "重启", k: "reboot",   c: "#2f3a4a" },
                        { t: "取消", k: "close",    c: "#2f3a4a" }
                    ]

                    delegate: Rectangle {
                        width: (panel.width - 16 - 16) / 3
                        height: panel.height - 16
                        radius: 6
                        color: modelData.c
                        border.width: 1
                        border.color: "#7d828c"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.t
                            color: "#f2f3f6"
                            font.pixelSize: 22
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.act(modelData.k)
                        }
                    }
                }
            }
        }
    }
}
