import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

Item {
    id: root

    // Display state bound to OsdService singleton with local overrides
    property bool opened: OsdService.visible
    property string iconKey: OsdService.iconKey || "speaker"
    property string message: OsdService.label
    property int value: Math.round(OsdService.value * 100)
    property int maxValue: 100
    property bool hasProgress: OsdService.type === "volume" || OsdService.type === "mic" || OsdService.type === "brightness"
    readonly property bool isMuted: OsdService.label === "Muted" || iconKey.toLowerCase().indexOf("mute") !== -1
    readonly property bool isOverMax: value > 100

    property int duration: 1500

    Timer {
        id: hideTimer
        interval: root.duration > 0 ? root.duration : 1500
        repeat: false
        onTriggered: {
            root.opened = false
            OsdService.close()
        }
    }

    function showOsd(toastIcon, toastMsg, toastVal, toastMax, hasProg, dur) {
        root.iconKey = toastIcon || "speaker"
        root.message = toastMsg || ""
        root.value = toastVal !== undefined ? toastVal : 0
        root.maxValue = toastMax || 100
        root.hasProgress = !!hasProg
        root.duration = dur || 1500

        closeAnim.stop()
        root.opened = true
        openAnim.restart()

        hideTimer.interval = root.duration
        hideTimer.restart()
    }

    function showToast(toastIcon, toastMsg, dur) {
        showOsd(toastIcon, toastMsg, 0, 100, false, dur || 1500)
    }

    function close() {
        root.opened = false
        OsdService.close()
    }

    // Material Design 3 (M3) Motion Controllers (Shared Axis Y + Z)
    property real animProgress: 0.0

    NumberAnimation {
        id: openAnim
        target: root
        property: "animProgress"
        to: 1.0
        duration: Motion.enterYDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedDecelerateCurve
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "animProgress"
        to: 0.0
        duration: Motion.exitYDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedAccelerateCurve
    }

    onOpenedChanged: {
        if (root.opened) {
            closeAnim.stop()
            openAnim.restart()
        } else {
            openAnim.stop()
            closeAnim.restart()
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Resident Wayland Layer Shell Surface
    // ─────────────────────────────────────────────────────────────────────────
    PanelWindow {
        id: panel

        screen: {
            if (!Quickshell.screens || Quickshell.screens.length === 0) return null
            var foc = Hyprland.focusedMonitor
            if (foc && foc.name) {
                for (var i = 0; i < Quickshell.screens.length; i++) {
                    if (Quickshell.screens[i].name === foc.name) {
                        return Quickshell.screens[i]
                    }
                }
            }
            return Quickshell.screens[0]
        }

        visible: root.opened || closeAnim.running

        anchors { bottom: true; left: true; right: true }
        implicitHeight: 140
        color: "transparent"

        WlrLayershell.namespace: "mirai-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        // Visual-only click-through: empty input mask passes all clicks straight through
        mask: Region {}

        Rectangle {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Appearance.osdBottomMargin
            radius: Appearance.osdRadius
            color: ThemeService.withAlpha(ThemeService.bg, ThemeService.baseOpacity)
            border.color: ThemeService.withAlpha(ThemeService.border, 0.28)
            border.width: 1
            antialiasing: true
            width: Math.max(120, contentRow.implicitWidth + 38)
            height: Appearance.osdHeight

            transformOrigin: Item.Center
            opacity: root.animProgress
            scale: Motion.enterZScaleStart + (1.0 - Motion.enterZScaleStart) * root.animProgress
            transform: Translate {
                y: (1.0 - root.animProgress) * 20
            }

            Row {
                id: contentRow
                anchors.centerIn: parent
                spacing: Appearance.osdSpacing

                // OSD Icon
                MiraiIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.iconKey
                    size: Fonts.sizeTitle
                    color: {
                        if (root.isMuted) return ThemeService.danger
                        if (root.isOverMax) return ThemeService.warning
                        return ThemeService.bright_foreground
                    }
                }

                // Progress Bar (Volume & Brightness)
                Rectangle {
                    visible: root.hasProgress
                    anchors.verticalCenter: parent.verticalCenter
                    width: Appearance.osdTrackWidth
                    height: Appearance.osdTrackHeight
                    radius: Appearance.osdTrackRadius
                    color: ThemeService.withAlpha(ThemeService.selection, 0.25)

                    Rectangle {
                        height: parent.height
                        radius: Appearance.osdTrackRadius
                        color: {
                            if (root.isMuted) return ThemeService.danger
                            if (root.isOverMax) return ThemeService.warning
                            return ThemeService.accent
                        }
                        width: parent.width * Math.min(1.0, Math.max(0.0, root.value / root.maxValue))

                        Behavior on width {
                            enabled: root.opened
                            NumberAnimation { duration: 60; easing.type: Easing.OutQuad }
                        }
                    }
                }

                // Value or Message label
                Text {
                    visible: root.message !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.message
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeRegular
                    font.weight: Fonts.weightSemiBold
                    color: {
                        if (root.isMuted) return ThemeService.danger
                        if (root.isOverMax) return ThemeService.warning
                        return ThemeService.bright_foreground
                    }
                }
            }
        }
    }
}
