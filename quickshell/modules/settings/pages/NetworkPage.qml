import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../theme"
import "../../../services"
import "../../../components"
import "../components"

ColumnLayout {
    id: root

    property string searchQuery: ""
    signal navigateRequested(string route)

    spacing: 20
    width: parent ? parent.width : 600

    property var targetConnectingNet: null
    property bool showPasswordCard: false
    property bool showQrCard: false

    function matchesQuery(text) {
        var q = root.searchQuery.trim().toLowerCase();
        if (q.length === 0 || "network".indexOf(q) !== -1) return false;
        return String(text || "").toLowerCase().indexOf(q) !== -1;
    }

    Component.onCompleted: {
        NetworkService.retainTelemetry();
        NetworkService.setScannerEnabled(true);
    }

    Component.onDestruction: {
        NetworkService.releaseTelemetry();
        NetworkService.setScannerEnabled(false);
    }

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: NetworkService.iconKey || "wifi"
        title: "Network"
        subtitle: "Wi-Fi connectivity, upstream DNS resolvers, and live link telemetry."
    }

    // =========================================================================
    // 1. Master Connection Status Card
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Connection"

        SettingsRow {
            iconName: NetworkService.iconKey || "wifi"
            iconColor: (NetworkService.isWifiConnected || NetworkService.isWiredConnected)
                ? ThemeService.accent
                : ThemeService.fgMuted
            title: {
                if (NetworkService.isWiredConnected) return "Ethernet Connected";
                if (NetworkService.isWifiConnected) return NetworkService.currentSsid;
                if (!NetworkService.wifiEnabled) return "Wi-Fi Disabled";
                return "Disconnected";
            }
            subtitle: {
                if (NetworkService.isWifiConnected) {
                    return "Signal: " + NetworkService.wifiSignalStrength + "% • ↓ " + NetworkService.rxRateFormatted + "  ↑ " + NetworkService.txRateFormatted;
                }
                if (NetworkService.isWiredConnected) {
                    return "Wired LAN • ↓ " + NetworkService.rxRateFormatted + "  ↑ " + NetworkService.txRateFormatted;
                }
                return NetworkService.wifiEnabled ? "Available networks nearby" : "Turn on Wi-Fi to view networks";
            }
            showDivider: NetworkService.wifiEnabled
            highlighted: root.matchesQuery("wifi wireless ethernet connection")

            SettingsToggleSwitch {
                checked: NetworkService.wifiEnabled
                onToggled: NetworkService.toggleWifi()
            }
        }

        // Quick Actions Bar
        Item {
            visible: NetworkService.wifiEnabled
            width: parent.width
            implicitHeight: actionsRow.implicitHeight + 24

            RowLayout {
                id: actionsRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 8

                SettingsActionButton {
                    visible: NetworkService.isWifiConnected
                    iconName: "qrCode"
                    text: root.showQrCard ? "Hide QR" : "Share QR"
                    variant: "accent"
                    compact: true
                    onClicked: {
                        root.showQrCard = !root.showQrCard;
                        if (root.showQrCard) {
                            NetworkService.generateWifiQr(NetworkService.currentSsid, "", "WPA");
                        }
                    }
                }

                SettingsActionButton {
                    visible: NetworkService.isWifiConnected
                    iconName: "disconnect"
                    text: "Disconnect"
                    compact: true
                    onClicked: NetworkService.disconnectCurrent()
                }

                Item { Layout.fillWidth: true }

                SettingsActionButton {
                    iconName: "refresh"
                    text: "Rescan"
                    compact: true
                    onClicked: NetworkService.scanWifi()
                }
            }
        }
    }

    // =========================================================================
    // Collapsible QR Share Card
    // =========================================================================
    Rectangle {
        visible: root.showQrCard
        Layout.fillWidth: true
        implicitHeight: qrCol.implicitHeight + 32
        radius: 15
        color: ThemeService.bg
        border.color: ThemeService.withAlpha(ThemeService.accent, 0.55)
        border.width: 1

        ColumnLayout {
            id: qrCol
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: "Wi-Fi QR Code • " + NetworkService.currentSsid
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeDefault
                    font.weight: Fonts.weightSemiBold
                    color: ThemeService.accent
                }

                SettingsActionButton {
                    text: "Hide"
                    compact: true
                    onClicked: root.showQrCard = false
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 148
                Layout.preferredHeight: 148
                color: "#ffffff"
                radius: 10
                clip: true

                Text {
                    anchors.centerIn: parent
                    text: NetworkService.qrMatrix.length > 0 ? NetworkService.qrMatrix : "Generating QR..."
                    font.family: Fonts.monoFont
                    font.pixelSize: 6
                    lineHeight: 0.8
                    color: "#000000"
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Scan with a phone camera to join automatically"
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeSm
                color: ThemeService.fgMuted
            }
        }
    }

    // =========================================================================
    // Collapsible Password Prompt Card
    // =========================================================================
    Rectangle {
        visible: root.showPasswordCard
        Layout.fillWidth: true
        implicitHeight: pwdCol.implicitHeight + 32
        radius: 15
        color: ThemeService.bg
        border.color: ThemeService.withAlpha(ThemeService.accent, 0.55)
        border.width: 1

        ColumnLayout {
            id: pwdCol
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Text {
                text: "Connect to " + (root.targetConnectingNet ? root.targetConnectingNet.name : "Network")
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeDefault
                font.weight: Fonts.weightSemiBold
                color: ThemeService.fgBright
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Fonts.scale(38)
                radius: 9
                color: ThemeService.bgDarker
                border.color: pwdInput.activeFocus ? ThemeService.accent : ThemeService.withAlpha(ThemeService.border, 0.5)
                border.width: 1

                TextInput {
                    id: pwdInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeBase
                    color: ThemeService.fgBright
                    echoMode: TextInput.Password
                    clip: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Enter passphrase..."
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeSm
                        color: ThemeService.fgMuted
                        visible: pwdInput.text.length === 0
                    }

                    onAccepted: {
                        if (root.targetConnectingNet) {
                            NetworkService.connectWithPsk(root.targetConnectingNet, pwdInput.text);
                            root.showPasswordCard = false;
                            pwdInput.text = "";
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item { Layout.fillWidth: true }

                SettingsActionButton {
                    text: "Cancel"
                    compact: true
                    onClicked: {
                        root.showPasswordCard = false;
                        root.targetConnectingNet = null;
                        pwdInput.text = "";
                    }
                }

                SettingsActionButton {
                    text: "Join"
                    variant: "accent"
                    compact: true
                    onClicked: {
                        if (root.targetConnectingNet) {
                            NetworkService.connectWithPsk(root.targetConnectingNet, pwdInput.text);
                            root.showPasswordCard = false;
                            pwdInput.text = "";
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. DNS Resolution Provider
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "DNS Resolution"

        SettingsRow {
            title: "DNS provider"
            subtitle: "Upstream DNS resolver applied via NetworkManager"
            showDivider: false
            highlighted: root.matchesQuery("dns resolver cloudflare google dhcp")

            SettingsSegmentedControl {
                model: [
                    { label: "DHCP", value: "DHCP" },
                    { label: "Cloudflare", value: "Cloudflare" },
                    { label: "Google", value: "Google" }
                ]
                currentValue: NetworkService.dnsProvider
                onSelected: function(idx, val) {
                    NetworkService.setDnsProvider(val);
                }
            }
        }
    }

    // =========================================================================
    // 3. Saved Networks
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Saved Networks"
        visible: NetworkService.wifiEnabled && NetworkService.knownNetworks && NetworkService.knownNetworks.length > 0

        Repeater {
            model: NetworkService.knownNetworks

            delegate: SettingsRow {
                required property var modelData
                required property int index

                iconName: modelData.connected ? "wifi" : "wifi2"
                iconColor: modelData.connected ? ThemeService.accent : ThemeService.fgMuted
                title: modelData.name || "Known Network"
                subtitle: modelData.connected
                    ? "Connected"
                    : (modelData.security && modelData.security.length > 0 ? "Secured with " + modelData.security : "Open Network")
                showDivider: index < (NetworkService.knownNetworks.length - 1)
                highlighted: root.matchesQuery(modelData.name)

                Row {
                    spacing: 8

                    SettingsActionButton {
                        visible: !modelData.connected
                        text: "Connect"
                        variant: "accent"
                        compact: true
                        onClicked: NetworkService.connect(modelData)
                    }

                    SettingsActionButton {
                        iconName: "trash"
                        variant: "danger"
                        compact: true
                        onClicked: NetworkService.forget(modelData)
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. Available Networks
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Available Networks"
        visible: NetworkService.wifiEnabled

        Flickable {
            id: availNetFlick
            property real sampleRowHeight: Fonts.scale(54)
            readonly property int itemCount: NetworkService.otherNetworks ? NetworkService.otherNetworks.length : 0

            width: parent.width
            height: itemCount > 5 ? (5 * sampleRowHeight) : availNetCol.implicitHeight
            contentWidth: width
            contentHeight: availNetCol.implicitHeight
            clip: true
            interactive: itemCount > 5
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                id: availNetBar
                policy: availNetFlick.itemCount > 5 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                width: 4
                contentItem: Rectangle {
                    implicitWidth: 4
                    radius: 2
                    color: ThemeService.fgMuted
                    opacity: availNetBar.active ? 0.65 : 0.30
                }
            }

            Column {
                id: availNetCol
                width: availNetFlick.width

                Repeater {
                    model: NetworkService.otherNetworks

                    delegate: SettingsRow {
                        id: netRow
                        required property var modelData
                        required property int index

                        onHeightChanged: {
                            if (index === 0 && height > 0) {
                                availNetFlick.sampleRowHeight = height;
                            }
                        }

                        iconName: (modelData.connected || modelData.signalStrength >= 0.66) ? "wifi" : "wifi2"
                        iconColor: modelData.connected ? ThemeService.accent : ThemeService.fgMuted
                        title: modelData.name || "Hidden Network"
                        subtitle: {
                            var s = Math.round(modelData.signalStrength * 100) + "% signal";
                            if (modelData.security && modelData.security.length > 0) s += " • " + modelData.security;
                            return s;
                        }
                        showDivider: index < (NetworkService.otherNetworks.length - 1)
                        clickable: !modelData.connected
                        highlighted: root.matchesQuery(modelData.name)
                        onClicked: {
                            if (modelData.connected) return;
                            if (modelData.security && modelData.security.length > 0) {
                                root.targetConnectingNet = modelData;
                                root.showPasswordCard = true;
                            } else {
                                NetworkService.connect(modelData);
                            }
                        }

                        SettingsActionButton {
                            text: "Join"
                            variant: "accent"
                            compact: true
                            onClicked: {
                                if (modelData.security && modelData.security.length > 0) {
                                    root.targetConnectingNet = modelData;
                                    root.showPasswordCard = true;
                                } else {
                                    NetworkService.connect(modelData);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
