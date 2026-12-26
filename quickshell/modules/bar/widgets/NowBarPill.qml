import QtQuick
import QtQuick.Effects
import Quickshell
import "../../../theme"
import "../../../services"
import "../../../components"

Item {
    id: root

    property alias popup: mediaPopup
    readonly property bool popupOpen: mediaPopup.open

    readonly property bool hasMedia: MediaService.hasMedia
    readonly property string trackTitle: MediaService.title || MediaService.artist || "Music"

    implicitHeight: Appearance.mediaPillHeight
    implicitWidth: hasMedia ? Math.min(220, Math.max(130, titleMeasure.implicitWidth + 82)) : 0
    height: implicitHeight
    width: implicitWidth

    visible: width > 0 || opacity > 0

    Behavior on implicitWidth {
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    Behavior on opacity {
        NumberAnimation { duration: 200 }
    }

    opacity: hasMedia ? 1.0 : 0.0
    scale: hasMedia ? 1.0 : 0.85

    Behavior on scale {
        NumberAnimation { duration: 220; easing.type: Easing.OutBack }
    }

    // Hidden text measuring component for fluid pill expansion
    Text {
        id: titleMeasure
        text: root.trackTitle
        font.family: Fonts.uiFont
        font.pixelSize: Fonts.scale(11)
        font.weight: Fonts.weightBold
        visible: false
    }

    // Outer Capsule Pill Container
    Rectangle {
        id: pillBg
        anchors.fill: parent
        radius: Appearance.mediaPillRadius

        color: pillMouse.containsMouse ? ThemeService.surfaceHigh : ThemeService.bgDark
        border.color: "transparent"
        border.width: 0

        // Disappear smoothly when popup opens, bounce back into view when closed
        opacity: mediaPopup.open ? 0.0 : 1.0
        scale: mediaPopup.open ? 0.45 : 1.0
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
        }

        Behavior on scale {
            NumberAnimation {
                duration: mediaPopup.open ? 160 : 280
                easing.type: mediaPopup.open ? Easing.InBack : Easing.OutBack
                easing.overshoot: 1.45
            }
        }

        Behavior on color { ColorAnimation { duration: 150 } }

        // 1. Mini Rounded Album Art on Left Side
        Item {
            id: miniArtBox
            width: 18
            height: 18
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                id: miniArtBg
                anchors.fill: parent
                radius: Appearance.radiusSmall
                color: ThemeService.bgDark

                MiraiIcon {
                    anchors.centerIn: parent
                    name: "music"
                    size: Fonts.scale(10)
                    color: ThemeService.fgMuted
                    visible: !miniArt.visible
                }

                Rectangle {
                    id: miniArtMask
                    anchors.fill: parent
                    radius: Appearance.radiusSmall
                    color: "black"
                    layer.enabled: true
                    visible: false
                }

                Image {
                    id: miniArt
                    anchors.fill: parent
                    source: MediaService.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                    sourceSize.width: 36
                    sourceSize.height: 36
                    mipmap: true
                    smooth: true

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: miniArtMask
                    }
                }
            }
        }

        // 2. Audio Visualizer on Right Side
        Row {
            id: visualizerRow
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2.5
            height: 16

            Repeater {
                model: [
                    { base: 6,  seq: [[10, 240], [4, 280],  [8, 210],  [6, 260]] },
                    { base: 11, seq: [[5, 220],  [13, 260], [7, 230],  [11, 250]] },
                    { base: 14, seq: [[7, 260],  [15, 230], [9, 270],  [14, 220]] },
                    { base: 8,  seq: [[12, 230], [5, 270],  [10, 210], [8, 250]] },
                    { base: 12, seq: [[5, 250],  [14, 220], [8, 260],  [12, 240]] },
                    { base: 12, seq: [[14, 220], [7, 270],  [13, 240], [12, 250]] }
                ]

                Rectangle {
                    required property var modelData
                    width: 2.5
                    height: modelData.base
                    radius: width / 2
                    color: MediaService.isPlaying ? ThemeService.accent : ThemeService.fgMuted
                    anchors.verticalCenter: parent.verticalCenter

                    Behavior on height { NumberAnimation { duration: 150 } }

                    SequentialAnimation on height {
                        running: MediaService.isPlaying
                        loops: Animation.Infinite
                        NumberAnimation { to: modelData.seq[0][0]; duration: modelData.seq[0][1]; easing.type: Easing.InOutQuad }
                        NumberAnimation { to: modelData.seq[1][0]; duration: modelData.seq[1][1]; easing.type: Easing.InOutQuad }
                        NumberAnimation { to: modelData.seq[2][0]; duration: modelData.seq[2][1]; easing.type: Easing.InOutQuad }
                        NumberAnimation { to: modelData.seq[3][0]; duration: modelData.seq[3][1]; easing.type: Easing.InOutQuad }
                    }
                }
            }
        }

        // 3. Album / Media Name in Middle
        Text {
            id: titleText
            anchors.left: miniArtBox.right
            anchors.leftMargin: 7
            anchors.right: visualizerRow.left
            anchors.rightMargin: 7
            anchors.verticalCenter: parent.verticalCenter

            text: root.trackTitle
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.scale(11)
            font.weight: Fonts.weightBold
            color: ThemeService.fg
            elide: Text.ElideRight
            maximumLineCount: 1
            horizontalAlignment: Text.AlignHCenter
        }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            enabled: !mediaPopup.open && mediaPopup.animProgress < 0.05
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mediaPopup.toggle()
        }
    }

    // Expanded Frosted Media Card
    MediaPopup {
        id: mediaPopup
        anchorItem: root
        anchorWindow: root.QsWindow ? root.QsWindow.window : null
    }
}
