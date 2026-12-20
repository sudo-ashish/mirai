import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"
import "widgets"

PanelWindow {
    id: root

    visible: ConfigService.bar.visible && Appearance.barVisible

    property bool sysmonOpen: false
    onSysmonOpenChanged: {
        if (root.sysmonOpen) {
            SysmonService.retain()
        } else {
            SysmonService.release()
        }
    }

    Component.onDestruction: {
        if (root.sysmonOpen) {
            SysmonService.release()
        }
    }

    function toggleSysmon() {
        root.sysmonOpen = !root.sysmonOpen
    }

    // Pill layout style configuration (compact, clock)
    readonly property string barMode: ConfigService.bar.pillStyle || "compact"
    readonly property bool isClockMode: barMode === "clock"

    // Panel anchors: top attached, centered horizontally (notch design)
    anchors {
        top: true
    }

    // Outer screen margins
    margins {
        left: Appearance.barMarginHorizontal
        right: Appearance.barMarginHorizontal
        top: 0
        bottom: 0
    }

    // Pointer hover tracking
    property bool isHovered: false

    Timer {
        id: unhoverTimer
        interval: 280
        repeat: false
        onTriggered: {
            if (!barHoverHandler.hovered) {
                root.isHovered = false
            }
        }
    }

    // Check if any popup is active
    readonly property bool anyPopupOpen: (clockWidget && clockWidget.popupOpen)
        || (nowBarPill && nowBarPill.popupOpen)
        || (audioWidget && audioWidget.popupOpen)
        || (batteryWidget && batteryWidget.popupOpen)
        || (bluetoothWidget && bluetoothWidget.popupOpen)
        || (networkWidget && networkWidget.popupOpen)

    // In clock mode, expand when hovered or when any popup is open or sysmon is open
    readonly property bool isExpanded: !isClockMode || isHovered || anyPopupOpen || sysmonOpen

    readonly property real totalContentWidth: leftSection.width + clockWidget.width + rightSection.width + (Appearance.barSectionSpacing * 4)

    Text {
        id: collapsedTimeMeasure
        visible: false
        text: clockWidget ? clockWidget.formatTime(clockWidget.now) : "00:00"
        font.family: Fonts.monoFont
        font.pixelSize: Fonts.sizeRegular
        font.weight: Fonts.weightMedium
    }

    readonly property real collapsedWidth: Math.max(56, Math.round(collapsedTimeMeasure.implicitWidth + (Appearance.buttonPadding * 2) + 12))
    readonly property real sysmonWidth: 640
    readonly property real expandedWidth: Math.round(root.totalContentWidth + (Appearance.barMarginHorizontal * 2))

    implicitHeight: Appearance.barHeight + 125
    implicitWidth: Math.max(root.expandedWidth, root.sysmonWidth)

    color: "transparent"

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "mirai-bar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Appearance.barHeight

    // Wayland input region tracking the animated barBackground card
    Region {
        id: barInputRegion
        item: barBackground
    }

    mask: barInputRegion

    // Unified background surface with rounded bottom corners (compact notch design)
    Rectangle {
        id: barBackground
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        height: root.sysmonOpen ? (Appearance.barHeight + sysmonDrawer.implicitHeight + 12) : Appearance.barHeight
        width: root.isExpanded ? (root.sysmonOpen ? Math.max(root.expandedWidth, root.sysmonWidth) : root.expandedWidth) : root.collapsedWidth
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: Appearance.barRadius > 0 ? Appearance.barRadius : 16
        bottomRightRadius: Appearance.barRadius > 0 ? Appearance.barRadius : 16
        color: ThemeService.withAlpha(ThemeService.bg, ThemeService.baseOpacity)
        border.color: (ConfigService.bar.showBorder || Appearance.barBorder) ? ThemeService.selection : "transparent"
        border.width: (ConfigService.bar.showBorder || Appearance.barBorder) ? Appearance.borderWidthThin : 0
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: Motion.medium1
                easing.type: Easing.OutCubic
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: Motion.medium2
                easing.type: Easing.OutCubic
            }
        }

        HoverHandler {
            id: barHoverHandler
            onHoveredChanged: {
                if (hovered) {
                    unhoverTimer.stop()
                    root.isHovered = true
                } else {
                    unhoverTimer.restart()
                }
            }
        }

        // Collapsed Clock View (shown only when collapsed in clock mode)
        Item {
            id: collapsedClock
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            height: Appearance.barHeight
            visible: opacity > 0.01
            opacity: root.isExpanded ? 0.0 : 1.0

            Behavior on opacity {
                NumberAnimation { duration: Motion.short3 }
            }

            Text {
                id: collapsedTimeText
                anchors.centerIn: parent
                text: clockWidget ? clockWidget.formatTime(clockWidget.now) : ""
                font.family: Fonts.monoFont
                font.pixelSize: Fonts.sizeRegular
                font.weight: Fonts.weightMedium
                color: ThemeService.fg
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: clockWidget.toggle()
            }
        }

        // Expanded Bar View (compact bar layout)
        Item {
            id: barContainer
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.expandedWidth
            height: Appearance.barHeight
            visible: opacity > 0.01
            opacity: root.isExpanded ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: Motion.short4 }
            }

            // Left section: workspace switcher and media pill
            Row {
                id: leftSection
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.barSectionSpacing
                width: implicitWidth
                height: implicitHeight
                x: Appearance.barMarginHorizontal

                WorkspacesWidget {
                    screenName: (root.screen && root.screen.name) ? root.screen.name : ""
                }

                NowBarPill {
                    id: nowBarPill
                }
            }

            // Center section: date and clock
            ClockWidget {
                id: clockWidget
                anchors.verticalCenter: parent.verticalCenter
                x: leftSection.x + leftSection.width + (Appearance.barSectionSpacing * 2)
            }

            // Right section: hardware and status controls
            Row {
                id: rightSection
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.barSpacing
                width: implicitWidth
                height: implicitHeight
                x: clockWidget.x + clockWidget.width + (Appearance.barSectionSpacing * 2)

                BluetoothWidget {
                    id: bluetoothWidget
                }

                NetworkWidget {
                    id: networkWidget
                }

                AudioWidget {
                    id: audioWidget
                }

                BatteryWidget {
                    id: batteryWidget
                }
            }
        }

        // Downward Expanding System Resource Monitoring Drawer
        SysmonDrawer {
            id: sysmonDrawer
            anchors.top: barContainer.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            visible: opacity > 0.01
            opacity: root.sysmonOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: Motion.short3 }
            }
        }
    }

    // IPC handler for external popup toggles and pill style control
    IpcHandler {
        target: "barpopups"

        function toggle(name: string): string {
            if (name === "clock") clockWidget.toggle()
            else if (name === "battery") batteryWidget.toggle()
            else if (name === "network") networkWidget.toggle()
            else if (name === "audio") audioWidget.toggle()
            else if (name === "bluetooth") bluetoothWidget.toggle()
            else if (name === "sysmon" || name === "monitoring" || name === "system") root.toggleSysmon()
            return "ok"
        }

        function setMode(newMode: string): string {
            var m = String(newMode || "").trim().toLowerCase()
            if (m === "clock" || m === "minimal" || m === "peek" || m === "clock-pill") {
                ConfigService.setPillStyle("clock")
                return "ok: clock"
            } else if (m === "compact" || m === "normal" || m === "full") {
                ConfigService.setPillStyle("compact")
                return "ok: compact"
            }
            return "error: unknown mode"
        }

        function getMode(): string {
            return root.barMode
        }

        function toggleMode(): string {
            var next = (root.barMode === "clock") ? "compact" : "clock"
            ConfigService.setPillStyle(next)
            return "ok: " + next
        }
    }
}
