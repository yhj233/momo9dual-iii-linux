/*
 * Wi-Fi password dialog, drawn inside the Lomiri shell scene.
 *
 * Transport is a local SQLite database (QtQuick.LocalStorage), NOT HTTP.
 * Reason: while NetworkManager asks for a password it has already taken the
 * wireless interface down, and Qt then marks the whole shell process as
 * offline -- every XMLHttpRequest, even to 127.0.0.1, is answered from the
 * cache and never sent ("Not connected to the internet ... served only from
 * the cache").  file:// XHR goes through the same network stack and stalls
 * too.  LocalStorage only touches SQLite, so it is immune.
 *
 * kv table:  req = {"id":N,"ssid":"..."}   ans = {"id":N,"psk":"..."}
 * a23-nm-agent.py writes req and polls ans.
 */
import QtQuick 2.12
import QtQuick.LocalStorage 2.0

Item {
    id: root

    property string mode: "hidden"      // hidden | ask
    property int reqId: 0
    property string ssid: ""
    property string secret: ""
    property bool shift: false
    property string lastReq: ""
    property string seenReq: ""
    property var db: null

    visible: mode === "ask"

    function openDb() {
        if (root.db)
            return root.db;
        root.db = LocalStorage.openDatabaseSync("a23wifi", "1.0", "wifi prompt", 200000);
        root.db.transaction(function (tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)");
        });
        return root.db;
    }

    function publish(k, v) {
        try {
            var d = root.openDb();
            d.transaction(function (tx) {
                tx.executeSql("INSERT OR REPLACE INTO kv (k, v) VALUES (?, ?)", [k, v]);
            });
        } catch (e) {
            console.log("A23WIFI db write failed " + e);
        }
    }

    function poll() {
        try {
            var d = root.openDb();
            d.transaction(function (tx) {
                var r = tx.executeSql("SELECT v FROM kv WHERE k = 'req'");
                if (r.rows.length)
                    root.lastReq = r.rows.item(0).v;
            });
        } catch (e) {
            console.log("A23WIFI db read failed " + e);
            return;
        }
        if (root.lastReq === root.seenReq)
            return;
        root.seenReq = root.lastReq;
        var txt = root.lastReq;
        if (!txt)
            return;
        var o;
        try { o = JSON.parse(txt); } catch (e) { return; }
        if (!o.id) {
            if (root.mode === "ask")
                root.mode = "hidden";
            return;
        }
        if (o.id !== root.reqId && o.ssid) {
            root.reqId = o.id;
            root.ssid = o.ssid;
            root.secret = "";
            root.shift = false;
            root.mode = "ask";
            console.log("A23WIFI show id=" + o.id + " ssid=" + o.ssid);
        }
    }

    function press(k) {
        if (k === "BK") {
            root.secret = root.secret.slice(0, -1);
        } else if (k === "CL") {
            root.secret = "";
        } else if (k === "SH") {
            root.shift = !root.shift;
        } else if (k === "SP") {
            root.secret += " ";
        } else if (k === "OK") {
            console.log("A23WIFI submit len=" + root.secret.length);
            root.publish("ans", JSON.stringify({ id: root.reqId, psk: root.secret }));
            root.mode = "hidden";
        } else if (k === "NO") {
            root.publish("ans", JSON.stringify({ id: root.reqId, psk: "" }));
            root.mode = "hidden";
        } else {
            root.secret += k;
        }
    }

    Component.onCompleted: {
        root.openDb();
        console.log("A23WIFI db ready path-ok=" + (root.db !== null));
    }

    Timer {
        interval: 300
        running: true
        repeat: true
        onTriggered: root.poll()
    }

    // ---- veil -------------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: "#b4000000"

        MouseArea { anchors.fill: parent }   // swallow taps behind the dialog
    }

    // ---- panel ------------------------------------------------------------
    Rectangle {
        id: panel
        width: parent.width
        height: 320
        anchors.bottom: parent.bottom
        color: "#14161c"

        Row {
            id: head
            x: 12
            y: 10
            spacing: 10

            Text {
                text: "Wi-Fi 密码"
                color: "#f2f3f6"
                font.pixelSize: 20
                font.bold: true
            }
            Text {
                text: root.ssid
                color: "#8fd0ff"
                font.pixelSize: 20
                elide: Text.ElideRight
                width: 420
            }
        }

        Rectangle {
            id: field
            x: 12
            y: 44
            width: panel.width - 24
            height: 40
            radius: 4
            color: "#0b0d11"
            border.width: 1
            border.color: "#3a4050"

            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 10
                color: "#f2f3f6"
                font.pixelSize: 20
                text: root.secret.length ? new Array(root.secret.length + 1).join("•")
                                        : "输入密码"
                opacity: root.secret.length ? 1.0 : 0.45
            }
        }

        // ---- keypad -------------------------------------------------------
        Column {
            id: pad
            x: 6
            y: 92
            spacing: 4

            Repeater {
                model: [
                    "1234567890".split(""),
                    "qwertyuiop".split(""),
                    "asdfghjkl@".split(""),
                    ["SH", "z", "x", "c", "v", "b", "n", "m", ".", "-", "BK"]
                ]

                delegate: Row {
                    spacing: 4

                    Repeater {
                        model: modelData

                        delegate: Rectangle {
                            width: 40
                            height: 36
                            radius: 4
                            color: modelData === "SH" && root.shift ? "#2f6fb3"
                                 : (modelData === "BK" ? "#2a2f3a" : "#22262f")
                            border.width: 1
                            border.color: "#3a4050"

                            Text {
                                anchors.centerIn: parent
                                color: "#f2f3f6"
                                font.pixelSize: 18
                                font.bold: modelData === "SH" || modelData === "BK"
                                text: {
                                    if (modelData === "BK") return "⌫";
                                    if (modelData === "SH") return "⇧";
                                    if (root.shift) return modelData.toUpperCase();
                                    return modelData;
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.press(modelData)
                            }
                        }
                    }
                }
            }
        }

        // symbols + actions, right of the letter block
        Column {
            x: 6 + 11 * 44
            y: 92
            spacing: 4

            Repeater {
                model: [
                    ["_", "@", "#", "$"],
                    ["!", "%", "&", "*"],
                    ["+", "=", ":", "?"]
                ]

                delegate: Row {
                    spacing: 4

                    Repeater {
                        model: modelData

                        delegate: Rectangle {
                            width: 40
                            height: 36
                            radius: 4
                            color: "#22262f"
                            border.width: 1
                            border.color: "#3a4050"

                            Text {
                                anchors.centerIn: parent
                                color: "#f2f3f6"
                                font.pixelSize: 18
                                text: modelData
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.press(modelData)
                            }
                        }
                    }
                }
            }
        }

        // cancel / space / connect
        Rectangle {
            x: 6
            y: 92 + 4 * 40
            width: 150
            height: 40
            radius: 4
            color: "#2a2f3a"
            border.width: 1
            border.color: "#3a4050"
            Text {
                anchors.centerIn: parent
                color: "#f2f3f6"
                font.pixelSize: 18
                text: "取消"
            }
            MouseArea { anchors.fill: parent; onClicked: root.press("NO") }
        }

        Rectangle {
            x: 160
            y: 92 + 4 * 40
            width: 240
            height: 40
            radius: 4
            color: "#22262f"
            border.width: 1
            border.color: "#3a4050"
            Text {
                anchors.centerIn: parent
                color: "#f2f3f6"
                font.pixelSize: 18
                text: "空格"
            }
            MouseArea { anchors.fill: parent; onClicked: root.press("SP") }
        }

        Rectangle {
            x: 404
            y: 92 + 4 * 40
            width: 150
            height: 40
            radius: 4
            color: "#2f6a3f"
            border.width: 1
            border.color: "#4c8a5e"
            Text {
                anchors.centerIn: parent
                color: "#f2f3f6"
                font.pixelSize: 18
                font.bold: true
                text: "连接"
            }
            MouseArea { anchors.fill: parent; onClicked: root.press("OK") }
        }

        Rectangle {
            x: 560
            y: 92 + 4 * 40
            width: 110
            height: 40
            radius: 4
            color: "#2a2f3a"
            border.width: 1
            border.color: "#3a4050"
            Text {
                anchors.centerIn: parent
                color: "#f2f3f6"
                font.pixelSize: 18
                text: "清空"
            }
            MouseArea { anchors.fill: parent; onClicked: root.press("CL") }
        }
    }
}
