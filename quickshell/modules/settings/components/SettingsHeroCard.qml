import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"

Rectangle {
    id: root

    property string iconName: ""
    property color iconColor: ThemeService.accent
    property color iconBgColor: ThemeService.withAlpha(ThemeService.accent, 0.14)
    property string title: ""
    property string subtitle: ""

    implicitWidth: parent ? parent.width : 500
    implicitHeight: contentCol.implicitHeight + 48
    radius: 16
    color: ThemeService.bg
    border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
    border.width: 1

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        spacing: 10

        // Centered Circular Icon Badge
        Rectangle {
            visible: root.iconName.length > 0
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Fonts.scale(54)
            Layout.preferredHeight: Fonts.scale(54)
            radius: width / 2
            color: root.iconBgColor

            MiraiIcon {
                anchors.centerIn: parent
                name: root.iconName
                size: Fonts.scale(24)
                color: root.iconColor
            }
        }

        // Centered Page Title
        Text {
            Layout.fillWidth: true
            Layout.topMargin: 2
            visible: root.title.length > 0
            text: root.title
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeXl
            font.weight: Fonts.weightBold
            color: ThemeService.fgBright
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        // Centered Descriptive Subtitle
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: Fonts.scale(480)
            Layout.alignment: Qt.AlignHCenter
            visible: root.subtitle.length > 0
            text: root.subtitle
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeDefault
            color: ThemeService.fgMuted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }
    }
}
