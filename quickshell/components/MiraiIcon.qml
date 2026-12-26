import QtQuick
import "../theme"
import "../services"

Text {
    id: root

    property string name: ""
    property string glyph: ""
    property int size: Icons.sizeNormal
    property bool bold: false

    text: glyph.length > 0 ? glyph : (name.length > 0 ? Icons.glyph(name) : "")
    font.family: Icons.effectiveFont(text)
    font.pixelSize: size
    font.bold: bold
    font.hintingPreference: Font.PreferNoHinting
    color: ThemeService.fg
    // Native rasterization avoids SDF distance-field cutouts on variable-font icon contours.
    renderType: Text.NativeRendering

    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
