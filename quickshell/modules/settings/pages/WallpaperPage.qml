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
        iconName: "wallpaper"
        title: "Wallpaper"
        subtitle: "Browse and apply wallpapers from your active theme's gallery."
    }

    SettingsSection {
        Layout.fillWidth: true
        title: "Gallery"

        Item {
            width: parent.width
            implicitHeight: wpContainerCol.implicitHeight + 28

            ColumnLayout {
                id: wpContainerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: (WallpaperService.wallpapers ? WallpaperService.wallpapers.length : 0) + " wallpaper(s) available"
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeSm
                        color: ThemeService.fgMuted
                    }

                    SettingsActionButton {
                        iconName: "refresh"
                        text: "Refresh"
                        compact: true
                        onClicked: WallpaperService.refresh()
                    }
                }

                // Empty State
                Rectangle {
                    visible: !WallpaperService.wallpapers || WallpaperService.wallpapers.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 110
                    radius: 12
                    color: ThemeService.bgDarker
                    border.color: ThemeService.withAlpha(ThemeService.border, 0.35)
                    border.width: 1

                    Column {
                        anchors.centerIn: parent
                        spacing: 6

                        MiraiIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "wallpaper"
                            size: Fonts.scale(26)
                            color: ThemeService.fgMuted
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No wallpapers found for active theme"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSm
                            color: ThemeService.fgMuted
                        }
                    }
                }

                GridLayout {
                    visible: WallpaperService.wallpapers && WallpaperService.wallpapers.length > 0
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 10
                    columnSpacing: 10

                    Repeater {
                        model: WallpaperService.wallpapers

                        delegate: Rectangle {
                            id: wpCard
                            required property var modelData
                            readonly property bool isActive: modelData.path === WallpaperService.activeWallpaper

                            Layout.fillWidth: true
                            Layout.preferredHeight: Fonts.scale(96)
                            radius: 10
                            color: ThemeService.bgDarker
                            border.color: isActive
                                ? ThemeService.accent
                                : (wpMouse.containsMouse ? ThemeService.fgMuted : ThemeService.withAlpha(ThemeService.border, 0.45))
                            border.width: isActive ? 2 : 1
                            clip: true

                            Image {
                                anchors.fill: parent
                                readonly property string preview: wpCard.modelData.thumb || wpCard.modelData.thumbnail || wpCard.modelData.path || ""
                                source: preview ? "file://" + preview : ""
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(440, 220)
                                asynchronous: true
                                smooth: true
                                mipmap: true
                            }

                            Rectangle {
                                visible: wpCard.isActive
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 6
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

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 26
                                color: ThemeService.withAlpha(ThemeService.bgDarker, 0.78)

                                Text {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    text: modelData.name || "Wallpaper"
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeXs
                                    color: ThemeService.fgBright
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: wpMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WallpaperService.setWallpaper(wpCard.modelData.path)
                            }
                        }
                    }
                }
            }
        }
    }
}
