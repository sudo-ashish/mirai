import QtQuick
import "modules/launcher/views"

Window {
    visible: true
    width: 112
    height: 112

    Rectangle {
        id: frame
        anchors.fill: parent
        color: "black"
        PowerView {
            launcher: ({ currentView: "power", powerIndex: 0, powerActions: [{ iconKey: "lock" }] })
        }
    }

    Timer {
        running: true
        interval: 600
        onTriggered: frame.grabToImage(result => {
            result.saveToFile("lock.png")
            Qt.quit()
        })
    }
}
