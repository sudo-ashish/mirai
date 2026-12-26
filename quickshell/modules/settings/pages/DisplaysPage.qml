import QtQuick
import QtQuick.Layouts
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

    function matchesQuery(text) {
        var q = root.searchQuery.trim().toLowerCase();
        if (q.length === 0 || "displays".indexOf(q) !== -1) return false;
        return String(text || "").toLowerCase().indexOf(q) !== -1;
    }

    Component.onCompleted: {
        HyprlandService.refreshMonitorsInfo();
        BrightnessService.refreshBrightness();
    }

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: "display"
        title: "Displays"
        subtitle: "Hardware backlight brightness, monitor selection, DPI scale, and refresh rate."
    }

    // =========================================================================
    // 1. Backlight Brightness
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Brightness"
        visible: BrightnessService.available

        SettingsSliderRow {
            title: "Backlight level"
            iconName: BrightnessService.iconKey || "brightness"
            value: Math.round(BrightnessService.brightness * 100)
            from: 1
            to: 100
            valueLabel: BrightnessService.brightnessLabel
            highlighted: root.matchesQuery("brightness backlight screen")
            onMoved: function(val) {
                BrightnessService.setBrightness(val / 100.0);
            }
        }
    }

    // =========================================================================
    // 2. Connected Monitors
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Connected Displays (" + (HyprlandService.displays ? HyprlandService.displays.length : 0) + ")"

        Item {
            width: parent.width
            implicitHeight: monGrid.implicitHeight + 28

            GridLayout {
                id: monGrid
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                columns: 2
                rowSpacing: 10
                columnSpacing: 10

                Repeater {
                    model: HyprlandService.displays

                    delegate: Rectangle {
                        id: monCard
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: modelData.name === HyprlandService.selectedMonitorName
                        Layout.fillWidth: true
                        Layout.preferredHeight: Fonts.scale(84)
                        radius: 12
                        color: isSelected
                            ? ThemeService.withAlpha(ThemeService.accent, 0.14)
                            : (monMouse.containsMouse ? ThemeService.surface : ThemeService.bgDarker)
                        border.color: isSelected ? ThemeService.accent : ThemeService.withAlpha(ThemeService.border, 0.45)
                        border.width: isSelected ? 1.5 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: Fonts.scale(38)
                                Layout.preferredHeight: Fonts.scale(38)
                                radius: width / 2
                                color: monCard.isSelected
                                    ? ThemeService.accent
                                    : ThemeService.withAlpha(ThemeService.accent, 0.14)

                                MiraiIcon {
                                    anchors.centerIn: parent
                                    name: "display"
                                    size: Fonts.scale(20)
                                    color: monCard.isSelected ? ThemeService.onAccent : ThemeService.accent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: modelData.name || "Display"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeBase
                                        font.weight: Fonts.weightBold
                                        color: ThemeService.fgBright
                                    }

                                    Rectangle {
                                        visible: modelData.focused
                                        height: 18
                                        width: focusedLabel.implicitWidth + 10
                                        radius: 9
                                        color: ThemeService.withAlpha(ThemeService.accent, 0.22)

                                        Text {
                                            id: focusedLabel
                                            anchors.centerIn: parent
                                            text: "Focused"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeXs
                                            font.weight: Fonts.weightSemiBold
                                            color: ThemeService.accent
                                        }
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: (modelData.width || 0) + "×" + (modelData.height || 0) + " • " + Math.round(modelData.refreshRate || 60) + " Hz • " + (modelData.scale ? modelData.scale.toFixed(2) : "1.00") + "x"
                                    font.family: Fonts.monoFont
                                    font.pixelSize: Fonts.sizeSm
                                    color: ThemeService.fgMuted
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: monMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: HyprlandService.selectDisplay(monCard.modelData.name)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. Scaling & Refresh Rate
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Monitor Configuration (" + HyprlandService.selectedMonitorName + ")"

        SettingsRow {
            title: "Interface scale"
            subtitle: "DPI scale preset for the selected monitor"
            showDivider: true
            highlighted: root.matchesQuery("scale dpi resolution")

            SettingsSegmentedControl {
                model: [
                    { label: "1x", value: 1.0 },
                    { label: "1.25x", value: 1.25 },
                    { label: "1.5x", value: 1.5 },
                    { label: "1.75x", value: 1.75 },
                    { label: "2x", value: 2.0 }
                ]
                currentValue: {
                    for (var i = 0; i < HyprlandService.displays.length; i++) {
                        if (HyprlandService.displays[i].name === HyprlandService.selectedMonitorName) {
                            return HyprlandService.displays[i].scale;
                        }
                    }
                    return 1.0;
                }
                onSelected: function(idx, val) {
                    HyprlandService.setScale(val);
                }
            }
        }

        SettingsRow {
            title: "Refresh rate"
            subtitle: "Apply native display refresh frequency"
            showDivider: false
            highlighted: root.matchesQuery("refresh rate hz frequency")

            SettingsSegmentedControl {
                model: {
                    var arr = [];
                    var rates = HyprlandService.supportedRates ? HyprlandService.supportedRates : [60];
                    for (var i = 0; i < rates.length; i++) {
                        arr.push({ label: rates[i] + " Hz", value: rates[i] });
                    }
                    return arr;
                }
                currentValue: HyprlandService.currentRefreshRate
                onSelected: function(idx, val) {
                    HyprlandService.setRefreshRate(val);
                }
            }
        }
    }
}
