import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"
import "../components"
import "../../../services/AudioModel.js" as AudioModel

ColumnLayout {
    id: root

    property string searchQuery: ""
    signal navigateRequested(string route)

    spacing: 20
    width: parent ? parent.width : 600

    function matchesQuery(text) {
        var q = root.searchQuery.trim().toLowerCase();
        if (q.length === 0 || "audio".indexOf(q) !== -1) return false;
        return String(text || "").toLowerCase().indexOf(q) !== -1;
    }

    Component.onCompleted: {
        AudioService.refreshSinkAvailability();
    }

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: AudioService.muted ? "volumeMute" : "volumeHigh"
        title: "Audio"
        subtitle: "PipeWire master levels, output routing, microphone input, and app mixer."
    }

    // =========================================================================
    // 1. Master Output
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Output (Speakers & Headphones)"

        SettingsSliderRow {
            id: outVolumeCard
            title: "Output volume"
            iconName: AudioService.muted ? "volumeMute" : AudioService.iconKey
            iconColor: AudioService.muted
                ? ThemeService.danger
                : (Math.round(AudioService.volume * 100) > 100 ? ThemeService.warning : ThemeService.accent)
            value: Math.round(AudioService.volume * 100)
            from: 0
            to: AudioService.maxVolumePercent
            valueLabel: (AudioService.muted ? "Muted (" : "") + Math.round(AudioService.volume * 100) + "%" + (AudioService.muted ? ")" : "")
            muted: AudioService.muted
            fillColor: AudioService.muted
                ? ThemeService.fgMuted
                : (Math.round(AudioService.volume * 100) > 100 ? ThemeService.warning : ThemeService.accent)
            showDivider: true
            highlighted: root.matchesQuery("output volume speaker headphones")
            onMoved: function(val) {
                AudioService.setVolume(val / 100.0);
            }
        }

        Connections {
            target: AudioService
            function onVolumeChanged() {
                outVolumeCard.value = Math.round(AudioService.volume * 100);
            }
        }

        Item {
            width: parent.width
            implicitHeight: muteControlRow.implicitHeight + 24

            RowLayout {
                id: muteControlRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 10

                SettingsActionButton {
                    iconName: AudioService.muted ? "volumeMute" : "volumeHigh"
                    text: AudioService.muted ? "Unmute Output" : "Mute Output"
                    variant: AudioService.muted ? "danger" : "neutral"
                    compact: true
                    onClicked: AudioService.toggleMute()
                }

                Text {
                    Layout.fillWidth: true
                    text: AudioModel.outputVolumeName(AudioService.volume, AudioService.muted)
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeSm
                    color: ThemeService.fgMuted
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                height: 1
                color: ThemeService.withAlpha(ThemeService.border, 0.28)
                visible: AudioService.sinks && AudioService.sinks.length > 0
            }
        }

        Repeater {
            model: AudioService.sinks

            delegate: SettingsRow {
                required property var modelData
                required property int index

                readonly property bool isCurrentDefault: AudioService.defaultSink && AudioService.defaultSink.id === modelData.id
                iconName: AudioModel.sinkIconKey(modelData)
                iconColor: isCurrentDefault ? ThemeService.accent : ThemeService.fgMuted
                title: AudioModel.nodeLabel(modelData)
                subtitle: isCurrentDefault ? "Active output device" : "Output sink"
                showDivider: index < (AudioService.sinks.length - 1)
                clickable: true
                highlighted: root.matchesQuery(AudioModel.nodeLabel(modelData))
                onClicked: AudioService.setDefaultSink(modelData)

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    color: isCurrentDefault ? ThemeService.accent : "transparent"
                    border.color: isCurrentDefault ? ThemeService.accent : ThemeService.withAlpha(ThemeService.border, 0.7)
                    border.width: 1

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: ThemeService.onAccent
                        visible: isCurrentDefault
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. Maximum Volume Limit
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Volume Limit"

        SettingsSliderRow {
            id: maxVolumeCard
            title: "Max device volume"
            iconName: "volumeHigh"
            iconColor: AudioService.maxVolumePercent > 100 ? ThemeService.warning : ThemeService.accent
            value: AudioService.maxVolumePercent
            from: 100
            to: 150
            valueLabel: AudioService.maxVolumePercent + "%"
            fillColor: AudioService.maxVolumePercent > 100 ? ThemeService.warning : ThemeService.accent
            showDivider: true
            highlighted: root.matchesQuery("max maximum volume limit boost")
            onMoved: function(val) {
                AudioService.setMaxVolume(Math.round(val));
            }
        }

        Connections {
            target: AudioService
            function onMaxVolumePercentChanged() {
                maxVolumeCard.value = AudioService.maxVolumePercent;
            }
        }

        Item {
            width: parent.width
            implicitHeight: presetsRow.implicitHeight + 24

            RowLayout {
                id: presetsRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "Highest volume ceiling (default 100%)"
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeSm
                    color: ThemeService.fgMuted
                    elide: Text.ElideRight
                }

                Row {
                    spacing: 6

                    Repeater {
                        model: [100, 110, 120, 130, 140, 150]

                        delegate: SettingsActionButton {
                            required property int modelData
                            readonly property bool isActive: AudioService.maxVolumePercent === modelData

                            text: modelData + "%"
                            variant: isActive ? "accent" : "neutral"
                            compact: true
                            onClicked: AudioService.setMaxVolume(modelData)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. Microphone Input
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Microphone Input"

        SettingsSliderRow {
            id: inVolumeCard
            title: "Input level"
            iconName: AudioService.inputMuted ? "micOff" : "mic"
            iconColor: AudioService.inputMuted ? ThemeService.danger : ThemeService.accent
            value: Math.round(AudioService.inputVolume * 100)
            from: 0
            to: AudioService.maxVolumePercent
            valueLabel: (AudioService.inputMuted ? "Muted (" : "") + Math.round(AudioService.inputVolume * 100) + "%" + (AudioService.inputMuted ? ")" : "")
            muted: AudioService.inputMuted
            showDivider: true
            highlighted: root.matchesQuery("mic microphone input level")
            onMoved: function(val) {
                AudioService.setInputVolume(val / 100.0);
            }
        }

        Connections {
            target: AudioService
            function onInputVolumeChanged() {
                inVolumeCard.value = Math.round(AudioService.inputVolume * 100);
            }
        }

        Item {
            width: parent.width
            implicitHeight: micMuteRowWrap.implicitHeight + 24

            RowLayout {
                id: micMuteRowWrap
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16

                SettingsActionButton {
                    iconName: AudioService.inputMuted ? "micOff" : "mic"
                    text: AudioService.inputMuted ? "Unmute Mic" : "Mute Mic"
                    variant: AudioService.inputMuted ? "danger" : "neutral"
                    compact: true
                    onClicked: AudioService.toggleInputMute()
                }

                Item { Layout.fillWidth: true }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                height: 1
                color: ThemeService.withAlpha(ThemeService.border, 0.28)
                visible: AudioService.sources && AudioService.sources.length > 0
            }
        }

        Repeater {
            model: AudioService.sources

            delegate: SettingsRow {
                required property var modelData
                required property int index

                readonly property bool isCurrentDefault: AudioService.defaultSource && AudioService.defaultSource.id === modelData.id
                iconName: AudioModel.sourceIconKey(modelData)
                iconColor: isCurrentDefault ? ThemeService.accent : ThemeService.fgMuted
                title: AudioModel.nodeLabel(modelData)
                subtitle: isCurrentDefault ? "Active input device" : "Input source"
                showDivider: index < (AudioService.sources.length - 1)
                clickable: true
                highlighted: root.matchesQuery(AudioModel.nodeLabel(modelData))
                onClicked: AudioService.setDefaultSource(modelData)

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    color: isCurrentDefault ? ThemeService.accent : "transparent"
                    border.color: isCurrentDefault ? ThemeService.accent : ThemeService.withAlpha(ThemeService.border, 0.7)
                    border.width: 1

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: ThemeService.onAccent
                        visible: isCurrentDefault
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. Per-Application Mixer
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Application Mixer"

        Item {
            visible: !AudioService.audioStreams || AudioService.audioStreams.length === 0
            width: parent.width
            implicitHeight: 96

            Column {
                anchors.centerIn: parent
                spacing: 6

                MiraiIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "music"
                    size: Fonts.scale(22)
                    color: ThemeService.fgMuted
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No active application audio streams"
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeSm
                    color: ThemeService.fgMuted
                }
            }
        }

        Repeater {
            model: AudioService.audioStreams

            delegate: Item {
                id: streamCard
                required property var modelData
                required property int index
                readonly property bool isStreamMuted: modelData.audio ? modelData.audio.muted : false

                width: parent.width
                implicitHeight: streamLayout.implicitHeight + 28

                ColumnLayout {
                    id: streamLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: Fonts.scale(28)
                            Layout.preferredHeight: Fonts.scale(28)
                            radius: width / 2
                            color: ThemeService.withAlpha(ThemeService.accent, 0.14)

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "apps"
                                size: Fonts.scale(14)
                                color: ThemeService.accent
                            }
                        }

                        Text {
                            text: AudioModel.nodeLabel(modelData) || "Audio Stream"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeBase
                            font.weight: Fonts.weightMedium
                            color: ThemeService.fgBright
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: Math.round((modelData.audio ? modelData.audio.volume : 0) * 100) + "%"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeDefault
                            font.weight: Fonts.weightMedium
                            color: streamCard.isStreamMuted ? ThemeService.danger : ThemeService.fgMuted
                        }

                        SettingsActionButton {
                            iconName: streamCard.isStreamMuted ? "volumeMute" : "volumeHigh"
                            variant: streamCard.isStreamMuted ? "danger" : "neutral"
                            compact: true
                            onClicked: AudioService.toggleStreamMute(modelData)
                        }
                    }

                    SettingsSlider {
                        Layout.fillWidth: true
                        value: modelData.audio ? Math.round(modelData.audio.volume * 100) : 0
                        from: 0
                        to: AudioService.maxVolumePercent
                        muted: streamCard.isStreamMuted
                        onMoved: function(val) {
                            AudioService.setStreamVolume(modelData, val / 100.0);
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    height: 1
                    color: ThemeService.withAlpha(ThemeService.border, 0.28)
                    visible: streamCard.index < (AudioService.audioStreams.length - 1)
                }
            }
        }
    }
}
