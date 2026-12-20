import QtQuick
import "../../../theme"
import "../../../services"
import "../../../components"

Rectangle {
    id: root

    property string screenName: ""

    readonly property var monitorWorkspaces: HyprlandService.workspacesForMonitor(root.screenName)
    readonly property var workspaceIds: {
        var ids = [1, 2, 3, 4, 5]
        var list = (monitorWorkspaces && monitorWorkspaces.length > 0)
            ? monitorWorkspaces
            : ((HyprlandService.workspacesModel && HyprlandService.workspacesModel.values) ? HyprlandService.workspacesModel.values : [])
        for (var i = 0; i < list.length; i++) {
            var ws = list[i]
            if (ws && ws.id > 0 && ws.id <= 10 && ids.indexOf(ws.id) === -1) {
                var isOcc = (ws.toplevels && ws.toplevels.values && ws.toplevels.values.length > 0)
                if (isOcc || ws.id === root.activeWorkspaceId) {
                    ids.push(ws.id)
                }
            }
        }
        ids.sort(function(a, b) { return a - b })
        return ids
    }
    readonly property int activeWorkspaceId: HyprlandService.activeWorkspaceIdForMonitor(root.screenName)

    implicitHeight: Appearance.barButtonHeight
    implicitWidth: wsRow.implicitWidth + (Appearance.workspacesPaddingHorizontal * 2)
    radius: height / 2

    color: ThemeService.blurEnabled ? ThemeService.withAlpha(ThemeService.bgDark, 0.75) : ThemeService.bgDark
    border.color: Appearance.barBorder ? ThemeService.selection : "transparent"
    border.width: Appearance.barBorder ? Appearance.borderWidthThin : 0
    antialiasing: true

    WheelHandler {
        onWheel: (event) => {
            if (event.angleDelta.y < 0) {
                HyprlandService.nextWorkspace()
            } else if (event.angleDelta.y > 0) {
                HyprlandService.prevWorkspace()
            }
        }
    }

    Row {
        id: wsRow
        anchors.centerIn: parent
        spacing: Appearance.workspacesSpacing
        height: parent.height - (Appearance.workspacesPaddingVertical * 2)

        Repeater {
            model: root.workspaceIds

            Rectangle {
                id: wsCapsule
                required property int modelData

                readonly property bool isActive: root.activeWorkspaceId === modelData
                readonly property bool isOccupied: {
                    if (!HyprlandService.workspacesModel || !HyprlandService.workspacesModel.values) return false
                    var list = HyprlandService.workspacesModel.values
                    for (var i = 0; i < list.length; i++) {
                        var ws = list[i]
                        if (ws && ws.id === modelData) {
                            return Boolean(ws.toplevels && ws.toplevels.values && ws.toplevels.values.length > 0)
                        }
                    }
                    return false
                }

                height: parent.height
                width: isActive ? Appearance.workspacesActiveCapsuleWidth : Appearance.workspacesCapsuleWidth
                radius: height / 2
                antialiasing: true

                color: {
                    if (isActive) return ThemeService.accent
                    if (wsMouse.containsMouse) return ThemeService.withAlpha(ThemeService.fg, 0.16)
                    return ThemeService.withAlpha(ThemeService.fg, 0.08)
                }

                Behavior on width {
                    NumberAnimation {
                        duration: Motion.medium1
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.emphasizedCurve
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Motion.colorDuration
                    }
                }

                // Inactive workspace indicator: circular dot
                Rectangle {
                    id: dot
                    anchors.centerIn: parent
                    width: Appearance.workspacesDotSize
                    height: Appearance.workspacesDotSize
                    radius: width / 2
                    visible: !wsCapsule.isActive
                    color: "#ffffff"
                    opacity: wsCapsule.isOccupied ? 1.0 : 0.28
                    antialiasing: true

                    Behavior on opacity {
                        NumberAnimation { duration: Appearance.animDurationNormal }
                    }
                }

                // Active workspace indicator: user manual icon defined in Icons.qml
                MiraiIcon {
                    id: activeIcon
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: Appearance.workspacesIconOffsetX
                    anchors.verticalCenterOffset: Appearance.workspacesIconOffsetY
                    visible: wsCapsule.isActive
                    glyph: Icons.workspaceActive || Icons.workspace || ""
                    size: Appearance.workspacesIconSize
                    color: ThemeService.bgDark
                }

                MouseArea {
                    id: wsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: HyprlandService.switchToWorkspace(wsCapsule.modelData)
                }
            }
        }
    }
}
