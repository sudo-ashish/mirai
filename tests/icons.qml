import QtQuick
import "components"
import "services"
import "theme"

Window {
    id: win
    visible: true
    width: 576
    height: 576
    property int step: -1
    readonly property var sizes: [15, 16, 19, 22, 28]
    readonly property var names: Object.keys(Icons._dict).concat(["not_a_real_material_ligature"])

    Grid {
        id: grid
        columns: 12
        Repeater {
            model: 144
            delegate: Rectangle {
                required property int index
                width: 48
                height: 48
                color: "black"
                MiraiIcon {
                    anchors.centerIn: parent
                    size: win.sizes[Math.floor(Math.max(win.step, 0) / 2)]
                    name: win.names[parent.index] || ""
                    spinning: false
                }
            }
        }
    }

    MiraiIcon {
        id: busy
        name: "spinner"
        visible: true
    }

    Timer {
        id: render
        running: true
        interval: 120
        onTriggered: {
            if (win.step < 0) {
                if (!busy.rotation) return
                busy.name = "check"
                if (busy.rotation !== 0) return
                win.step = 0
                render.restart()
                return
            }
            const pack = ConfigService.appearance.iconPack
            const size = win.sizes[Math.floor(win.step / 2)]
            grid.grabToImage(result => {
                if (!result.saveToFile(pack + "-" + size + ".png")) return
                if (++win.step === win.sizes.length * 2) {
                    Qt.quit()
                    return
                }
                ConfigService.appearance = {iconPack: win.step % 2 ? "nerd" : "material"}
                render.restart()
            })
        }
    }
}
