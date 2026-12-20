import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"

Item {
    id: root

    property string title: ""
    default property alias content: containerColumn.data

    implicitWidth: parent ? parent.width : 500
    implicitHeight: mainLayout.implicitHeight

    ColumnLayout {
        id: mainLayout
        anchors.fill: parent
        spacing: 8

        // Clean Sentence/Title-Case Section Header
        Text {
            id: titleLabel
            visible: root.title.length > 0
            text: root.title
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeSm
            font.weight: Fonts.weightMedium
            color: ThemeService.fgMuted
            Layout.leftMargin: 6
        }

        // Elevated Surface Card
        Rectangle {
            id: cardRect
            Layout.fillWidth: true
            implicitHeight: containerColumn.implicitHeight
            radius: 15
            color: ThemeService.bg
            clip: true

            Column {
                id: containerColumn
                width: parent.width
            }

            // Crisp border overlay kept above row hover backgrounds
            Rectangle {
                anchors.fill: parent
                radius: cardRect.radius
                color: "transparent"
                border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
                border.width: 1
                z: 10
            }
        }
    }
}
