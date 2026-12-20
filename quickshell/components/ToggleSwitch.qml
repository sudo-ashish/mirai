import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    property bool checked: false
    property bool interactive: true
    signal toggled()

    implicitWidth: Appearance.toggleTrackWidth
    implicitHeight: Appearance.toggleTrackHeight
    width: implicitWidth
    height: implicitHeight

    // M3 Expressive Pill Switch
    Rectangle {
        id: track
        anchors.fill: parent
        radius: Appearance.toggleTrackRadius
        color: root.checked ? ThemeService.accent : ThemeService.surfaceHigh
        border.color: root.checked ? "transparent" : ThemeService.withAlpha(ThemeService.fgMuted, 0.40)
        border.width: root.checked ? 0 : 1

        scale: mouseArea.pressed ? 0.94 : (mouseArea.containsMouse ? 1.03 : 1.0)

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
            width: Appearance.toggleThumbSize
            height: Appearance.toggleThumbSize
            radius: Appearance.toggleThumbSize / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? (track.width - width - 3) : 3
            color: root.checked ? ThemeService.bgDarker : ThemeService.fgMuted

            Behavior on x {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.15
                }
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
