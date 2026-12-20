import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../../theme"
import "../../../components"
import "../../../services"

Item {
    id: root

    readonly property bool popupOpen: netPopup.open

    property var selectedNetwork: null
    property string selectedSsid: selectedNetwork ? selectedNetwork.name : ""
    property bool showPasswordInput: false
    property string passwordError: ""
    property bool showQrView: false
    property int iconSize: Appearance.networkIconSize
    readonly property bool hasNetworks: (NetworkService.knownNetworks.length > 0 || NetworkService.otherNetworks.length > 0)

    onSelectedSsidChanged: {
        pwInput.text = ""
        root.passwordError = ""
    }

    implicitWidth: netButton.implicitWidth
    implicitHeight: netButton.implicitHeight
    width: implicitWidth
    height: implicitHeight

    BarButton {
        id: netButton
        iconKey: NetworkService.iconKey
        iconSize: root.iconSize
        accentActive: NetworkService.wifiEnabled && NetworkService.currentSsid !== ""
        customColor: !NetworkService.wifiEnabled ? ThemeService.fgMuted : ""
        active: netPopup.open
        onClicked: {
            root.toggle()
        }
    }

    function toggle() {
        netPopup.toggle()
    }

    PopupCard {
        id: netPopup
        anchorItem: netButton
        showDefaultHeader: false
        contentWidth: 360
        contentHeight: {
            if (!NetworkService.wifiEnabled && !root.showQrView) return 130
            if (root.showQrView) return 420
            var h = netMainCol.implicitHeight + 30
            return Math.max(134, Math.min(540, h))
        }
        keyboardFocus: root.showPasswordInput ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        onOpenChanged: {
            if (!open) {
                root.showPasswordInput = false
                root.passwordError = ""
                pwInput.text = ""
                NetworkService.setScannerEnabled(false)
            } else {
                root.showPasswordInput = false
                root.passwordError = ""
                root.showQrView = false
                if (NetworkService.wifiEnabled) {
                    NetworkService.scanWifi()
                }
            }
        }

        Column {
            id: netMainCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 12

            // ================= 1. STANDARDIZED M3 HEADER =================
            Item {
                width: parent.width
                height: 40

                // Left: 40x40 Squircle + Title + Subtitle
                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 12
                        color: ThemeService.accentContainer
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: NetworkService.iconKey
                            size: 22
                            color: NetworkService.wifiEnabled ? ThemeService.accent : ThemeService.fgMuted
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Wi-Fi"
                            font.family: Fonts.uiFont
                            font.pixelSize: 15
                            font.bold: true
                            color: ThemeService.fgBright
                        }

                        Text {
                            text: (NetworkService.currentSsid || (NetworkService.wifiEnabled ? "DISCONNECTED" : "WI-FI OFF")).toUpperCase()
                            font.family: Fonts.uiFont
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1
                            color: ThemeService.fgMuted
                            opacity: 0.75
                        }
                    }
                }

                // Right Actions Row
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        color: settingsNetMouse.containsMouse ? ThemeService.surfaceHigh : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "settings"
                            size: 14
                            color: settingsNetMouse.containsMouse ? ThemeService.accent : ThemeService.fgMuted
                        }

                        MouseArea {
                            id: settingsNetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                netPopup.close();
                                Quickshell.execDetached(["mirai", "settings", "network"]);
                            }
                        }
                    }

                    // Disconnect Button
                    Rectangle {
                        visible: NetworkService.isWifiConnected && !root.showQrView
                        width: 32
                        height: 32
                        radius: 10
                        color: disMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.20) : ThemeService.surfaceHigh
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "disconnect"
                            size: 16
                            color: disMouse.containsMouse ? ThemeService.danger : ThemeService.fg
                        }

                        MouseArea {
                            id: disMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.disconnectCurrent()
                        }
                    }

                    // QR Code Button
                    Rectangle {
                        visible: NetworkService.isWifiConnected
                        width: 32
                        height: 32
                        radius: 10
                        color: root.showQrView ? ThemeService.accent : (qrMouse.containsMouse ? ThemeService.surfaceHighest : ThemeService.surfaceHigh)
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "qrCode"
                            size: 16
                            color: root.showQrView ? ThemeService.bgDarker : (qrMouse.containsMouse ? ThemeService.fgBright : ThemeService.fg)
                        }

                        MouseArea {
                            id: qrMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showQrView = !root.showQrView
                                if (root.showQrView && NetworkService.currentSsid) {
                                    NetworkService.generateWifiQr(NetworkService.currentSsid, "", "WPA")
                                }
                            }
                        }
                    }

                    // Master Radio Toggle
                    ToggleSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: NetworkService.wifiEnabled
                        onToggled: NetworkService.toggleWifi()
                    }
                }
            }

            // ================= 2. QR CODE OVERLAY VIEW =================
            Item {
                visible: root.showQrView
                width: parent.width
                height: root.showQrView ? 340 : 0

                Column {
                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        text: "Scan to Join Wi-Fi"
                        font.family: Fonts.uiFont
                        font.pixelSize: 13
                        font.bold: true
                        color: ThemeService.fg
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    // QR Matrix Canvas Container
                    Rectangle {
                        id: qrBox
                        width: 210
                        height: 210
                        color: ThemeService.fgBright
                        radius: Appearance.radiusSmall
                        anchors.horizontalCenter: parent.horizontalCenter

                        readonly property int size: NetworkService.qrSize > 0 ? NetworkService.qrSize : 1
                        readonly property real cellSize: size > 0 ? (width / size) : 0

                        Grid {
                            anchors.fill: parent
                            columns: qrBox.size

                            Repeater {
                                model: qrBox.size * qrBox.size

                                Rectangle {
                                    required property int index
                                    readonly property int r: Math.floor(index / qrBox.size)
                                    readonly property int c: index % qrBox.size

                                    width: qrBox.cellSize
                                    height: qrBox.cellSize
                                    color: (NetworkService.qrMatrix.length > r && NetworkService.qrMatrix[r].charAt(c) === "1") ? ThemeService.bgDarker : "transparent"
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: NetworkService.qrLoading
                            text: "Generating QR..."
                            font.family: Fonts.uiFont
                            font.pixelSize: 11
                            color: ThemeService.bgDarker
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !NetworkService.qrLoading && NetworkService.qrSize === 0
                            text: NetworkService.qrError || "No QR available"
                            font.family: Fonts.uiFont
                            font.pixelSize: 10
                            color: ThemeService.danger
                        }
                    }

                    Text {
                        text: "SSID: " + NetworkService.currentSsid
                        font.family: Fonts.uiFont
                        font.pixelSize: 11
                        color: ThemeService.fgMuted
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Rectangle {
                        width: 80
                        height: 26
                        radius: Appearance.radiusSmall
                        color: ThemeService.bgDark
                        anchors.horizontalCenter: parent.horizontalCenter

                        Text {
                            anchors.centerIn: parent
                            text: "Close"
                            font.family: Fonts.uiFont
                            font.pixelSize: 11
                            color: ThemeService.fg
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showQrView = false
                        }
                    }
                }
            }

            // ================= 3. DNS SELECTOR ROW =================
            Rectangle {
                width: parent.width
                height: 38
                radius: 10
                color: ThemeService.surfaceContainer
                visible: !root.showQrView && NetworkService.wifiEnabled

                Row {
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: ["DHCP", "Cloudflare", "Google"]

                        Rectangle {
                            required property string modelData
                            width: 106
                            height: 30
                            radius: 8
                            color: NetworkService.dnsProvider === modelData ? ThemeService.accent : (dnsMouse.containsMouse ? ThemeService.surfaceHigh : "transparent")

                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                font.bold: NetworkService.dnsProvider === parent.modelData
                                color: NetworkService.dnsProvider === parent.modelData ? ThemeService.bgDarker : ThemeService.fg
                            }

                            MouseArea {
                                id: dnsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkService.setDnsProvider(parent.modelData)
                            }
                        }
                    }
                }
            }

            // ================= 4. INLINE PASSWORD INPUT =================
            Rectangle {
                width: parent.width
                height: 72
                radius: 12
                color: ThemeService.surfaceContainer
                border.color: root.passwordError.length > 0 ? ThemeService.danger : ThemeService.selection
                border.width: 1
                visible: root.showPasswordInput && !root.showQrView

                Column {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Row {
                        width: parent.width
                        spacing: 8

                        Rectangle {
                            width: parent.width - 80
                            height: 28
                            radius: 6
                            color: ThemeService.surfaceHigh

                            TextInput {
                                id: pwInput
                                anchors.fill: parent
                                anchors.margins: 6
                                font.family: Fonts.uiFont
                                font.pixelSize: 12
                                color: ThemeService.fg
                                echoMode: TextInput.Password
                                focus: root.showPasswordInput
                                onAccepted: {
                                    if (root.selectedNetwork && pwInput.text.length > 0) {
                                        NetworkService.connectWithPsk(root.selectedNetwork, pwInput.text)
                                        root.showPasswordInput = false
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: 72
                            height: 28
                            radius: 6
                            color: ThemeService.accent

                            Text {
                                anchors.centerIn: parent
                                text: "Connect"
                                font.family: Fonts.uiFont
                                font.pixelSize: 11
                                font.bold: true
                                color: ThemeService.bgDarker
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.selectedNetwork) {
                                        NetworkService.connectWithPsk(root.selectedNetwork, pwInput.text)
                                        root.showPasswordInput = false
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: root.passwordError.length > 0
                        text: root.passwordError
                        font.family: Fonts.uiFont
                        font.pixelSize: 9
                        color: ThemeService.danger
                    }
                }
            }

            // ================= 5. NETWORKS LIST =================
            Column {
                width: parent.width
                spacing: 8
                visible: !root.showQrView && NetworkService.wifiEnabled

                // Known Networks
                Column {
                    width: parent.width
                    spacing: 4
                    visible: NetworkService.knownNetworks.length > 0

                    Text {
                        text: "KNOWN NETWORKS"
                        font.family: Fonts.uiFont
                        font.pixelSize: 10
                        font.bold: true
                        color: ThemeService.fgMuted
                    }

                    Repeater {
                        model: NetworkService.knownNetworks

                        Rectangle {
                            id: knownRow
                            required property var modelData
                            width: parent.width
                            height: 44
                            radius: 12
                            color: modelData.connected ? ThemeService.surfaceContainerHigh : (kMouse.containsMouse ? ThemeService.surfaceContainer : "transparent")

                            // Left Wi-Fi Signal Icon Container
                            Item {
                                id: kNetIcon
                                width: 28
                                height: 28
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter

                                MiraiIcon {
                                    anchors.centerIn: parent
                                    glyph: Icons.wifiSignal(Math.round(knownRow.modelData.signalStrength * 100))
                                    size: 16
                                    color: knownRow.modelData.connected ? ThemeService.accent : ThemeService.fg
                                }
                            }

                            // Network Name
                            Text {
                                anchors.left: kNetIcon.right
                                anchors.leftMargin: 8
                                anchors.right: kNetActions.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: knownRow.modelData.name || "Unknown"
                                font.family: Fonts.uiFont
                                font.pixelSize: 12
                                font.bold: knownRow.modelData.connected
                                color: knownRow.modelData.connected ? ThemeService.accent : ThemeService.fgBright
                                elide: Text.ElideRight
                            }

                            // Right Actions: Connect/Disconnect + Forget
                            Row {
                                id: kNetActions
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                // Connect / Disconnect Action Pill
                                Rectangle {
                                    width: knownRow.modelData.connected ? 76 : 64
                                    height: 26
                                    radius: 13
                                    color: knownRow.modelData.connected
                                        ? (actionBtnMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.20) : ThemeService.surfaceHigh)
                                        : (actionBtnMouse.containsMouse ? ThemeService.accent : ThemeService.surfaceHigh)

                                    Behavior on color { ColorAnimation { duration: 150 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: knownRow.modelData.connected ? "Disconnect" : "Connect"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: knownRow.modelData.connected
                                            ? (actionBtnMouse.containsMouse ? ThemeService.danger : ThemeService.fgBright)
                                            : (actionBtnMouse.containsMouse ? ThemeService.bgDarker : ThemeService.fgBright)
                                    }

                                    MouseArea {
                                        id: actionBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (knownRow.modelData.connected) {
                                                NetworkService.disconnect(knownRow.modelData)
                                            } else {
                                                NetworkService.connect(knownRow.modelData)
                                            }
                                        }
                                    }
                                }

                                // Forget Action Pill
                                Rectangle {
                                    width: 54
                                    height: 26
                                    radius: 13
                                    color: fgtMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.20) : ThemeService.surfaceHigh

                                    Behavior on color { ColorAnimation { duration: 150 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Forget"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: fgtMouse.containsMouse ? ThemeService.danger : ThemeService.fgMuted
                                    }

                                    MouseArea {
                                        id: fgtMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NetworkService.forget(knownRow.modelData)
                                    }
                                }
                            }

                            MouseArea {
                                id: kMouse
                                anchors.fill: parent
                                anchors.rightMargin: kNetActions.width + 16
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!knownRow.modelData.connected) {
                                        NetworkService.connect(knownRow.modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // Other Networks
                Column {
                    width: parent.width
                    spacing: 4
                    visible: NetworkService.otherNetworks.length > 0

                    Text {
                        text: "OTHER NETWORKS"
                        font.family: Fonts.uiFont
                        font.pixelSize: 10
                        font.bold: true
                        color: ThemeService.fgMuted
                    }

                    Flickable {
                        id: otherNetFlick
                        readonly property int itemCount: NetworkService.otherNetworks ? NetworkService.otherNetworks.length : 0
                        width: parent.width
                        height: itemCount > 5 ? (5 * 38 + 4 * 4) : otherNetCol.implicitHeight
                        contentWidth: width
                        contentHeight: otherNetCol.implicitHeight
                        clip: true
                        interactive: itemCount > 5
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar {
                            policy: otherNetFlick.itemCount > 5 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                            width: 4
                            contentItem: Rectangle {
                                implicitWidth: 4
                                radius: 2
                                color: ThemeService.fgMuted
                                opacity: parent.active ? 0.65 : 0.30
                            }
                        }

                        Column {
                            id: otherNetCol
                            width: otherNetFlick.width
                            spacing: 4

                            Repeater {
                                model: NetworkService.otherNetworks

                                Rectangle {
                                    required property var modelData
                                    width: parent.width
                                    height: 38
                                    radius: 10
                                    color: oMouse.containsMouse ? ThemeService.surfaceHigh : "transparent"

                                    Row {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 10

                                        MiraiIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            glyph: Icons.wifiSignal(Math.round(modelData.signalStrength * 100))
                                            size: 16
                                            color: ThemeService.fgMuted
                                        }

                                        Text {
                                            text: modelData.name || "Unknown"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: 12
                                            color: ThemeService.fg
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        MiraiIcon {
                                            visible: modelData.secured
                                            name: "lock"
                                            size: 12
                                            color: ThemeService.fgMuted
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: oMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedNetwork = modelData
                                            if (modelData.secured) {
                                                root.showPasswordInput = true
                                            } else {
                                                NetworkService.connect(modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
