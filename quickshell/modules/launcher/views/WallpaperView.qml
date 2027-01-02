pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../../../components"
import "../../../services"
import "../../../theme"

Item {
    id: pane
    required property var launcher
    readonly property alias wallpapersListRef: wallpapersList
    anchors {
        fill: parent
        topMargin: 12
        bottomMargin: 8
    }
    visible: pane.launcher.currentView === "wallpaper"

    ListView {
        id: wallpapersList
        anchors {
            top: parent.top
            topMargin: 8
            left: parent.left
            right: parent.right
            leftMargin: 16
            rightMargin: 16
        }
        height: 114
        orientation: ListView.Horizontal
        spacing: 12
        clip: true
        model: pane.launcher.wallpapers
        currentIndex: pane.launcher.wallpaperIndex

        preferredHighlightBegin: (width - 160) / 2
        preferredHighlightEnd: (width - 160) / 2
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: 220

        header: Item { width: (wallpapersList.width - 160) / 2 }
        footer: Item { width: (wallpapersList.width - 160) / 2 }

        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
            target: null
            onWheel: function(event) {
                if (event.angleDelta.y > 0 || event.angleDelta.x < 0) {
                    pane.launcher.prevWallpaper()
                } else if (event.angleDelta.y < 0 || event.angleDelta.x > 0) {
                    pane.launcher.nextWallpaper()
                }
            }
        }

        delegate: Item {
            id: wallCardItem
            required property var modelData
            required property int index

            readonly property bool isSelected: (pane.launcher.currentView === "wallpaper") && (pane.launcher.wallpaperIndex === wallCardItem.index)

            width: 160
            height: 114

            Rectangle {
                id: wallCardRect
                width: 160
                height: 98
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: wallCardItem.isSelected ? -4 : 0
                radius: 14
                clip: true

                scale: wallCardItem.isSelected ? 1.05 : (wallCardMouse.containsMouse ? 1.02 : 1.0)

                Behavior on scale {
                    NumberAnimation { duration: Motion.springDuration; easing.type: Easing.OutBack; easing.overshoot: Motion.springOvershoot }
                }
                Behavior on anchors.verticalCenterOffset {
                    NumberAnimation { duration: Motion.short4; easing.type: Easing.OutCubic }
                }

                color: ThemeService.withAlpha(ThemeService.bgDark, 0.6)

                MouseArea {
                    id: wallCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (wallCardItem.isSelected) {
                            pane.launcher.applyWallpaper(wallCardItem.modelData.path)
                        } else {
                            pane.launcher.selectWallpaper(wallCardItem.index)
                        }
                    }
                }

                // Direct Mask for Rounded Wallpaper Corners
                Rectangle {
                    id: wallMask
                    anchors.fill: parent
                    radius: 14
                    color: "black"
                    layer.enabled: true
                    visible: false
                }

                // Wallpaper Image Thumbnail
                Image {
                    id: previewImg
                    anchors.fill: parent
                    source: {
                        var t = wallCardItem.modelData.thumbnail || wallCardItem.modelData.thumb
                        if (t && t !== "") return "file://" + t
                        return wallCardItem.modelData.path ? ("file://" + wallCardItem.modelData.path) : ""
                    }
                    fillMode: Image.PreserveAspectCrop
                    cache: true
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    sourceSize: Qt.size(320, 196)

                    onStatusChanged: {
                        if (status === Image.Error && wallCardItem.modelData.path) {
                            var origPath = "file://" + wallCardItem.modelData.path
                            if (source !== origPath) {
                                source = origPath
                            }
                        }
                    }

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: wallMask
                    }
                }

                // Fallback icon if error
                Item {
                    anchors.fill: parent
                    visible: !wallCardItem.modelData.path || previewImg.status === Image.Error

                    MiraiIcon {
                        anchors.centerIn: parent
                        name: "wallpaper"
                        size: 28
                        color: ThemeService.muted
                    }
                }

                // Border overlay for selected wallpaper
                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    border.color: wallCardItem.isSelected ? ThemeService.accent : "transparent"
                    border.width: wallCardItem.isSelected ? 2 : 0

                    Behavior on border.color { ColorAnimation { duration: 160 } }
                    Behavior on border.width { NumberAnimation { duration: 160 } }
                }
            }
        }
    }

    // Bottom Right: "Enter to apply" hint
    Text {
        anchors {
            right: parent.right
            rightMargin: 16
            bottom: parent.bottom
            bottomMargin: 4
        }
        text: "Enter to apply"
        font.family: pane.launcher.fontFamily
        font.pixelSize: 11
        color: ThemeService.withAlpha(ThemeService.muted, 0.7)
    }
}
