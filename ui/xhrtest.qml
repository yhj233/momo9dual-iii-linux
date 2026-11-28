import QtQuick 2.9

Item {
    width: 64
    height: 64

    function httpGet() {
        var x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState === XMLHttpRequest.DONE)
                console.log("HTTP st=" + x.status + " body=" + x.responseText);
        };
        x.open("GET", "http://127.0.0.1:9532/req?t=" + Date.now(), true);
        x.send();
    }

    function fileGet() {
        var x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState === XMLHttpRequest.DONE)
                console.log("FILE st=" + x.status + " body=" + x.responseText);
        };
        x.open("GET", "file:///run/a23/wifi-req.json", true);
        x.send();
    }

    Timer {
        interval: 700
        running: true
        repeat: true
        onTriggered: { httpGet(); fileGet(); }
    }
}
