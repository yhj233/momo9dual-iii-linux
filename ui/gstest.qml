import QtQuick 2.12
import GSettings 1.0

Item {
    width: 64
    height: 64

    GSettings {
        id: bg
        schema.id: "org.gnome.desktop.background"
    }

    Component.onCompleted: {
        console.log("GSTEST read=" + bg.pictureUri);
        bg.pictureUri = "file:///usr/share/backgrounds/Dragonfly_by_Bolly.jpg";
        console.log("GSTEST wrote, now=" + bg.pictureUri);
        Qt.quit();
    }
}
