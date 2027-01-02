import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"

Rectangle {
    id: root

    property string iconName: ""
    property color iconColor: ThemeService.accent
    property color iconBgColor: ThemeService.withAlpha(iconColor, 0.14)
    property string title: ""
    property string subtitle: ""
    property string valueText: ""
    property bool showArrow: false
    property bool clickable: false
    activeFocusOnTab: clickable
    Keys.onReturnPressed: if (clickable) clicked()
    Keys.onSpacePressed: if (clickable) clicked()
    border.width: activeFocus ? 1 : 0
    border.color: ThemeService.accent
    property bool showDivider: false
    property bool highlighted: false

    signal clicked()
    default property alias control: controlSlot.data

    width: parent ? parent.width : implicitWidth
    implicitWidth: 500
    implicitHeight: Math.max(Fonts.scale(52), contentLayout.implicitHeight + 22)
    color: {
        if (root.clickable && mouseArea.containsMouse) {
            return ThemeService.withAlpha(ThemeService.surface, 0.65);
        }
        if (root.highlighted) {
            return ThemeService.withAlpha(ThemeService.accent, 0.08);
        }
        return "transparent";
    }

    Behavior on color {
        ColorAnimation { duration: Motion.short3 }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (root.clickable) {
                root.clicked();
            }
        }
    }

    RowLayout {
        id: contentLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 12

        // Optional Circular Icon Badge
        Rectangle {
            id: iconBadge
            visible: root.iconName.length > 0
            Layout.preferredWidth: Fonts.scale(34)
            Layout.preferredHeight: Fonts.scale(34)
            Layout.alignment: Qt.AlignVCenter
            radius: width / 2
            color: root.iconBgColor

            MiraiIcon {
                anchors.centerIn: parent
                name: root.iconName
                size: Fonts.scale(18)
                color: root.iconColor
            }
        }

        // Title & Optional Subtitle
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.title
                wrapMode: Text.Wrap
                maximumLineCount: 2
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
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        // Custom Control Slot
        Row {
            id: controlSlot
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: 8
        }

        // Optional Trailing Value + Navigation Arrow
        RowLayout {
            visible: root.valueText.length > 0 || root.showArrow
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: 6

            Text {
                visible: root.valueText.length > 0
                text: root.valueText
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeDefault
                color: ThemeService.fgMuted
                elide: Text.ElideRight
                Layout.maximumWidth: Fonts.scale(200)
            }

            MiraiIcon {
                visible: root.showArrow
                name: "arrowRight"
                size: Fonts.scale(17)
                color: (root.clickable && mouseArea.containsMouse) ? ThemeService.fgBright : ThemeService.fgMuted
            }
        }
    }

    // Subtle Symmetric Inset Hairline Divider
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
