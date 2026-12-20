import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"

Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property color iconColor: ThemeService.accent
    property color iconBgColor: ThemeService.withAlpha(iconColor, 0.14)
    property string valueLabel: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property var stops: []
    property bool muted: false
    property color fillColor: muted ? ThemeService.fgMuted : ThemeService.accent
    property bool showDivider: false
    property bool highlighted: false

    signal moved(real val)

    width: parent ? parent.width : implicitWidth
    implicitWidth: 500
    implicitHeight: contentCol.implicitHeight + 28

    Rectangle {
        anchors.fill: parent
        color: root.highlighted ? ThemeService.withAlpha(ThemeService.accent, 0.08) : "transparent"
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                visible: root.iconName.length > 0
                Layout.preferredWidth: Fonts.scale(28)
                Layout.preferredHeight: Fonts.scale(28)
                Layout.alignment: Qt.AlignVCenter
                radius: width / 2
                color: root.iconBgColor

                MiraiIcon {
                    anchors.centerIn: parent
                    name: root.iconName
                    size: Fonts.scale(14)
                    color: root.iconColor
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: root.title
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeBase
                    font.weight: Fonts.weightMedium
                    color: ThemeService.fgBright
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.subtitle.length > 0
                    text: root.subtitle
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeSm
                    color: ThemeService.fgMuted
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: root.valueLabel.length > 0
                text: root.valueLabel
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeDefault
                font.weight: Fonts.weightMedium
                color: root.muted ? ThemeService.danger : ThemeService.fgMuted
            }
        }

        SettingsSlider {
            id: sliderControl
            Layout.fillWidth: true
            value: root.value
            from: root.from
            to: root.to
            stops: root.stops
            muted: root.muted
            fillColor: root.fillColor
            onMoved: function(val) {
                root.value = val;
                root.moved(val);
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 1
        color: ThemeService.withAlpha(ThemeService.border, 0.28)
        visible: root.showDivider
    }
}
