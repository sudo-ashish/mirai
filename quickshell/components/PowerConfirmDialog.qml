import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: root

    readonly property bool isOpen: PowerService.confirmOpen

    visible: root.isOpen
    screen: PowerService.targetScreen ? PowerService.targetScreen : null
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    WlrLayershell.namespace: "mirai-confirm"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    // Keyboard navigation (Esc to cancel, Enter/Return to execute)
    Item {
        id: keyHandler
        anchors.fill: parent
        focus: root.isOpen

        Keys.onEscapePressed: {
            PowerService.cancelConfirm()
        }
        Keys.onReturnPressed: {
            PowerService.executeConfirmed()
        }
        Keys.onEnterPressed: {
            PowerService.executeConfirmed()
        }
    }

    onVisibleChanged: {
        if (visible) {
            keyHandler.forceActiveFocus()
        }
    }

    // Semi-transparent backdrop overlay
    Rectangle {
        anchors.fill: parent
        color: ThemeService.withAlpha(ThemeService.bgDarker, ThemeService.scrimOpacity)
        opacity: root.isOpen ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: Motion.medium1
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standardCurve
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                PowerService.cancelConfirm()
            }
        }
    }

    // Centered Confirmation Dialog Box (M3 Shared Axis Z)
    Rectangle {
        id: dialogCard
        width: 380
        height: 190
        anchors.centerIn: parent
        radius: Appearance.dialogRadius
        color: ThemeService.withAlpha(ThemeService.bg, ThemeService.baseOpacity)
        border.color: ThemeService.selection
        border.width: Appearance.borderWidthThin

        opacity: root.isOpen ? 1.0 : 0.0
        scale: root.isOpen ? 1.0 : Motion.enterZScaleStart

        Behavior on opacity {
            NumberAnimation {
                duration: root.isOpen ? Motion.enterZDuration : Motion.exitZDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isOpen ? Motion.enterZEasing : Motion.exitZEasing
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.isOpen ? Motion.enterZDuration : Motion.exitZDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isOpen ? Motion.enterZEasing : Motion.exitZEasing
            }
        }

        // Prevent clicks on the card from falling through to the backdrop
        MouseArea {
            anchors.fill: parent
            propagateComposedEvents: true
            onClicked: function(mouse) { mouse.accepted = false }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Appearance.paddingXl + 2 // 22px
            spacing: Appearance.spacingXl

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacingXl

                // Action Icon Badge
                Rectangle {
                    width: Appearance.osdHeight
                    height: Appearance.osdHeight
                    radius: Appearance.radiusPill
                    readonly property bool isUrgent: PowerService.confirmAction === "shutdown" || PowerService.confirmAction === "poweroff"
                    color: ThemeService.bgDarker
                    border.color: isUrgent ? ThemeService.danger : ThemeService.warning
                    border.width: Appearance.borderWidthThin

                    MiraiIcon {
                        anchors.centerIn: parent
                        name: PowerService.confirmIconKey || "power"
                        size: Fonts.sizeTitle
                        color: parent.isUrgent ? ThemeService.danger : ThemeService.warning
                    }
                }

                // Title and prompt text
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacingSmall

                    Text {
                        Layout.fillWidth: true
                        text: PowerService.confirmTitle
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeLarge
                        font.bold: true
                        color: ThemeService.fg
                    }

                    Text {
                        Layout.fillWidth: true
                        text: PowerService.confirmMessage
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeSmall
                        color: ThemeService.fgMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Action Buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacingLarge

                // Cancel Button
                Rectangle {
                    id: cancelBtn
                    Layout.fillWidth: true
                    height: Appearance.popupHeaderHeight
                    radius: Appearance.buttonRadius
                    color: cancelMouse.containsMouse ? ThemeService.surface : ThemeService.bgDark
                    border.color: cancelMouse.containsMouse ? ThemeService.accent : ThemeService.selection
                    border.width: Appearance.borderWidthThin

                    Row {
                        anchors.centerIn: parent
                        spacing: Appearance.spacingMedium - 2 // 6px

                        MiraiIcon {
                            name: "close"
                            size: Fonts.sizeRegular
                            color: cancelMouse.containsMouse ? ThemeService.fg : ThemeService.fgMuted
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Cancel"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSmall
                            font.bold: true
                            color: cancelMouse.containsMouse ? ThemeService.fg : ThemeService.fgMuted
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: cancelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            PowerService.cancelConfirm()
                        }
                    }
                }

                // Confirm Action Button
                Rectangle {
                    id: confirmBtn
                    Layout.fillWidth: true
                    height: Appearance.popupHeaderHeight
                    radius: Appearance.buttonRadius
                    readonly property bool isUrgent: PowerService.confirmAction === "shutdown" || PowerService.confirmAction === "poweroff"
                    readonly property color themeColor: isUrgent ? ThemeService.danger : ThemeService.warning

                    color: {
                        if (confirmMouse.containsMouse) return themeColor
                        return ThemeService.selection
                    }
                    border.color: themeColor
                    border.width: Appearance.borderWidthThin

                    Row {
                        anchors.centerIn: parent
                        spacing: Appearance.spacingMedium - 2 // 6px

                        MiraiIcon {
                            name: PowerService.confirmIconKey || "power"
                            size: Fonts.sizeRegular
                            color: confirmMouse.containsMouse ? ThemeService.bgDarker : confirmBtn.themeColor
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: (PowerService.confirmAction === "shutdown" || PowerService.confirmAction === "poweroff") ? "Power Off" : "Restart"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSmall
                            font.bold: true
                            color: confirmMouse.containsMouse ? ThemeService.bgDarker : ThemeService.fg
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: confirmMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            PowerService.executeConfirmed()
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "powerconfirm"

        function test(): string {
            PowerService.requestShutdown(null)
            return "testing"
        }

        function cancel(): string {
            PowerService.cancelConfirm()
            return "cancelled"
        }

        function ping(): string {
            return "pong"
        }
    }
}
