import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    property string name: ""
    property string glyph: ""
    property int size: Icons.sizeNormal
    property bool bold: false
    property alias color: symbol.color
    property alias renderType: symbol.renderType
    property bool spinning: name === "spinner"
    property int spinDuration: 900

    // Keep the layout and rotation pivot stable across glyph and pack changes.
    anchors.alignWhenCentered: false
    implicitWidth: size
    implicitHeight: size

    property real spinAngle: 0
    rotation: spinning ? spinAngle : 0
    NumberAnimation on spinAngle {
        running: root.spinning && root.visible
        from: 0
        to: 360
        duration: root.spinDuration
        loops: Animation.Infinite
    }

    TextMetrics {
        id: metrics
        text: root.glyph || (root.name ? Icons.glyph(root.name) : "")
        font.family: Icons.effectiveFont(text)
        font.pixelSize: root.size
        font.bold: root.bold
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.NativeRendering
    }

    Text {
        id: symbol
        // Unsupported Material ligatures otherwise draw the entire identifier.
        readonly property bool missingSymbol: metrics.font.family === Icons.symbolFont
            && metrics.advanceWidth > root.size * 1.5
        readonly property bool nerd: missingSymbol || metrics.font.family === Icons.nerdFont
        text: missingSymbol ? Icons.fallbackGlyph(root.name, metrics.text) : metrics.text
        textFormat: Text.PlainText
        font.family: nerd ? Icons.nerdFont : Icons.symbolFont
        font.pixelSize: root.size
        font.bold: root.bold
        font.hintingPreference: Font.PreferNoHinting
        color: ThemeService.fg
        renderType: Text.NativeRendering

        // Material uses a square em. Its partial signal marks only occupy the
        // bottom of that square, so center those using their actual ink bounds.
        readonly property real centerToBaseline: {
            if (nerd) return root.size * Icons.nerdCenterToBaseline
            if (text === "wifi_1_bar" || text === "wifi_2_bar") {
                const ink = metrics.tightBoundingRect
                return -ink.y - ink.height / 2
            }
            return root.size / 2
        }
        x: (root.width - implicitWidth) / 2
        y: root.height / 2 + centerToBaseline - baselineOffset
    }
}
