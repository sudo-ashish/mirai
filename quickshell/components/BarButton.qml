import QtQuick
import Quickshell
import "../theme"
import "../services"

Rectangle {
    id: root

    readonly property var window: QsWindow.window

    property string icon: ""
    property string iconKey: ""
    property string iconGlyph: ""
    property string text: ""
    property string textFont: Fonts.uiFont
    property Component customContent: null
    property bool active: false
    property bool accentActive: false
    property color customColor: "transparent"
    property int customPadding: Appearance.buttonPadding
    property int iconSize: Icons.sizeNormal
    property int textSize: Fonts.sizeRegular

    signal clicked()

    implicitWidth: Math.max(Appearance.barButtonHeight, contentRow.implicitWidth + (customPadding * 2))
    implicitHeight: Appearance.barButtonHeight
    width: implicitWidth
    height: implicitHeight
    radius: 10

    color: {
        if (active) return ThemeService.accentContainer
        if (mouseArea.containsMouse) return ThemeService.surfaceContainerHigh
        return "transparent"
    }

    scale: mouseArea.pressed ? 0.94 : (mouseArea.containsMouse ? 1.04 : 1.0)

    Behavior on scale {
        NumberAnimation {
            duration: Motion.short3
            easing.type: Easing.OutBack
            easing.overshoot: Motion.springOvershoot
        }
    }

    Behavior on color {
        ColorAnimation { duration: Motion.short3 }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: Appearance.spacingMedium - 2 // 6px

        Loader {
            visible: root.customContent !== null
            sourceComponent: root.customContent
            anchors.verticalCenter: parent.verticalCenter
        }

        MiraiIcon {
            visible: root.customContent === null && (root.icon.length > 0 || root.iconKey.length > 0 || root.iconGlyph.length > 0)
            name: root.iconKey.length > 0 ? root.iconKey : root.icon
            glyph: root.iconGlyph
            size: root.iconSize
            color: {
                if (root.accentActive || root.active) return ThemeService.accent
                if (root.customColor.a > 0) return root.customColor
                return ThemeService.fg
            }
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.customContent === null && root.text.length > 0
            text: root.text
            font.family: root.textFont
            font.pixelSize: root.textSize
            font.bold: root.active
            color: root.active ? ThemeService.accent : ThemeService.fg
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
