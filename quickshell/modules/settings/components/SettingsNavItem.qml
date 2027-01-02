import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"

Rectangle {
    id: root
    required property var entry
    property bool selected: false
    property bool badge: false
    signal activated()
    implicitHeight: Math.max(Fonts.scale(40), line.implicitHeight + 10)
    radius: 11
    color: selected ? ThemeService.withAlpha(ThemeService.accent, 0.16)
                    : hover.hovered ? ThemeService.surface : "transparent"
    border.width: activeFocus ? 1 : 0
    border.color: ThemeService.accent
    activeFocusOnTab: true
    Keys.onReturnPressed: activated()
    Keys.onSpacePressed: activated()
    Accessible.name: entry.label
    Accessible.role: Accessible.Button
    Accessible.onPressAction: activated()
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: root.activated() }
    Behavior on color { ColorAnimation { duration: Motion.short3 } }
    RowLayout {
        id: line
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 10
        MiraiIcon {
            name: root.entry.icon
            size: Fonts.scale(19)
            color: root.selected ? ThemeService.accent : ThemeService.fgMuted
        }
        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true
            Text {
                visible: !!root.entry.category
                text: root.entry.category || ""
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeSm
                color: ThemeService.fgMuted
            }
            Text {
                Layout.fillWidth: true
                text: root.entry.label
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeBase
                font.weight: root.selected ? Fonts.weightSemiBold : Fonts.weightMedium
                color: root.selected ? ThemeService.accent : ThemeService.fgBright
                wrapMode: Text.Wrap
            }
        }
        Rectangle {
            visible: root.badge
            implicitWidth: 8
            implicitHeight: 8
            radius: 4
            color: ThemeService.accent
        }
    }
}
