import QtQuick
import Quickshell.Services.UPower
import "../theme"
import "../services"

Item {
    id: root

    property string style: ConfigService.bar.batteryStyle
    property bool active: false
    property int iconSize: Appearance.batteryIconSize
    property int textSize: Fonts.sizeRegular
    property color defaultColor: ThemeService.fgBright

    readonly property bool showIconOnly: root.style !== "percentage"

    readonly property color batteryColor: {
        if (PowerService.isCharging) return ThemeService.accent
        if (PowerService.percentage <= 20) return ThemeService.danger
        if (PowerService.percentage <= 40) return ThemeService.warning
        if (root.active) return ThemeService.accent
        return root.defaultColor
    }

    readonly property color statusIconColor: {
        if (PowerService.isCharging) return ThemeService.accent
        if (PowerService.state === UPowerDeviceState.Empty || PowerService.percentage <= 20) return ThemeService.danger
        if (PowerService.state === UPowerDeviceState.FullyCharged) return ThemeService.success
        if (PowerService.state === UPowerDeviceState.PendingCharge) return ThemeService.fgMuted
        return root.batteryColor
    }

    implicitWidth: root.showIconOnly ? iconView.implicitWidth : textRow.implicitWidth
    implicitHeight: root.showIconOnly ? iconView.implicitHeight : textRow.implicitHeight
    width: implicitWidth
    height: implicitHeight

    MiraiIcon {
        id: iconView
        visible: root.showIconOnly
        anchors.centerIn: parent
        glyph: Icons.battery(PowerService.percentage, PowerService.isCharging)
        size: root.iconSize
        color: root.batteryColor
    }

    Row {
        id: textRow
        visible: !root.showIconOnly
        anchors.centerIn: parent
        spacing: 4

        Text {
            id: pctText
            anchors.verticalCenter: parent.verticalCenter
            text: PowerService.percentage + "%"
            font.family: Fonts.monoFont
            font.pixelSize: root.textSize
            font.weight: Font.Bold
            font.bold: true
            color: root.batteryColor
        }

        MiraiIcon {
            visible: PowerService.statusIconKey.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: PowerService.statusIconKey
            size: Math.max(12, root.textSize + 2)
            color: root.statusIconColor
        }
    }
}
