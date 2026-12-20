import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../theme"
import "../../../components"
import "../../../services"
import "../../../services/AudioModel.js" as Model

Item {
    id: root

    readonly property bool popupOpen: audioPopup.open
    property int iconSize: Appearance.audioIconSize

    implicitWidth: audioButton.implicitWidth
    implicitHeight: audioButton.implicitHeight
    width: implicitWidth
    height: implicitHeight

    function toggle() {
        audioPopup.toggle()
    }

    BarButton {
        id: audioButton
        iconKey: AudioService.iconKey
        iconSize: root.iconSize
        accentActive: false
        customColor: AudioService.muted ? ThemeService.danger : ThemeService.fg
        active: audioPopup.open
        onClicked: {
            audioPopup.toggle()
        }
    }

    PopupCard {
        id: audioPopup
        anchorItem: audioButton
        showDefaultHeader: false
        contentWidth: 340
        contentHeight: audioCol.implicitHeight + 30

        Column {
            id: audioCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 12

            // ================= 1. STANDARDIZED M3 HEADER =================
            Item {
                width: parent.width
                height: 40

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
                            name: AudioService.iconKey
                            size: 22
                            color: AudioService.muted ? ThemeService.danger : ThemeService.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AudioService.toggleMute()
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Audio"
                            font.family: Fonts.uiFont
                            font.pixelSize: 15
                            font.bold: true
                            color: ThemeService.fgBright
                        }

                        Text {
                            text: (AudioService.volumeName || "OUTPUT").toUpperCase()
                            font.family: Fonts.uiFont
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1
                            color: ThemeService.fgMuted
                            opacity: 0.75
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
                        color: settingsAudioMouse.containsMouse ? ThemeService.surfaceHigh : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "settings"
                            size: 14
                            color: settingsAudioMouse.containsMouse ? ThemeService.accent : ThemeService.fgMuted
                        }

                        MouseArea {
                            id: settingsAudioMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                audioPopup.close();
                                Quickshell.execDetached(["mirai", "settings", "audio"]);
                            }
                        }
                    }

                    // M3 Pill Toggle Switch
                    ToggleSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: !AudioService.muted
                        onToggled: AudioService.toggleMute()
                    }
                }
            }

            // ================= 2. OUTPUT SECTION =================
            Column {
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width
                    height: 16

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "OUTPUT"
                        font.family: Fonts.uiFont
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1
                        color: ThemeService.fgMuted
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: AudioService.muted ? "MUTED" : (Math.round(outSlider.liveValue) + "%")
                        font.family: Fonts.monoFont
                        font.pixelSize: 11
                        font.bold: true
                        color: ThemeService.fgBright
                    }
                }

                Slider {
                    id: outSlider
                    width: parent.width
                    from: 0
                    to: AudioService.maxVolumePercent
                    value: Math.round(AudioService.volume * 100)
                    muted: AudioService.muted
                    fillColor: AudioService.muted ? ThemeService.fgMuted : (Math.round(liveValue) > 100 ? ThemeService.warning : ThemeService.accent)
                    onMoved: function(v) { AudioService.setVolume(v / 100.0) }
                    onRightClicked: AudioService.toggleMute()
                }

                // Output Sinks (Speaker etc.)
                Column {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: AudioService.sinks

                        Rectangle {
                            id: sinkBox
                            required property var modelData
                            readonly property bool isDefault: AudioService.defaultSink && AudioService.defaultSink.id === modelData.id
                            width: parent.width
                            height: 38
                            radius: 12
                            color: isDefault ? ThemeService.secondaryContainer : (sinkMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer)

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10

                                MiraiIcon {
                                    name: Model.sinkIconKey(sinkBox.modelData) || "speaker"
                                    size: 15
                                    color: sinkBox.isDefault ? ThemeService.accent : ThemeService.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: Model.nodeLabel(sinkBox.modelData) || "Audio Output"
                                    font.family: Fonts.uiFont
                                    font.pixelSize: 12
                                    font.bold: sinkBox.isDefault
                                    color: sinkBox.isDefault ? ThemeService.fgBright : ThemeService.fg
                                    elide: Text.ElideRight
                                    width: parent.width - 50
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                MiraiIcon {
                                    visible: sinkBox.isDefault
                                    name: "check"
                                    size: 12
                                    color: ThemeService.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: sinkMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioService.setDefaultSink(sinkBox.modelData)
                            }
                        }
                    }
                }
            }

            // ================= 3. APPLICATIONS SECTION =================
            Column {
                width: parent.width
                spacing: 8
                visible: AudioService.audioStreams.length > 0

                Text {
                    text: "APPLICATIONS"
                    font.family: Fonts.uiFont
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1
                    color: ThemeService.fgMuted
                }

                Repeater {
                    model: AudioService.audioStreams

                    Rectangle {
                        id: streamCard
                        required property var modelData
                        readonly property var streamNode: modelData
                        readonly property real streamVolume: streamNode && streamNode.audio ? (streamNode.audio.volume * 100.0) : 0
                        readonly property bool streamMuted: streamNode && streamNode.audio ? streamNode.audio.muted : false
                        readonly property string streamName: Model.streamLabel(streamNode) || "App"

                        width: parent.width
                        height: 64
                        radius: 12
                        color: ThemeService.surfaceContainer

                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            RowLayout {
                                width: parent.width

                                Row {
                                    spacing: 8
                                    Layout.fillWidth: true

                                    MiraiIcon {
                                        visible: streamCard.streamMuted
                                        name: "volumeMute"
                                        size: 14
                                        color: ThemeService.danger
                                        anchors.verticalCenter: parent.verticalCenter

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: AudioService.toggleStreamMute(streamCard.streamNode)
                                        }
                                    }

                                    Text {
                                        text: streamCard.streamName
                                        font.family: Fonts.uiFont
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: ThemeService.fgBright
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Text {
                                    text: streamCard.streamMuted ? "MUTED" : (Math.round(streamSlider.liveValue) + "%")
                                    font.family: Fonts.monoFont
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: ThemeService.fgBright
                                }
                            }

                            Slider {
                                id: streamSlider
                                width: parent.width
                                from: 0
                                to: AudioService.maxVolumePercent
                                value: streamCard.streamVolume
                                muted: streamCard.streamMuted
                                onMoved: function(v) {
                                    AudioService.setStreamVolume(streamCard.streamNode, v)
                                }
                                onRightClicked: {
                                    AudioService.toggleStreamMute(streamCard.streamNode)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
