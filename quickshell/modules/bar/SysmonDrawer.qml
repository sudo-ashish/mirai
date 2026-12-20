import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

Item {
    id: root

    implicitHeight: 92
    implicitWidth: 640

    // Backward-compatible and clean public data bindings
    readonly property real cpuUsage: SysmonService.cpuUsage
    readonly property real ramUsage: SysmonService.ramPercent
    readonly property real diskUsage: SysmonService.storagePercent
    readonly property string netDown: SysmonService.netRxStr || "0 B/s"
    readonly property string netUp: SysmonService.netTxStr || "0 B/s"

    // Solid availability metrics (e.g., "7.9 GB", "35.3 GB")
    readonly property string ramAvail: SysmonService.ramAvailStr || "0 GB"
    readonly property string diskAvail: SysmonService.storageAvailStr || "0 GB"

    // Semantic accent colors with smooth threshold shifting
    readonly property color cpuAccent: {
        var u = root.cpuUsage
        if (u >= 85) return ThemeService.red
        if (u >= 65) return ThemeService.orange
        return ThemeService.accent
    }

    readonly property color ramAccent: {
        var r = root.ramUsage
        if (r >= 90) return ThemeService.red
        if (r >= 75) return ThemeService.orange
        return ThemeService.mauve || ThemeService.accent
    }

    readonly property color diskAccent: {
        var d = root.diskUsage
        if (d >= 90) return ThemeService.red
        if (d >= 80) return ThemeService.orange
        return ThemeService.yellow
    }

    // Dynamic peak throughput tracker for organic breathing of dual activity bars
    property real peakNetThroughput: 1048576.0 // 1 MB/s baseline
    readonly property real currentMaxNet: Math.max(SysmonService.netRxRateRaw || SysmonService.netRxRate || 0, SysmonService.netTxRateRaw || SysmonService.netTxRate || 0)

    onCurrentMaxNetChanged: {
        if (currentMaxNet > peakNetThroughput) {
            peakNetThroughput = currentMaxNet
        } else {
            peakNetThroughput = Math.max(262144.0, peakNetThroughput * 0.985)
        }
    }

    readonly property real rxRatio: {
        var rate = SysmonService.netRxRateRaw || SysmonService.netRxRate || 0
        if (rate <= 0) return 0.0
        return Math.min(1.0, Math.max(0.06, rate / Math.max(65536.0, peakNetThroughput)))
    }

    readonly property real txRatio: {
        var rate = SysmonService.netTxRateRaw || SysmonService.netTxRate || 0
        if (rate <= 0) return 0.0
        return Math.min(1.0, Math.max(0.06, rate / Math.max(65536.0, peakNetThroughput)))
    }

    function launchBtop() {
        Quickshell.execDetached(["mirai", "terminal", "btop"])
    }

    RowLayout {
        id: cardsRow
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 4
        anchors.bottomMargin: 8
        spacing: 10

        // =====================================================================
        // CARD 1 — CPU
        // =====================================================================
        Rectangle {
            id: cpuCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: cpuMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer
            border.width: 0
            scale: cpuMouse.pressed ? 0.98 : 1.0

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
            Behavior on scale {
                NumberAnimation { duration: 100 }
            }

            MouseArea {
                id: cpuMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launchBtop()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 0

                // Top row: Minimalist icon (ThemeService.accent) + "CPU" label
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    MiraiIcon {
                        name: "cpu"
                        size: 14
                        color: root.cpuAccent
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            ColorAnimation { duration: 250 }
                        }
                    }

                    Text {
                        text: "CPU"
                        font.family: Fonts.uiFont
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.2
                        color: ThemeService.muted
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Item { Layout.fillWidth: true }
                }

                Item { Layout.fillHeight: true }

                // Middle / Hero row: Large percentage readout
                Text {
                    Layout.fillWidth: true
                    text: root.cpuUsage.toFixed(1) + "%"
                    font.family: Fonts.monoFont
                    font.pixelSize: 24
                    font.bold: true
                    color: root.cpuUsage >= 85 ? ThemeService.bright_red : ThemeService.bright_foreground

                    Behavior on color {
                        ColorAnimation { duration: 250 }
                    }
                }

                Item { Layout.fillHeight: true }

                // Bottom visual: Clean 6px borderless rounded progress bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 4
                    color: ThemeService.withAlpha(root.cpuAccent, 0.14)
                    border.width: 0
                    clip: true

                    Rectangle {
                        id: cpuBarFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(0, Math.min(parent.width, parent.width * (Math.max(0.0, root.cpuUsage) / 100.0)))
                        radius: 4
                        color: root.cpuAccent
                        border.width: 0

                        Behavior on width {
                            NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 250 }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // CARD 2 — RAM
        // =====================================================================
        Rectangle {
            id: ramCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: ramMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer
            border.width: 0
            scale: ramMouse.pressed ? 0.98 : 1.0

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
            Behavior on scale {
                NumberAnimation { duration: 100 }
            }

            MouseArea {
                id: ramMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launchBtop()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 0

                // Top row: Icon + "RAM" label
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    MiraiIcon {
                        name: "ram"
                        size: 14
                        color: root.ramAccent
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            ColorAnimation { duration: 250 }
                        }
                    }

                    Text {
                        text: "RAM"
                        font.family: Fonts.uiFont
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.2
                        color: ThemeService.muted
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Item { Layout.fillWidth: true }
                }

                Item { Layout.fillHeight: true }

                // Middle / Hero row: Solid availability readout (e.g., "7.9 GB")
                Text {
                    Layout.fillWidth: true
                    text: root.ramAvail
                    font.family: Fonts.monoFont
                    font.pixelSize: 22
                    font.bold: true
                    color: root.ramUsage >= 90 ? ThemeService.bright_red : ThemeService.bright_foreground
                    elide: Text.ElideRight

                    Behavior on color {
                        ColorAnimation { duration: 250 }
                    }
                }

                Item { Layout.fillHeight: true }

                // Bottom visual: Clean 6px borderless rounded progress bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 4
                    color: ThemeService.withAlpha(root.ramAccent, 0.14)
                    border.width: 0
                    clip: true

                    Rectangle {
                        id: ramBarFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(0, Math.min(parent.width, parent.width * (Math.max(0.0, root.ramUsage) / 100.0)))
                        radius: 4
                        color: root.ramAccent
                        border.width: 0

                        Behavior on width {
                            NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 250 }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // CARD 3 — DISK
        // =====================================================================
        Rectangle {
            id: diskCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: diskMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer
            border.width: 0
            scale: diskMouse.pressed ? 0.98 : 1.0

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
            Behavior on scale {
                NumberAnimation { duration: 100 }
            }

            MouseArea {
                id: diskMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launchBtop()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 0

                // Top row: Icon + "DISK" label
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    MiraiIcon {
                        name: "disk"
                        size: 14
                        color: root.diskAccent
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            ColorAnimation { duration: 250 }
                        }
                    }

                    Text {
                        text: "DISK"
                        font.family: Fonts.uiFont
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.2
                        color: ThemeService.muted
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Item { Layout.fillWidth: true }
                }

                Item { Layout.fillHeight: true }

                // Middle / Hero row: Solid availability readout (e.g., "35.3 GB")
                Text {
                    Layout.fillWidth: true
                    text: root.diskAvail
                    font.family: Fonts.monoFont
                    font.pixelSize: 22
                    font.bold: true
                    color: root.diskUsage >= 90 ? ThemeService.bright_red : ThemeService.bright_foreground
                    elide: Text.ElideRight

                    Behavior on color {
                        ColorAnimation { duration: 250 }
                    }
                }

                Item { Layout.fillHeight: true }

                // Bottom visual: Clean 6px borderless rounded progress bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 4
                    color: ThemeService.withAlpha(root.diskAccent, 0.14)
                    border.width: 0
                    clip: true

                    Rectangle {
                        id: diskBarFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(0, Math.min(parent.width, parent.width * (Math.max(0.0, root.diskUsage) / 100.0)))
                        radius: 4
                        color: root.diskAccent
                        border.width: 0

                        Behavior on width {
                            NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 250 }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // CARD 4 — NET
        // =====================================================================
        Rectangle {
            id: netCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: netMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer
            border.width: 0
            scale: netMouse.pressed ? 0.98 : 1.0

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
            Behavior on scale {
                NumberAnimation { duration: 100 }
            }

            MouseArea {
                id: netMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launchBtop()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 0

                // Top row: Icon + "NET" label
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    MiraiIcon {
                        name: "netTraffic"
                        size: 14
                        color: ThemeService.green
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: "NET"
                        font.family: Fonts.uiFont
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.2
                        color: ThemeService.muted
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Item { Layout.fillWidth: true }
                }

                Item { Layout.fillHeight: true }

                // Middle / Hero row: Clean borderless two-value readout without background pills
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            text: "↓"
                            font.family: Fonts.monoFont
                            font.pixelSize: 13
                            font.bold: true
                            color: ThemeService.green
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.netDown
                            font.family: Fonts.monoFont
                            font.pixelSize: 13
                            font.bold: true
                            color: ThemeService.bright_foreground
                            elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            text: "↑"
                            font.family: Fonts.monoFont
                            font.pixelSize: 13
                            font.bold: true
                            color: ThemeService.cyan
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.netUp
                            font.family: Fonts.monoFont
                            font.pixelSize: 13
                            font.bold: true
                            color: ThemeService.bright_foreground
                            elide: Text.ElideRight
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Bottom visual: Split dual 6px borderless rounded activity bars
                RowLayout {
                    Layout.fillWidth: true
                    height: 6
                    spacing: 4

                    // Download Activity Bar (Left fill in ThemeService.green)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 4
                        color: ThemeService.withAlpha(ThemeService.green, 0.14)
                        border.width: 0
                        clip: true

                        Rectangle {
                            id: downBarFill
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.max(0, Math.min(parent.width, parent.width * root.rxRatio))
                            radius: 4
                            color: ThemeService.green
                            border.width: 0

                            Behavior on width {
                                NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    // Upload Activity Bar (Right fill in ThemeService.cyan)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 4
                        color: ThemeService.withAlpha(ThemeService.cyan, 0.14)
                        border.width: 0
                        clip: true

                        Rectangle {
                            id: upBarFill
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.max(0, Math.min(parent.width, parent.width * root.txRatio))
                            radius: 4
                            color: ThemeService.cyan
                            border.width: 0

                            Behavior on width {
                                NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }
            }
        }
    }
}
