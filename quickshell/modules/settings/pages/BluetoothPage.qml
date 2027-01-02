import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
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

    property bool _scanRetained: false

    function matchesQuery(text) {
        return SettingsUtils.matchesQuery(root.searchQuery, "bluetooth", text);
    }

    function _updateScanRetain(active) {
        if (active && !root._scanRetained) {
            root._scanRetained = true;
            BluetoothService.retainScan();
        } else if (!active && root._scanRetained) {
            root._scanRetained = false;
            BluetoothService.releaseScan();
        }
    }

    onVisibleChanged: root._updateScanRetain(visible)
    Component.onCompleted: root._updateScanRetain(visible)
    Component.onDestruction: root._updateScanRetain(false)

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: BluetoothService.iconKey || "bluetooth"
        title: "Bluetooth"
        subtitle: "BlueZ adapter power, paired peripherals, and device discovery."
    }

    // =========================================================================
    // 1. Adapter Power Card
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Adapter"

        SettingsRow {
            iconName: BluetoothService.iconKey || "bluetooth"
            iconColor: BluetoothService.enabled ? ThemeService.accent : ThemeService.fgMuted
            title: BluetoothService.enabled ? "Bluetooth Enabled" : "Bluetooth Disabled"
            subtitle: {
                if (BluetoothService.blocked) return "Bluetooth is blocked by the system";
                if (!BluetoothService.available) return "No Bluetooth adapter available";
                if (!BluetoothService.enabled) return "Turn on Bluetooth to discover and connect devices";
                if (BluetoothService.pairingAddress !== "") return "Pairing with device...";
                if (BluetoothService.connectingAddress !== "") return "Connecting to device...";
                if (BluetoothService.actionErrorMessage !== "") return BluetoothService.actionErrorMessage;
                if (BluetoothService.connectedDevices.length > 0) {
                    return BluetoothService.connectedDevices.length + " device(s) connected";
                }
                return BluetoothService.discovering ? "Scanning for nearby devices..." : "Ready to connect";
            }
            showDivider: BluetoothService.enabled
            highlighted: root.matchesQuery("bluetooth adapter power scan")

            SettingsToggleSwitch {
                checked: BluetoothService.enabled
                onToggled: BluetoothService.togglePower()
            }
        }

        Item {
            visible: BluetoothService.enabled
            width: parent.width
            implicitHeight: scanActionRow.implicitHeight + 24

            RowLayout {
                id: scanActionRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16

                SettingsActionButton {
                    iconName: BluetoothService.discovering ? "spinner" : "refresh"
                    text: BluetoothService.discovering ? "Scanning..." : "Scan for Devices"
                    variant: BluetoothService.discovering ? "accent" : "neutral"
                    compact: true
                    onClicked: {
                        if (BluetoothService.discovering) {
                            BluetoothService.stopScan();
                        } else {
                            BluetoothService.startScan();
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }

    // =========================================================================
    // 2. Connection Preferences
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Preferences"

        SettingsToggleRow {
            iconName: "link"
            title: "Auto-connect last device"
            subtitle: {
                if (BluetoothService.lastDeviceAddress !== "") {
                    let label = BluetoothService.lastDeviceName || BluetoothService.lastDeviceAddress;
                    return "Trust & reconnect to " + label + " (" + BluetoothService.lastDeviceAddress + ")";
                }
                return "Automatically trust and reconnect to your last connected device";
            }
            checked: BluetoothService.autoConnect
            showDivider: false
            highlighted: root.matchesQuery("auto connect trust reconnect last device")
            onToggled: function(val) {
                BluetoothService.setAutoConnect(val);
            }
        }
    }

    // =========================================================================
    // Empty State (Disabled)
    // =========================================================================
    Rectangle {
        visible: !BluetoothService.enabled
        Layout.fillWidth: true
        implicitHeight: 132
        radius: 15
        color: ThemeService.bg
        border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
        border.width: 1

        Column {
            anchors.centerIn: parent
            spacing: 8

            MiraiIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "bluetoothOff"
                size: Fonts.scale(28)
                color: ThemeService.fgMuted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Bluetooth is Turned Off"
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeBase
                font.weight: Fonts.weightMedium
                color: ThemeService.fgMuted
            }
        }
    }

    // =========================================================================
    // 3. Connected Devices
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Connected Devices"
        visible: BluetoothService.enabled && BluetoothService.connectedDevices.length > 0

        Repeater {
            model: BluetoothService.connectedDevices

            delegate: SettingsRow {
                required property var modelData
                required property int index

                iconName: (modelData.icon && modelData.icon.indexOf("head") !== -1) ? "headphones" : "bluetoothConnected"
                iconColor: ThemeService.accent
                title: BluetoothService.deviceDisplayName(modelData)
                subtitle: {
                    var parts = ["Connected", modelData.address];
                    var batt = BluetoothService.batteryPercent(modelData);
                    if (batt >= 0) parts.push(batt + "% battery");
                    return parts.join(" • ");
                }
                showDivider: index < (BluetoothService.connectedDevices.length - 1)
                highlighted: root.matchesQuery(BluetoothService.deviceDisplayName(modelData))

                SettingsActionButton {
                    text: "Disconnect"
                    compact: true
                    onClicked: BluetoothService.disconnectDevice(modelData)
                }
            }
        }
    }

    // =========================================================================
    // 4. Saved Devices
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Saved Devices"
        visible: BluetoothService.enabled && BluetoothService.pairedDevices.length > 0

        Repeater {
            model: BluetoothService.pairedDevices

            delegate: SettingsRow {
                required property var modelData
                required property int index
                readonly property string devAddr: String(modelData.address || "").toUpperCase()
                readonly property bool isConnecting: BluetoothService.connectingAddress === devAddr
                readonly property bool hasError: BluetoothService.actionErrorAddress === devAddr
                readonly property bool isLast: devAddr !== "" && devAddr === BluetoothService.lastDeviceAddress

                iconName: (modelData.icon && modelData.icon.indexOf("head") !== -1) ? "headphones" : "bluetooth"
                iconColor: isConnecting ? ThemeService.accent : (hasError ? ThemeService.danger : ThemeService.fgMuted)
                title: BluetoothService.deviceDisplayName(modelData)
                subtitle: {
                    if (isConnecting) return "Connecting… • " + modelData.address;
                    if (hasError) return BluetoothService.actionErrorMessage + " • " + modelData.address;
                    var parts = [];
                    if (isLast) parts.push("Last connected");
                    parts.push("Paired");
                    parts.push(modelData.address);
                    return parts.join(" • ");
                }
                showDivider: index < (BluetoothService.pairedDevices.length - 1)
                highlighted: root.matchesQuery(BluetoothService.deviceDisplayName(modelData))

                Row {
                    spacing: 8

                    SettingsActionButton {
                        text: isConnecting ? "Connecting…" : "Connect"
                        variant: isConnecting ? "neutral" : "accent"
                        compact: true
                        interactive: !isConnecting
                        onClicked: BluetoothService.connectDevice(modelData)
                    }

                    SettingsActionButton {
                        iconName: "trash"
                        variant: "danger"
                        compact: true
                        onClicked: BluetoothService.forgetDevice(modelData)
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. Available Devices
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Available Devices"
        visible: BluetoothService.enabled && BluetoothService.availableDevices.length > 0

        Flickable {
            id: availBtFlick
            property real sampleRowHeight: Fonts.scale(54)
            readonly property int itemCount: BluetoothService.availableDevices ? BluetoothService.availableDevices.length : 0

            width: parent.width
            height: itemCount > 3 ? (3 * sampleRowHeight) : availBtCol.implicitHeight
            contentWidth: width
            contentHeight: availBtCol.implicitHeight
            clip: true
            interactive: itemCount > 3
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                id: availBtBar
                policy: availBtFlick.itemCount > 3 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                width: 4
                contentItem: Rectangle {
                    implicitWidth: 4
                    radius: 2
                    color: ThemeService.fgMuted
                    opacity: availBtBar.active ? 0.65 : 0.30
                }
            }

            Column {
                id: availBtCol
                width: availBtFlick.width

                Repeater {
                    model: BluetoothService.availableDevices

                    delegate: SettingsRow {
                        required property var modelData
                        required property int index
                        readonly property string devAddr: String(modelData.address || "").toUpperCase()
                        readonly property bool isPairing: BluetoothService.pairingAddress === devAddr
                        readonly property bool isConnecting: BluetoothService.connectingAddress === devAddr
                        readonly property bool hasError: BluetoothService.actionErrorAddress === devAddr

                        onHeightChanged: {
                            if (index === 0 && height > 0) {
                                availBtFlick.sampleRowHeight = height;
                            }
                        }

                        iconName: "bluetooth"
                        iconColor: (isPairing || isConnecting) ? ThemeService.accent : (hasError ? ThemeService.danger : ThemeService.fgMuted)
                        title: BluetoothService.deviceDisplayName(modelData)
                        subtitle: {
                            if (isPairing) return "Pairing… • " + modelData.address;
                            if (isConnecting) return "Connecting… • " + modelData.address;
                            if (hasError) return BluetoothService.actionErrorMessage + " • " + modelData.address;
                            return modelData.address;
                        }
                        showDivider: index < (BluetoothService.availableDevices.length - 1)
                        highlighted: root.matchesQuery(BluetoothService.deviceDisplayName(modelData))

                        SettingsActionButton {
                            text: isPairing ? "Pairing…" : (isConnecting ? "Connecting…" : "Pair")
                            variant: (isPairing || isConnecting) ? "neutral" : "accent"
                            compact: true
                            interactive: !isPairing && !isConnecting
                            onClicked: BluetoothService.pairDevice(modelData)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Empty State (Enabled, No Devices Yet)
    // =========================================================================
    Rectangle {
        visible: BluetoothService.enabled
                 && BluetoothService.connectedDevices.length === 0
                 && BluetoothService.pairedDevices.length === 0
                 && BluetoothService.availableDevices.length === 0
        Layout.fillWidth: true
        implicitHeight: 112
        radius: 15
        color: ThemeService.bg
        border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
        border.width: 1

        Column {
            anchors.centerIn: parent
            spacing: 8

            MiraiIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: BluetoothService.discovering ? "spinner" : "bluetooth"
                size: Fonts.scale(26)
                color: BluetoothService.discovering ? ThemeService.accent : ThemeService.fgMuted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: BluetoothService.discovering ? "Scanning for nearby Bluetooth devices..." : "No Bluetooth devices found"
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeSm
                color: ThemeService.fgMuted
            }
        }
    }
}
