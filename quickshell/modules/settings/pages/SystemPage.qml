import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../theme"
import "../../../services"
import "../../../components"
import "../components"
import "../components/SettingsUtils.js" as SettingsUtils

ColumnLayout {
    id: root

    property string searchQuery: ""
    signal navigateRequested(string route)

    spacing: 20
    width: parent ? parent.width : 600

    function matchesQuery(text) {
        return SettingsUtils.matchesQuery(root.searchQuery, "system", text);
    }

    Component.onCompleted: SysmonService.retain()
    Component.onDestruction: SysmonService.release()

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: "tune"
        title: "System"
        subtitle: "Battery profiles, privacy & input controls, live resources, and session actions."
    }

    // =========================================================================
    // 1. Battery & Power Management
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Battery & Power"

        Item {
            visible: PowerService.hasBattery
            width: parent.width
            implicitHeight: batteryCol.implicitHeight + 28

            ColumnLayout {
                id: batteryCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: Fonts.scale(36)
                        Layout.preferredHeight: Fonts.scale(36)
                        radius: width / 2
                        color: PowerService.isCharging
                            ? ThemeService.withAlpha(ThemeService.accent, 0.16)
                            : (PowerService.percentage <= 20 ? ThemeService.withAlpha(ThemeService.danger, 0.16) : ThemeService.withAlpha(ThemeService.fgMuted, 0.14))

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: PowerService.isCharging ? "batteryCharging" : (PowerService.percentage <= 20 ? "batteryLow" : "batteryFull")
                            size: Fonts.scale(19)
                            color: PowerService.isCharging ? ThemeService.accent : (PowerService.percentage <= 20 ? ThemeService.danger : ThemeService.fg)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: PowerService.percentage + "% • " + (PowerService.isCharging ? "Charging" : (PowerService.isPluggedIn ? (PowerService.percentage >= 100 ? "Fully Charged" : "Plugged In") : "On Battery"))
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeBase
                            font.weight: Fonts.weightBold
                            color: ThemeService.fgBright
                        }

                        Text {
                            text: {
                                let rate = Math.abs(PowerService.changeRate).toFixed(1) + " W";
                                if (PowerService.isCharging && PowerService.timeToFull > 0) {
                                    let minsF = Math.round(PowerService.timeToFull / 60);
                                    return minsF + " min until full • " + rate;
                                }
                                if (!PowerService.isCharging && PowerService.timeToEmpty > 0) {
                                    let minsE = Math.round(PowerService.timeToEmpty / 60);
                                    let hrs = Math.floor(minsE / 60);
                                    let remM = minsE % 60;
                                    return (hrs > 0 ? hrs + " hr " : "") + remM + " min remaining • " + rate;
                                }
                                return rate;
                            }
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSm
                            color: ThemeService.fgMuted
                        }
                    }
                }

                // Pill Progress Bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 8
                    radius: 4
                    color: ThemeService.bgDarker

                    Rectangle {
                        height: parent.height
                        width: parent.width * (Math.max(0, Math.min(100, PowerService.percentage)) / 100.0)
                        radius: 4
                        color: PowerService.isCharging ? ThemeService.accent : (PowerService.percentage <= 20 ? ThemeService.danger : ThemeService.success)
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                height: 1
                color: ThemeService.withAlpha(ThemeService.border, 0.28)
            }
        }

        SettingsRow {
            title: "Performance profile"
            subtitle: "Tune system performance via power-profiles-daemon"
            showDivider: false
            highlighted: root.matchesQuery("power profile saver balanced performance")

            SettingsSegmentedControl {
                model: [
                    { label: "Power Saver", value: "power-saver" },
                    { label: "Balanced", value: "balanced" },
                    { label: "Performance", value: "performance" }
                ].slice(0, PowerService.hasPerformance ? 3 : 2)
                currentValue: PowerService.profileId
                onSelected: function(idx, val) {
                    PowerService.setProfile(val);
                }
            }
        }
    }

    // =========================================================================
    // 2. Desktop & Privacy Controls
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Desktop & Privacy"

        SettingsToggleRow {
            iconName: NotificationService.doNotDisturb ? "bellOff" : "bell"
            title: "Do Not Disturb (DND)"
            subtitle: "Silence incoming toast popups (critical alerts bypass DND)"
            checked: NotificationService.doNotDisturb
            showDivider: true
            highlighted: root.matchesQuery("dnd do not disturb notifications")
            onToggled: function(c) {
                NotificationService.setDnd(c);
            }
        }

        SettingsToggleRow {
            iconName: HyprlandService.touchpadEnabled ? "trackpad" : "trackpadOff"
            title: "Internal touchpad"
            subtitle: "Enable or disable physical laptop trackpad tapping and pointer input"
            checked: HyprlandService.touchpadEnabled
            showDivider: true
            highlighted: root.matchesQuery("touchpad trackpad mouse input")
            onToggled: function(c) {
                HyprlandService.setTouchpad(c);
            }
        }

        SettingsRow {
            iconName: "clipboard"
            title: "Clipboard history"
            subtitle: ClipboardService.count + " item(s) stored locally"
            showDivider: true
            highlighted: root.matchesQuery("clipboard history copy paste")

            Row {
                spacing: 8

                SettingsActionButton {
                    text: "Open"
                    variant: "accent"
                    compact: true
                    onClicked: ClipboardService.open()
                }

                SettingsActionButton {
                    text: "Clear"
                    compact: true
                    onClicked: ClipboardService.clear()
                }
            }
        }

        SettingsRow {
            iconName: "folder"
            title: "Staging shelf"
            subtitle: ShelfService.count + " file(s) staged on quick-access shelf"
            showDivider: false
            highlighted: root.matchesQuery("shelf files staging")

            Row {
                spacing: 8

                SettingsActionButton {
                    text: "Open"
                    variant: "accent"
                    compact: true
                    onClicked: ShelfService.open()
                }

                SettingsActionButton {
                    text: "Clear"
                    compact: true
                    onClicked: ShelfService.clear()
                }
            }
        }
    }

    // =========================================================================
    // 3. Live System Resources
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Live Resources"

        Item {
            width: parent.width
            implicitHeight: bentoContainer.implicitHeight + 28

            ColumnLayout {
                id: bentoContainer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    rowSpacing: 10
                    columnSpacing: 10

                    Repeater {
                        model: [
                            { icon: "cpu", label: "CPU", value: Math.round(SysmonService.cpuPercent) + "%" },
                            { icon: "ram", label: "RAM", value: SysmonService.ramPercent.toFixed(0) + "%" },
                            { icon: "disk", label: "DISK", value: Math.round(SysmonService.diskPercent) + "%" },
                            { icon: "netTraffic", label: "NET", value: SysmonService.netRxRate }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: Fonts.scale(74)
                            radius: 12
                            color: ThemeService.bgDarker
                            border.color: ThemeService.withAlpha(ThemeService.border, 0.35)
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 4

                                RowLayout {
                                    spacing: 6
                                    MiraiIcon { name: modelData.icon; size: Fonts.scale(16); color: ThemeService.accent }
                                    Text {
                                        text: modelData.label
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeXs
                                        font.weight: Fonts.weightBold
                                        color: ThemeService.fgMuted
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.value
                                    font.family: Fonts.monoFont
                                    font.pixelSize: modelData.label === "NET" ? Fonts.sizeSm : Fonts.sizeLg
                                    font.weight: Fonts.weightBold
                                    color: ThemeService.fgBright
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Item { Layout.fillWidth: true }

                    SettingsActionButton {
                        iconName: "terminal"
                        text: "Launch btop Monitor"
                        compact: true
                        onClicked: Quickshell.execDetached(["mirai", "terminal", "btop"])
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. Session & Shell
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Session & Shell"

        SettingsRow {
            title: "Quick power actions"
            subtitle: "Lock session, suspend to RAM, or log out"
            showDivider: true
            highlighted: root.matchesQuery("lock sleep suspend logout session")

            Row {
                spacing: 8

                SettingsActionButton {
                    text: "Lock"
                    compact: true
                    onClicked: PowerService.lock()
                }

                SettingsActionButton {
                    text: "Sleep"
                    compact: true
                    onClicked: PowerService.suspend()
                }

                SettingsActionButton {
                    text: "Log Out"
                    compact: true
                    onClicked: PowerService.logout()
                }
            }
        }

        SettingsRow {
            title: "Reboot & shutdown"
            subtitle: "Prompts via PowerConfirmDialog before executing"
            showDivider: true
            highlighted: root.matchesQuery("reboot restart shutdown power off")

            Row {
                spacing: 8

                SettingsActionButton {
                    text: "Restart..."
                    variant: "warning"
                    compact: true
                    onClicked: PowerService.requestReboot(null)
                }

                SettingsActionButton {
                    text: "Power Off..."
                    variant: "danger"
                    compact: true
                    onClicked: PowerService.requestShutdown(null)
                }
            }
        }

        SettingsRow {
            title: "Reload Mirai Shell"
            subtitle: ConfigService.configPath
            showDivider: false
            highlighted: root.matchesQuery("reload quickshell config")

            SettingsActionButton {
                iconName: "refresh"
                text: "Reload"
                variant: "accent"
                compact: true
                onClicked: Quickshell.reload()
            }
        }
    }
}
