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

    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: "palette"
        title: "Theme"
        subtitle: "Full-desktop color palette synchronized across Mirai, Hyprland, and terminals."
    }

    SettingsSection {
        Layout.fillWidth: true
        title: "Available Themes"

        Item {
            width: parent.width
            implicitHeight: themeGrid.implicitHeight + 28

            GridLayout {
                id: themeGrid
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                columns: 3
                rowSpacing: 12
                columnSpacing: 12

                Repeater {
                    model: ThemeService.themes

                    delegate: Rectangle {
                        id: themeCard
                        required property var modelData
                        readonly property bool isActive: modelData.id === ThemeService.currentThemeId

                        Layout.fillWidth: true
                        Layout.preferredHeight: Fonts.scale(84)
                        radius: 12
                        color: modelData.background || ThemeService.bgDarker
                        border.color: isActive
                            ? ThemeService.accent
                            : (themeMouse.containsMouse ? ThemeService.fgMuted : ThemeService.withAlpha(ThemeService.border, 0.45))
                        border.width: isActive ? 2 : 1
                        clip: true

                        // Active Badge
                        Rectangle {
                            visible: themeCard.isActive
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 8
                            width: Fonts.scale(22)
                            height: Fonts.scale(22)
                            radius: width / 2
                            color: ThemeService.accent

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "check"
                                size: Fonts.scale(13)
                                color: ThemeService.accentForeground
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            Text {
                                text: modelData.name || modelData.id
                                font.family: Fonts.uiFont
                                font.pixelSize: Fonts.sizeDefault
                                font.weight: Fonts.weightBold
                                color: modelData.foreground || ThemeService.fgBright
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                Layout.rightMargin: themeCard.isActive ? 22 : 0
                            }

                            Row {
                                spacing: 5
                                Layout.alignment: Qt.AlignLeft

                                Repeater {
                                    model: modelData.palette ? modelData.palette : []
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 11
                                        height: 11
                                        radius: 5.5
                                        color: modelData
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: themeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ThemeService.switchTheme(themeCard.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
