import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

PanelWindow {
    id: root

    readonly property bool isInstalling: PackageService.isInstalling
    readonly property bool installSuccess: PackageService.installSuccess
    readonly property bool installFailed: PackageService.installFailed
    readonly property string activePackage: PackageService.activePackage
    readonly property bool shouldShow: PackageService.showPill

    property bool isExpanded: false

    readonly property string pillLabel: {
        if (!root.activePackage) return "Package"
        if (root.installSuccess) return root.activePackage + " ✓"
        if (root.installFailed) return root.activePackage + " ✕"
        return root.activePackage
    }

    onIsExpandedChanged: {
        PackageService.isPopupOpen = root.isExpanded
    }

    Connections {
        target: PackageService
        function onRequestToggle() {
            root.isExpanded = !root.isExpanded
        }
    }

    visible: root.shouldShow

    WlrLayershell.namespace: "mirai-pkg-pill"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isExpanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        item: root.isExpanded ? screenScrim : containerCard
    }

    Item {
        id: screenScrim
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            enabled: root.isExpanded
            onClicked: {
                root.isExpanded = false
            }
        }

        Shortcut {
            enabled: root.isExpanded
            sequence: "Escape"
            onActivated: {
                root.isExpanded = false
            }
        }
    }

    Text {
        id: labelMeasure
        text: root.pillLabel
        font.family: Fonts.uiFont
        font.pixelSize: Fonts.sizeRegular
        font.weight: Fonts.weightMedium
        visible: false
    }

    Rectangle {
        id: containerCard
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 0
        anchors.rightMargin: Appearance.barMarginHorizontal

        readonly property real collapsedW: Math.min(280, Math.max(120, Math.round(labelMeasure.implicitWidth + 68)))
        readonly property real collapsedH: Appearance.barHeight
        readonly property real expandedW: 540
        readonly property real expandedH: 420
        readonly property int notchRadius: Appearance.barRadius > 0 ? Appearance.barRadius : 16

        width: root.isExpanded ? expandedW : collapsedW
        height: root.isExpanded ? expandedH : collapsedH
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: notchRadius
        bottomRightRadius: notchRadius

        Behavior on width {
            NumberAnimation { duration: Motion.medium1; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            NumberAnimation { duration: Motion.medium2; easing.type: Easing.OutCubic }
        }

        color: ThemeService.withAlpha(ThemeService.bg, ThemeService.baseOpacity)

        border.color: {
            if (root.isExpanded) {
                if (root.installSuccess) return ThemeService.withAlpha(ThemeService.green, 0.55)
                if (root.installFailed) return ThemeService.withAlpha(ThemeService.red, 0.55)
                return (ConfigService.bar.showBorder || Appearance.barBorder)
                    ? ThemeService.selection
                    : Qt.rgba(1, 1, 1, 0.08)
            }
            return (ConfigService.bar.showBorder || Appearance.barBorder)
                ? ThemeService.selection
                : "transparent"
        }
        border.width: (root.isExpanded || ConfigService.bar.showBorder || Appearance.barBorder)
            ? Appearance.borderWidthThin
            : 0

        clip: true

        Behavior on color { ColorAnimation { duration: Motion.short3 } }
        Behavior on border.color { ColorAnimation { duration: Motion.short3 } }

        // VIEW 1: Collapsed Bar-Matching Notch Pill
        Item {
            id: collapsedView
            anchors.fill: parent
            visible: !root.isExpanded || containerCard.height < 60
            opacity: root.isExpanded ? 0.0 : 1.0

            Behavior on opacity {
                NumberAnimation { duration: Motion.short3 }
            }

            Rectangle {
                id: pillButtonSurface
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                height: Appearance.barButtonHeight
                radius: 10
                color: pillHoverArea.containsMouse ? ThemeService.surfaceContainerHigh : "transparent"
                scale: pillHoverArea.pressed ? 0.94 : (pillHoverArea.containsMouse ? 1.02 : 1.0)

                Behavior on color { ColorAnimation { duration: Motion.short3 } }
                Behavior on scale {
                    NumberAnimation {
                        duration: Motion.short3
                        easing.type: Easing.OutBack
                        easing.overshoot: Motion.springOvershoot
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: Appearance.spacingMedium - 2

                    Item {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        Layout.alignment: Qt.AlignVCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: root.installSuccess ? "check" : (root.installFailed ? "close" : "spinner")
                            size: Fonts.scale(13)
                            color: root.installSuccess ? ThemeService.green : (root.installFailed ? ThemeService.red : ThemeService.accent)

                            RotationAnimation on rotation {
                                running: root.isInstalling
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 1000
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: root.pillLabel
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeRegular
                        font.weight: Fonts.weightMedium
                        color: root.installSuccess
                            ? ThemeService.green
                            : (root.installFailed ? ThemeService.red : ThemeService.fg)
                        elide: Text.ElideRight
                    }

                    MiraiIcon {
                        Layout.preferredWidth: 12
                        Layout.alignment: Qt.AlignVCenter
                        name: "chevronDown"
                        size: Fonts.scale(10)
                        color: ThemeService.fgMuted
                    }
                }

                MouseArea {
                    id: pillHoverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.isExpanded = true
                    }
                }
            }
        }

        // VIEW 2: Expanded Live Installation Instance
        Item {
            id: expandedView
            anchors.fill: parent
            anchors.margins: 14
            visible: root.isExpanded && containerCard.height > 60
            opacity: root.isExpanded ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: 180 }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 10

                // 1. Status Header
                Rectangle {
                    Layout.fillWidth: true
                    height: 52
                    radius: 12
                    border.width: 0
                    color: root.installSuccess
                        ? ThemeService.withAlpha(ThemeService.green, 0.15)
                        : (root.installFailed ? ThemeService.withAlpha(ThemeService.red, 0.15) : ThemeService.withAlpha(ThemeService.surfaceHighest, 0.50))

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 12

                        Item {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignVCenter

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: root.installSuccess ? "check" : (root.installFailed ? "close" : "spinner")
                                size: 18
                                color: root.installSuccess ? ThemeService.green : (root.installFailed ? ThemeService.red : ThemeService.accent)

                                RotationAnimation on rotation {
                                    running: root.isInstalling
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: 1000
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            RowLayout {
                                spacing: 8
                                Text {
                                    text: root.activePackage || "Package"
                                    font.family: Fonts.uiFont
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: ThemeService.bright_foreground
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    radius: 4
                                    border.width: 0
                                    color: root.installSuccess
                                        ? ThemeService.withAlpha(ThemeService.green, 0.25)
                                        : (root.installFailed ? ThemeService.withAlpha(ThemeService.red, 0.25) : ThemeService.withAlpha(ThemeService.accent, 0.25))
                                    implicitWidth: statusBadgeText.implicitWidth + 8
                                    implicitHeight: 18

                                    Text {
                                        id: statusBadgeText
                                        anchors.centerIn: parent
                                        text: root.installSuccess ? "INSTALLED" : (root.installFailed ? "FAILED" : "INSTALLING")
                                        font.family: Fonts.uiFont
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: root.installSuccess ? ThemeService.green : (root.installFailed ? ThemeService.red : ThemeService.accent)
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.installSuccess
                                    ? "Package is now installed and ready to use."
                                    : (root.installFailed
                                        ? ("Failed to install (Exit code: " + PackageService.activeExitCode + ")")
                                        : "Processing dependencies, build files, and package installation via yay...")
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                color: ThemeService.muted
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            id: hdrActionBtn
                            radius: 8
                            border.width: 0
                            color: root.isInstalling
                                ? (hdrActionMouse.containsMouse ? ThemeService.withAlpha(ThemeService.red, 0.35) : ThemeService.withAlpha(ThemeService.red, 0.20))
                                : (hdrActionMouse.containsMouse ? ThemeService.withAlpha(ThemeService.surfaceHighest, 1.0) : ThemeService.withAlpha(ThemeService.surfaceHighest, 0.70))
                            implicitWidth: hdrActionText.implicitWidth + 18
                            implicitHeight: 28
                            Layout.alignment: Qt.AlignVCenter

                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: hdrActionText
                                anchors.centerIn: parent
                                text: root.isInstalling ? "Cancel" : "Dismiss"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                font.bold: true
                                color: root.isInstalling ? ThemeService.red : ThemeService.bright_foreground
                            }

                            MouseArea {
                                id: hdrActionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.isInstalling) {
                                        PackageService.cancelInstall()
                                    } else {
                                        root.isExpanded = false
                                        PackageService.dismiss()
                                    }
                                }
                            }
                        }

                        Rectangle {
                            radius: 6
                            border.width: 0
                            color: collapseMouse.containsMouse ? ThemeService.withAlpha(ThemeService.surfaceHighest, 0.8) : "transparent"
                            implicitWidth: 26
                            implicitHeight: 26
                            Layout.alignment: Qt.AlignVCenter

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "chevronUp"
                                size: 14
                                color: ThemeService.muted
                            }

                            MouseArea {
                                id: collapseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.isExpanded = false
                                }
                            }
                        }
                    }
                }

                // 2. Terminal Log Box Container
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    border.width: 1
                    border.color: ThemeService.withAlpha(ThemeService.border, 0.20)
                    color: ThemeService.withAlpha(ThemeService.bgDark, 0.98)
                    clip: true

                    ListView {
                        id: logListView
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 2
                        model: PackageService.logModel
                        clip: true

                        delegate: Text {
                            width: logListView.width
                            text: model.text || ""
                            font.family: Fonts.monoFont
                            font.pixelSize: 11
                            readonly property bool isErrorLine: /^(error:|==> ERROR:|:: error|fatal:|Failed to )/i.test(text.trim())
                            readonly property bool isHeaderLine: /^(==>|->)/.test(text.trim())
                            readonly property bool isWarningLine: /^(warning:|==> WARNING:)/i.test(text.trim())

                            color: isErrorLine ? ThemeService.red : (isHeaderLine ? ThemeService.accent : (isWarningLine ? ThemeService.yellow : ThemeService.fg))
                            wrapMode: Text.WrapAnywhere
                        }

                        onCountChanged: {
                            if (logListView.count > 0) {
                                logListView.positionViewAtEnd()
                            }
                        }
                    }
                }

                // 3. Footer Bar: Status & Copy Logs
                RowLayout {
                    Layout.fillWidth: true
                    height: 26
                    spacing: 8

                    Text {
                        text: root.isInstalling
                            ? "● Live installation output"
                            : (root.installSuccess ? "✓ Transaction completed" : "✕ Process terminated")
                        font.family: Fonts.uiFont
                        font.pixelSize: 11
                        font.weight: Fonts.weightMedium
                        color: root.isInstalling ? ThemeService.accent : (root.installSuccess ? ThemeService.green : ThemeService.red)
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        id: copyBtn
                        radius: 6
                        border.width: 0
                        color: copyMouse.containsMouse
                            ? ThemeService.withAlpha(ThemeService.surfaceHighest, 0.9)
                            : ThemeService.withAlpha(ThemeService.surfaceHighest, 0.5)
                        implicitWidth: copyContentRow.implicitWidth + 14
                        implicitHeight: 24
                        Layout.alignment: Qt.AlignVCenter

                        property bool copied: false
                        Timer {
                            id: copiedTimer
                            interval: 1800
                            repeat: false
                            onTriggered: copyBtn.copied = false
                        }

                        RowLayout {
                            id: copyContentRow
                            anchors.centerIn: parent
                            spacing: 5

                            MiraiIcon {
                                name: copyBtn.copied ? "check" : "clipboard"
                                size: 11
                                color: copyBtn.copied ? ThemeService.green : ThemeService.muted
                            }

                            Text {
                                text: copyBtn.copied ? "Copied!" : "Copy Logs"
                                font.family: Fonts.uiFont
                                font.pixelSize: 10
                                font.bold: true
                                color: copyBtn.copied ? ThemeService.green : ThemeService.fg
                            }
                        }

                        MouseArea {
                            id: copyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!PackageService.logModel) return
                                var lines = []
                                for (var i = 0; i < PackageService.logModel.count; i++) {
                                    lines.push(PackageService.logModel.get(i).text || "")
                                }
                                var allText = lines.join("\n")
                                Quickshell.execDetached(["wl-copy", allText])
                                copyBtn.copied = true
                                copiedTimer.restart()
                            }
                        }
                    }
                }
            }
        }
    }
}
