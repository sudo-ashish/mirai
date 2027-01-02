import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "../../../theme"
import "../../../components"
import "../../../services"

Item {
    id: root

    visible: PowerService.hasBattery
    readonly property bool popupOpen: batPopup.open

    property string batteryStyle: ConfigService.bar.batteryStyle
    property int iconSize: Appearance.batteryIconSize

    readonly property color batteryColor: {
        if (PowerService.isCharging) return ThemeService.accent
        if (PowerService.percentage <= 20) return ThemeService.danger
        if (PowerService.percentage <= 40) return ThemeService.warning
        if (batPopup.open) return ThemeService.accent
        return ThemeService.fgBright
    }

    Component {
        id: batteryContent

        BatteryIndicator {
            style: root.batteryStyle
            active: batPopup.open
            iconSize: root.iconSize
            textSize: Fonts.sizeRegular
        }
    }

    implicitWidth: visible ? batButton.implicitWidth : 0
    implicitHeight: visible ? batButton.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    BarButton {
        id: batButton
        customContent: batteryContent
        customPadding: Appearance.buttonPadding
        active: batPopup.open
        onClicked: {
            root.toggle()
        }
    }

    function toggle() {
        batPopup.toggle()
    }

    PopupCard {
        id: batPopup
        anchorItem: batButton
        showDefaultHeader: false
        contentWidth: 360
        contentHeight: batCol.implicitHeight + 30

        Column {
            id: batCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 12

            // ================= 1. STANDARDIZED M3 HEADER =================
            Item {
                width: parent.width
                height: 40

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    // 40x40 Tonal Squircle Container
                    Rectangle {
                        width: 40
                        height: 40
                        radius: 12
                        color: ThemeService.accentContainer
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            glyph: Icons.battery(PowerService.percentage, PowerService.isCharging)
                            size: 22
                            color: {
                                if (PowerService.isCharging) return ThemeService.accent
                                if (PowerService.percentage <= 20) return ThemeService.danger
                                if (PowerService.percentage <= 40) return ThemeService.warning
                                return ThemeService.accent
                            }
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Battery"
                            font.family: Fonts.uiFont
                            font.pixelSize: 15
                            font.bold: true
                            color: ThemeService.fgBright
                        }

                        Text {
                            text: PowerService.isCharging ? "CHARGING" : "ON BATTERY"
                            font.family: Fonts.uiFont
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1
                            color: ThemeService.fgMuted
                            opacity: 0.75
                        }
                    }
                }

                // Battery percentage readout & Settings shortcut
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        text: PowerService.percentage + "%"
                        font.family: Fonts.monoFont
                        font.pixelSize: 26
                        font.bold: true
                        color: ThemeService.fgBright
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: settingsBatMouse.containsMouse ? ThemeService.surfaceHigh : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "settings"
                            size: 14
                            color: settingsBatMouse.containsMouse ? ThemeService.accent : ThemeService.fgMuted
                        }

                        MouseArea {
                            id: settingsBatMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                batPopup.close();
                                Quickshell.execDetached(["mirai", "settings", "system"]);
                            }
                        }
                    }
                }
            }

            // ================= 2. BATTERY PROGRESS BAR =================
            Rectangle {
                width: parent.width
                height: 8
                radius: 4
                color: ThemeService.surfaceHigh
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(0, Math.min(parent.width, parent.width * (PowerService.percentage / 100.0)))
                    radius: 4
                    color: root.batteryColor

                    Behavior on width {
                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }
                }
            }

            // ================= 3. STATS 2-COLUMN TONAL BENTO CARDS =================
            Row {
                width: parent.width
                spacing: 8

                readonly property real cardW: (width - spacing) / 2

                // Left Mini-Card
                Rectangle {
                    width: parent.cardW
                    height: 58
                    radius: 10
                    color: ThemeService.surfaceContainer

                    Column {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Battery size"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                color: ThemeService.fgMuted
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: PowerService.batterySizeWh
                                font.family: Fonts.monoFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgBright
                            }
                        }

                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Charge cycles"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                color: ThemeService.fgMuted
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: PowerService.cycleCount
                                font.family: Fonts.monoFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgBright
                            }
                        }
                    }
                }

                // Right Mini-Card
                Rectangle {
                    width: parent.cardW
                    height: 58
                    radius: 10
                    color: ThemeService.surfaceContainer

                    Column {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: PowerService.timeLabel
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                color: ThemeService.fgMuted
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: PowerService.timeEstimate
                                font.family: Fonts.monoFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgBright
                            }
                        }

                        Item {
                            width: parent.width
                            height: 16

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: PowerService.isCharging ? "Charging" : "Discharging"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                color: ThemeService.fgMuted
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: PowerService.chargingRate
                                font.family: Fonts.monoFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgBright
                            }
                        }
                    }
                }
            }

            // ================= 4. POWER PROFILES ROW =================
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "POWER PROFILE"
                    font.family: Fonts.uiFont
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1
                    color: ThemeService.fgMuted
                }

                Row {
                    id: profRow
                    width: parent.width
                    spacing: 3

                    readonly property var profiles: [
                        { id: PowerProfile.PowerSaver, name: "Power Saver", icon: "powerSaver" },
                        { id: PowerProfile.Balanced, name: "Balanced", icon: "balanced" },
                        { id: PowerProfile.Performance, name: "Performance", icon: "performance" }
                    ].slice(0, PowerService.hasPerformance ? 3 : 2)
                    readonly property real segWidth: (width - spacing * (profiles.length - 1)) / profiles.length

                    Repeater {
                        model: profRow.profiles

                        Rectangle {
                            id: profPill
                            required property var modelData
                            required property int index

                            readonly property bool isActive: PowerService.activeProfile === modelData.id
                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === 2

                            width: profRow.segWidth
                            height: 34

                            topLeftRadius: isActive ? 12 : (isFirst ? 12 : 4)
                            bottomLeftRadius: isActive ? 12 : (isFirst ? 12 : 4)
                            topRightRadius: isActive ? 12 : (isLast ? 12 : 4)
                            bottomRightRadius: isActive ? 12 : (isLast ? 12 : 4)

                            color: isActive ? ThemeService.secondaryContainer : (profMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer)

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                MiraiIcon {
                                    name: profPill.modelData.icon
                                    size: 13
                                    color: profPill.isActive ? ThemeService.accent : ThemeService.fgMuted
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: profPill.modelData.name
                                    font.family: Fonts.uiFont
                                    font.pixelSize: 10
                                    font.bold: profPill.isActive
                                    color: profPill.isActive ? ThemeService.accent : ThemeService.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: profMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: PowerService.setProfile(profPill.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
