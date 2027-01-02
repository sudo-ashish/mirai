import QtQuick
import "../../../theme"
import "../../../services"

Item {
    id: root

    property bool checked: false
    property bool interactive: true
    signal toggled()

    implicitWidth: Fonts.scale(48)
    implicitHeight: Fonts.scale(26)
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? ThemeService.accent : ThemeService.bgDarker
        border.color: root.checked ? "transparent" : ThemeService.withAlpha(ThemeService.border, 0.75)
        border.width: root.checked ? 0 : 1

        scale: mouseArea.pressed ? 0.95 : (mouseArea.containsMouse ? 1.03 : 1.0)

        Behavior on scale {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Behavior on color {
            ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Behavior on border.color {
            ColorAnimation { duration: 180 }
        }

        Rectangle {
            id: thumb
            readonly property real pad: root.checked ? 3 : 4
            width: parent.height - (pad * 2)
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? (track.width - width - pad) : pad
            color: root.checked ? ThemeService.accentForeground : ThemeService.fgMuted

            Behavior on x {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.15
                }
            }

            Behavior on width {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Behavior on color {
                ColorAnimation { duration: 180 }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
