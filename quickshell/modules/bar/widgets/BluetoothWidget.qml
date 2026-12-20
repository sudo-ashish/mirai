import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../../theme"
import "../../../components"
import "../../../services"

Item {
    id: root

    readonly property bool popupOpen: btPopup.open
    property int iconSize: Appearance.bluetoothIconSize
    property bool _scanRetained: false

    function _updateScanRetain(active) {
        if (active && !root._scanRetained) {
            root._scanRetained = true
            BluetoothService.retainScan()
        } else if (!active && root._scanRetained) {
            root._scanRetained = false
            BluetoothService.releaseScan()
        }
    }

    implicitWidth: btButton.implicitWidth
    implicitHeight: btButton.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Component.onDestruction: root._updateScanRetain(false)

    function toggle() {
        btPopup.toggle()
    }

    BarButton {
        id: btButton
        iconKey: BluetoothService.iconKey
        iconSize: root.iconSize
        accentActive: BluetoothService.connectedDevices.length > 0
        customColor: BluetoothService.enabled ? (BluetoothService.connectedDevices.length > 0 ? ThemeService.accent : ThemeService.fg) : ThemeService.fgMuted
        active: btPopup.open
        onClicked: btPopup.toggle()
    }

    PopupCard {
        id: btPopup
        anchorItem: btButton
        showDefaultHeader: false
        contentWidth: 340
        contentHeight: {
            if (!BluetoothService.enabled) return 124
            var listH = Math.min(320, btScrollCol.implicitHeight)
            return Math.max(130, listH + 84)
        }

        Binding {
            target: BluetoothService
            property: "menuOpen"
            value: btPopup.open
        }

        onOpenChanged: {
            root._updateScanRetain(open)
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            // Standardized M3 Header
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 40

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
                            name: BluetoothService.connectedDevices.length > 0 ? "bluetoothConnected" : (BluetoothService.enabled ? "bluetooth" : "bluetoothOff")
                            size: 22
                            color: BluetoothService.enabled ? ThemeService.accent : ThemeService.fgMuted
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Bluetooth"
                            font.family: Fonts.uiFont
                            font.pixelSize: 15
                            font.bold: true
                            color: ThemeService.fgBright
                        }

                        Text {
                            text: {
                                if (!BluetoothService.enabled) return "BLUETOOTH OFF"
                                if (BluetoothService.pairingAddress !== "") return "PAIRING DEVICE..."
                                if (BluetoothService.connectingAddress !== "") return "CONNECTING..."
                                if (BluetoothService.actionErrorMessage !== "") return BluetoothService.actionErrorMessage.toUpperCase()
                                if (BluetoothService.connectedDevices.length > 0) {
                                    return BluetoothService.deviceDisplayName(BluetoothService.connectedDevices[0]).toUpperCase()
                                }
                                return BluetoothService.discovering ? "SCANNING..." : "RADIO ON"
                            }
                            font.family: Fonts.uiFont
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1
                            color: BluetoothService.actionErrorMessage !== "" ? ThemeService.danger : ThemeService.fgMuted
                            opacity: BluetoothService.actionErrorMessage !== "" ? 0.95 : 0.75
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: settingsBtMouse.containsMouse ? ThemeService.surfaceHigh : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "settings"
                            size: 14
                            color: settingsBtMouse.containsMouse ? ThemeService.accent : ThemeService.fgMuted
                        }

                        MouseArea {
                            id: settingsBtMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                btPopup.close();
                                Quickshell.execDetached(["mirai", "settings", "bluetooth"]);
                            }
                        }
                    }

                    ToggleSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: BluetoothService.enabled
                        onToggled: BluetoothService.togglePower()
                    }
                }
            }

            // Bluetooth Turned Off Message
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !BluetoothService.enabled
                height: 48

                Text {
                    anchors.centerIn: parent
                    text: "Turn Bluetooth on to scan"
                    font.family: Fonts.uiFont
                    font.pixelSize: 11
                    color: ThemeService.fgMuted
                }
            }

            // Enabled Content Container
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: Math.min(320, btScrollCol.implicitHeight)
                visible: BluetoothService.enabled

                ScrollView {
                    anchors.fill: parent
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        width: 4
                        contentItem: Rectangle {
                            implicitWidth: 4
                            radius: 2
                            color: ThemeService.fgMuted
                            opacity: parent.active ? 0.6 : 0.25
                        }
                    }

                    Column {
                        id: btScrollCol
                        width: parent.width
                        spacing: 10

                        // Connected Devices Section
                        Column {
                            width: parent.width
                            spacing: 6
                            visible: BluetoothService.connectedDevices.length > 0

                            Text {
                                text: "CONNECTED"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgMuted
                            }

                            Repeater {
                                model: BluetoothService.connectedDevices

                                delegate: Rectangle {
                                    id: connDevRow
                                    required property var modelData
                                    width: parent.width
                                    height: 48
                                    radius: 12
                                    color: ThemeService.accentContainer
                                    border.width: 0

                                    Item {
                                        id: cIcon
                                        width: 28
                                        height: 28
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "bluetoothConnected"
                                            size: 16
                                            color: ThemeService.accent
                                        }
                                    }

                                    // Disconnect Button
                                    Rectangle {
                                        id: disBtn
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 28
                                        height: 28
                                        radius: 14
                                        color: disMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.20) : ThemeService.surfaceContainerHighest
                                        border.width: 0

                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "close"
                                            size: 13
                                            color: disMouse.containsMouse ? ThemeService.danger : ThemeService.fgMuted
                                        }

                                        MouseArea {
                                            id: disMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: BluetoothService.disconnectDevice(connDevRow.modelData)
                                        }
                                    }

                                    Column {
                                        anchors.left: cIcon.right
                                        anchors.leftMargin: 10
                                        anchors.right: disBtn.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        clip: true

                                        Text {
                                            width: parent.width
                                            text: BluetoothService.deviceDisplayName(connDevRow.modelData)
                                            font.family: Fonts.uiFont
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: ThemeService.fgBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            text: {
                                                var batt = BluetoothService.batteryPercent(connDevRow.modelData);
                                                if (batt >= 0) {
                                                    return "Connected • " + batt + "%";
                                                }
                                                return connDevRow.modelData.connected ? "Connected" : "Disconnected";
                                            }
                                            font.family: Fonts.uiFont
                                            font.pixelSize: 10
                                            color: ThemeService.accent
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }

                        // Saved Devices Section
                        Column {
                            width: parent.width
                            spacing: 6
                            visible: BluetoothService.pairedDevices.length > 0

                            Text {
                                text: "SAVED DEVICES"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgMuted
                            }

                            Repeater {
                                model: BluetoothService.pairedDevices

                                delegate: Rectangle {
                                    id: pairedRow
                                    required property var modelData
                                    readonly property string devAddr: String(modelData.address || "").toUpperCase()
                                    readonly property bool isConnecting: BluetoothService.connectingAddress === devAddr
                                    readonly property bool hasError: BluetoothService.actionErrorAddress === devAddr
                                    readonly property bool isLast: devAddr !== "" && devAddr === BluetoothService.lastDeviceAddress

                                    width: parent.width
                                    height: 44
                                    radius: 12
                                    color: isConnecting ? ThemeService.accentContainer : (pMouse.containsMouse ? ThemeService.surfaceContainerHigh : "transparent")
                                    border.width: 0

                                    Item {
                                        id: pIcon
                                        width: 28
                                        height: 28
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "bluetooth"
                                            size: 15
                                            color: pairedRow.isConnecting ? ThemeService.accent : ThemeService.fgMuted
                                        }
                                    }

                                    Row {
                                        id: pActions
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6

                                        // Connect Pill Button
                                        Rectangle {
                                            id: connBtn
                                            width: pairedRow.isConnecting ? 84 : 64
                                            height: 28
                                            radius: 14
                                            color: pairedRow.isConnecting ? ThemeService.accentContainer : (cMouse.containsMouse ? ThemeService.accent : ThemeService.surfaceContainerHighest)
                                            border.width: 0
                                            anchors.verticalCenter: parent.verticalCenter

                                            Behavior on color { ColorAnimation { duration: 150 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: pairedRow.isConnecting ? "Connecting…" : "Connect"
                                                font.family: Fonts.uiFont
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: pairedRow.isConnecting ? ThemeService.accent : (cMouse.containsMouse ? ThemeService.bgDarker : ThemeService.fgBright)
                                            }

                                            MouseArea {
                                                id: cMouse
                                                anchors.fill: parent
                                                enabled: !pairedRow.isConnecting
                                                hoverEnabled: true
                                                cursorShape: pairedRow.isConnecting ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                onClicked: BluetoothService.connectDevice(pairedRow.modelData)
                                            }
                                        }

                                        // Forget circular button
                                        Rectangle {
                                            id: forgetBtn
                                            width: 28
                                            height: 28
                                            radius: 14
                                            color: forgetMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.20) : "transparent"
                                            border.width: 0
                                            anchors.verticalCenter: parent.verticalCenter

                                            Behavior on color { ColorAnimation { duration: 150 } }

                                            MiraiIcon {
                                                anchors.centerIn: parent
                                                name: "close"
                                                size: 13
                                                color: forgetMouse.containsMouse ? ThemeService.danger : ThemeService.fgMuted
                                            }

                                            MouseArea {
                                                id: forgetMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: BluetoothService.forgetDevice(pairedRow.modelData)
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.left: pIcon.right
                                        anchors.leftMargin: 10
                                        anchors.right: pActions.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        clip: true

                                        Text {
                                            width: parent.width
                                            text: BluetoothService.deviceDisplayName(pairedRow.modelData)
                                            font.family: Fonts.uiFont
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: ThemeService.fgBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            text: {
                                                if (pairedRow.isConnecting) return "Connecting…";
                                                if (pairedRow.hasError) return BluetoothService.actionErrorMessage;
                                                return pairedRow.isLast ? "Last connected • Paired" : "Paired";
                                            }
                                            font.family: Fonts.uiFont
                                            font.pixelSize: 10
                                            color: pairedRow.isConnecting ? ThemeService.accent : (pairedRow.hasError ? ThemeService.danger : ThemeService.fgMuted)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: pMouse
                                        anchors.fill: parent
                                        anchors.rightMargin: pActions.width + 16
                                        enabled: !pairedRow.isConnecting
                                        hoverEnabled: true
                                        cursorShape: pairedRow.isConnecting ? Qt.ArrowCursor : Qt.PointingHandCursor
                                        onClicked: BluetoothService.connectDevice(pairedRow.modelData)
                                    }
                                }
                            }
                        }

                        // Available Devices Section
                        Column {
                            width: parent.width
                            spacing: 6
                            visible: BluetoothService.availableDevices.length > 0

                            Text {
                                text: "AVAILABLE DEVICES"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.fgMuted
                            }

                            Flickable {
                                id: btAvailFlick
                                readonly property int itemCount: BluetoothService.availableDevices ? BluetoothService.availableDevices.length : 0
                                width: parent.width
                                height: itemCount > 3 ? (3 * 38 + 2 * 6) : btAvailCol.implicitHeight
                                contentWidth: width
                                contentHeight: btAvailCol.implicitHeight
                                clip: true
                                interactive: itemCount > 3
                                boundsBehavior: Flickable.StopAtBounds

                                ScrollBar.vertical: ScrollBar {
                                    policy: btAvailFlick.itemCount > 3 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                    width: 4
                                    contentItem: Rectangle {
                                        implicitWidth: 4
                                        radius: 2
                                        color: ThemeService.fgMuted
                                        opacity: parent.active ? 0.65 : 0.30
                                    }
                                }

                                Column {
                                    id: btAvailCol
                                    width: btAvailFlick.width
                                    spacing: 6

                                    Repeater {
                                        model: BluetoothService.availableDevices

                                        delegate: Rectangle {
                                            id: availRow
                                            required property var modelData
                                            readonly property string devAddr: String(modelData.address || "").toUpperCase()
                                            readonly property bool isPairing: BluetoothService.pairingAddress === devAddr
                                            readonly property bool isConnecting: BluetoothService.connectingAddress === devAddr
                                            readonly property bool hasError: BluetoothService.actionErrorAddress === devAddr

                                            width: parent.width
                                            height: (isPairing || isConnecting || hasError) ? 44 : 38
                                            radius: 12
                                            color: (isPairing || isConnecting) ? ThemeService.accentContainer : (aMouse.containsMouse ? ThemeService.surfaceContainerHigh : "transparent")
                                            border.width: 0

                                            Item {
                                                id: aIcon
                                                width: 28
                                                height: 28
                                                anchors.left: parent.left
                                                anchors.leftMargin: 10
                                                anchors.verticalCenter: parent.verticalCenter

                                                MiraiIcon {
                                                    anchors.centerIn: parent
                                                    name: "bluetooth"
                                                    size: 15
                                                    color: (availRow.isPairing || availRow.isConnecting) ? ThemeService.accent : ThemeService.fgMuted
                                                }
                                            }

                                            // Pair Button
                                            Rectangle {
                                                id: pairBtn
                                                anchors.right: parent.right
                                                anchors.rightMargin: 10
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: (availRow.isPairing || availRow.isConnecting) ? 84 : 60
                                                height: 28
                                                radius: 14
                                                color: (availRow.isPairing || availRow.isConnecting) ? ThemeService.accentContainer : (pairMouse.containsMouse ? ThemeService.accent : ThemeService.surfaceContainerHighest)
                                                border.width: 0

                                                Behavior on color { ColorAnimation { duration: 150 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: availRow.isPairing ? "Pairing…" : (availRow.isConnecting ? "Connecting…" : "Pair")
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: (availRow.isPairing || availRow.isConnecting) ? ThemeService.accent : (pairMouse.containsMouse ? ThemeService.bgDarker : ThemeService.fgBright)
                                                }

                                                MouseArea {
                                                    id: pairMouse
                                                    anchors.fill: parent
                                                    enabled: !availRow.isPairing && !availRow.isConnecting
                                                    hoverEnabled: true
                                                    cursorShape: (availRow.isPairing || availRow.isConnecting) ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                    onClicked: BluetoothService.pairDevice(availRow.modelData)
                                                }
                                            }

                                            Column {
                                                anchors.left: aIcon.right
                                                anchors.leftMargin: 10
                                                anchors.right: pairBtn.left
                                                anchors.rightMargin: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 1
                                                clip: true

                                                Text {
                                                    width: parent.width
                                                    text: BluetoothService.deviceDisplayName(availRow.modelData)
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: 12
                                                    color: ThemeService.fgBright
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: availRow.isPairing || availRow.isConnecting || availRow.hasError
                                                    width: parent.width
                                                    text: availRow.isPairing ? "Pairing…" : (availRow.isConnecting ? "Connecting…" : (availRow.hasError ? BluetoothService.actionErrorMessage : ""))
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: 10
                                                    color: (availRow.isPairing || availRow.isConnecting) ? ThemeService.accent : ThemeService.danger
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: aMouse
                                                anchors.fill: parent
                                                anchors.rightMargin: pairBtn.width + 16
                                                enabled: !availRow.isPairing && !availRow.isConnecting
                                                hoverEnabled: true
                                                cursorShape: (availRow.isPairing || availRow.isConnecting) ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                onClicked: BluetoothService.pairDevice(availRow.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Empty Scanning State
                        Item {
                            width: parent.width
                            height: 40
                            visible: BluetoothService.connectedDevices.length === 0 && BluetoothService.pairedDevices.length === 0 && BluetoothService.availableDevices.length === 0

                            Text {
                                anchors.centerIn: parent
                                text: BluetoothService.discovering ? "Scanning for devices…" : "No devices found"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                color: ThemeService.fgMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
