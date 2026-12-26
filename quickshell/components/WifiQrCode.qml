import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: root

    property color backgroundColor: ThemeService.fgBright
    property color foregroundColor: ThemeService.bgDarker

    readonly property int size: NetworkService.qrSize > 0 ? NetworkService.qrSize : 1
    readonly property real cellSize: size > 0 ? (width / size) : 0

    color: backgroundColor
    radius: Appearance.radiusSmall
    clip: true

    Grid {
        anchors.fill: parent
        columns: root.size

        Repeater {
            model: root.size * root.size

            Rectangle {
                required property int index
                readonly property int r: Math.floor(index / root.size)
                readonly property int c: index % root.size

                width: root.cellSize
                height: root.cellSize
                color: (NetworkService.qrMatrix.length > r && NetworkService.qrMatrix[r].charAt(c) === "1")
                    ? root.foregroundColor : "transparent"
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: NetworkService.qrLoading
        text: "Generating QR..."
        font.family: Fonts.uiFont
        font.pixelSize: 11
        color: root.foregroundColor
    }

    Text {
        anchors.centerIn: parent
        width: Math.max(0, root.width - 16)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: !NetworkService.qrLoading && NetworkService.qrSize === 0
        text: NetworkService.qrError || "No QR available"
        font.family: Fonts.uiFont
        font.pixelSize: 10
        color: ThemeService.danger
    }
}
