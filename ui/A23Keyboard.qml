/*
 * A23 on-screen keyboard, rendered inside the Lomiri shell scene.
 *
 * Why here: Lomiri (qtmir) renders the whole screen through its own Qt scene
 * graph and hands that buffer straight to KMS. Mir's scene - and therefore any
 * wlroots layer-shell surface from a separate client - never reaches the panel,
 * even though it shows up in screencopy grabs. Drawing the keyboard as a shell
 * item is the only way to make it actually visible, keep it pinned to the
 * bottom edge, and not steal keyboard focus from the focused application.
 *
 * Key presses are forwarded over loopback HTTP to a23-kbd-bridge.py, which
 * writes them into the existing a23-kbd2 FIFO; a23-kbd2 does the
 * zwp_virtual_keyboard_v1 injection.
 *
 * Layout follows what a terminal actually needs: Esc / Tab / Ctrl on the top
 * row, arrow keys in a cluster, a wide space bar, and the symbols that show up
 * in shell commands (/ - ~ |) within reach.
 */
import QtQuick 2.12

Item {
    id: root

    property bool shiftOn: false
    property bool ctrlOn: false
    property bool collapsed: false

    readonly property int rowCount: 5
    readonly property int stripHeight: 30
    readonly property int idleMs: 20000

    // k = payload sent to the injector, t = glyph shown, w = width weight
    readonly property var rows: [
        [
            {k:"ESC",  t:"esc",  w:1},
            {k:"TAB",  t:"tab",  w:1},
            {k:"CTRL", t:"ctrl", w:1},
            {k:"UP",   t:"\u25b2", w:1},
            {k:"DOWN", t:"\u25bc", w:1},
            {k:"LEFT", t:"\u25c0", w:1},
            {k:"RIGHT",t:"\u25b6", w:1},
            {k:"/",    t:"/",    w:1},
            {k:"-",    t:"-",    w:1},
            {k:"HIDE", t:"hide", w:1}
        ],
        [
            {k:"1",t:"1",w:1}, {k:"2",t:"2",w:1}, {k:"3",t:"3",w:1},
            {k:"4",t:"4",w:1}, {k:"5",t:"5",w:1}, {k:"6",t:"6",w:1},
            {k:"7",t:"7",w:1}, {k:"8",t:"8",w:1}, {k:"9",t:"9",w:1},
            {k:"0",t:"0",w:1}, {k:"=",t:"=",w:1},
            {k:"~",t:"~",w:1}, {k:"|",t:"|",w:1},
            {k:"BACK", t:"\u232b", w:1}
        ],
        [
            {k:"q",t:"q",w:1}, {k:"w",t:"w",w:1}, {k:"e",t:"e",w:1},
            {k:"r",t:"r",w:1}, {k:"t",t:"t",w:1}, {k:"y",t:"y",w:1},
            {k:"u",t:"u",w:1}, {k:"i",t:"i",w:1}, {k:"o",t:"o",w:1},
            {k:"p",t:"p",w:1}, {k:"[",t:"[",w:1}, {k:"]",t:"]",w:1}
        ],
        [
            {k:"SHIFT", t:"\u21e7", w:1.5},
            {k:"a",t:"a",w:1}, {k:"s",t:"s",w:1}, {k:"d",t:"d",w:1},
            {k:"f",t:"f",w:1}, {k:"g",t:"g",w:1}, {k:"h",t:"h",w:1},
            {k:"j",t:"j",w:1}, {k:"k",t:"k",w:1}, {k:"l",t:"l",w:1},
            {k:";",t:";",w:1}, {k:"'",t:"'",w:1}
        ],
        [
            {k:"z",t:"z",w:1}, {k:"x",t:"x",w:1}, {k:"c",t:"c",w:1},
            {k:"v",t:"v",w:1}, {k:"b",t:"b",w:1}, {k:"n",t:"n",w:1},
            {k:"m",t:"m",w:1}, {k:",",t:",",w:1}, {k:".",t:".",w:1},
            {k:"SPACE", t:"space", w:2.5},
            {k:"ENTER", t:"\u23ce", w:1.5}
        ]
    ]

    Component.onCompleted: console.log("A23KBD ready w=" + width + " h=" + height
                                       + " rows=" + root.rowCount)

    // Collapsing on idle keeps the panel out of the way while the user is only
    // reading output; any key press or the strip restarts the countdown.
    Timer {
        id: idleTimer
        interval: root.idleMs
        running: !root.collapsed
        repeat: false
        onTriggered: root.collapsed = true
    }

    function poke() {
        idleTimer.restart();
    }

    function send(c) {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "http://127.0.0.1:9530/k?c=" + encodeURIComponent(c), true);
        xhr.send();
        poke();
    }

    function activate(key) {
        var k = key.k;

        if (k === "SHIFT") { shiftOn = !shiftOn; poke(); return; }
        if (k === "CTRL")  { ctrlOn = !ctrlOn;  poke(); return; }
        if (k === "HIDE")  { collapsed = true;  return; }

        if (k.length === 1) {
            var ch = k;
            if (shiftOn && ch >= "a" && ch <= "z") ch = ch.toUpperCase();
            send(ctrlOn ? "CTRL+" + ch : ch);
            shiftOn = false;
            ctrlOn = false;
            return;
        }

        send(ctrlOn ? "CTRL+" + k : k);
        ctrlOn = false;
    }

    Item {
        id: panel
        anchors.fill: parent
        visible: !root.collapsed

        Rectangle {
            anchors.fill: parent
            color: "#14161c"
        }

        Column {
            id: keyColumn
            anchors.fill: parent

            Repeater {
                model: root.rows

                delegate: Item {
                    id: rowItem
                    width: keyColumn.width
                    height: keyColumn.height / root.rowCount
                    property var keys: modelData
                    property real totalW: {
                        var s = 0;
                        for (var i = 0; i < keys.length; i++) s += keys[i].w;
                        return s > 0 ? s : 1;
                    }

                    Row {
                        anchors.fill: parent

                        Repeater {
                            model: rowItem.keys

                            delegate: Rectangle {
                                id: keyRect
                                width: rowItem.width * modelData.w / rowItem.totalW
                                height: rowItem.height
                                border.width: 1
                                border.color: "#7d828c"
                                property string payload: modelData.k
                                property string glyph: modelData.t
                                property bool keyPressed: false
                                color: {
                                    if (payload === "SHIFT" && root.shiftOn) return "#ffc640";
                                    if (payload === "CTRL" && root.ctrlOn) return "#7fc8ff";
                                    if (payload === "HIDE") return "#c2565a";
                                    return keyPressed ? "#ffc640" : "#f2f3f6";
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: keyRect.glyph
                                    color: "#0f1116"
                                    font.pixelSize: 15
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    preventStealing: true
                                    onPressed: {
                                        keyRect.keyPressed = true;
                                        var p = keyRect.mapToItem(null, mouse.x, mouse.y);
                                        console.log("A23TAP " + keyRect.payload
                                                    + " keyY=" + keyRect.mapToItem(null, 0, 0).y.toFixed(0)
                                                    + " scene=" + p.x.toFixed(0) + "," + p.y.toFixed(0));
                                    }
                                    onReleased: keyRect.keyPressed = false
                                    onCanceled: keyRect.keyPressed = false
                                    onClicked: root.activate({k: keyRect.payload})
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Collapsed handle: small, rounded, lifted off the very bottom edge so it
    // does not sit on top of the shell's own edge gestures.
    Rectangle {
        id: strip
        visible: root.collapsed
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: 150
        height: root.stripHeight
        radius: 15
        color: "#14161c"
        border.width: 1
        border.color: "#7d828c"

        Text {
            anchors.centerIn: parent
            text: "Keyboard"
            color: "#f2f3f6"
            font.pixelSize: 14
            font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            preventStealing: true
            onClicked: { root.collapsed = false; root.poke(); }
        }
    }
}
