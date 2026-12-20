import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    property real value: 50
    property real liveValue: value
    property real from: 0
    property real to: 100
    property bool muted: false
    property bool dragging: false

    property string icon: ""
    property string iconKey: ""
    property string suffix: "%"
    property bool showLabel: false
    property string labelText: ""
    property color fillColor: muted ? ThemeService.fgMuted : ThemeService.accent

    // Optional discrete stepped stops (e.g. [9, 10, 11, 12, 14, 16, 20])
    property var stops: []
    readonly property bool isStepped: stops && stops.length > 0
    readonly property real dotInset: 8

    signal moved(real val)
    signal rightClicked()

    implicitWidth: Appearance.sliderWidth
    implicitHeight: 20
    height: 20

    onValueChanged: {
        if (!dragging) {
            liveValue = value
        }
    }

    // Stepped active index calculation
    readonly property int activeStopIndex: {
        if (!isStepped) return 0
        var idx = stops.indexOf(Math.round(liveValue))
        if (idx >= 0) return idx
        var best = 0
        var bestDiff = 1e9
        for (var i = 0; i < stops.length; i++) {
            var diff = Math.abs(stops[i] - liveValue)
            if (diff < bestDiff) {
                bestDiff = diff
                best = i
            }
        }
        return best
    }

    readonly property real range: Math.max(0.001, to - from)
    readonly property real continuousProgress: Math.max(0.0, Math.min(1.0, (liveValue - from) / range))

    Row {
        id: layoutRow
        anchors.fill: parent
        spacing: Appearance.sliderSpacing

        MiraiIcon {
            visible: root.icon.length > 0 || root.iconKey.length > 0
            name: root.iconKey.length > 0 ? root.iconKey : root.icon
            size: Fonts.sizeMedium
            color: root.fillColor
            anchors.verticalCenter: parent.verticalCenter
        }

        Item {
            id: trackContainer
            width: parent.width - (root.icon.length > 0 || root.iconKey.length > 0 ? 28 : 0) - (root.showLabel ? 45 : 0)
            height: parent.height
            anchors.verticalCenter: parent.verticalCenter

            // Slim M3 Track (8px, radius 4)
            Rectangle {
                id: trackBg
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 8
                radius: 4
                color: ThemeService.surfaceContainerHigh
                clip: true

                // Filled portion
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: {
                        if (root.isStepped) {
                            var count = root.stops.length
                            if (count <= 1) return 0
                            var ratio = root.activeStopIndex / (count - 1)
                            var usableW = trackBg.width - (2 * root.dotInset)
                            return Math.round(root.dotInset + (ratio * usableW))
                        } else {
                            return Math.max(0, Math.min(parent.width, parent.width * root.continuousProgress))
                        }
                    }
                    radius: 4
                    color: root.fillColor

                    Behavior on width {
                        enabled: root.isStepped && !root.dragging
                        NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                    }
                }

                // Inset 3x3 Tick Dots when stepped
                Repeater {
                    model: root.isStepped ? root.stops.length : 0

                    Rectangle {
                        required property int index
                        width: 3
                        height: 3
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        x: {
                            var count = root.stops.length
                            if (count <= 1) return root.dotInset - 1.5
                            var ratio = index / (count - 1)
                            var usableW = trackBg.width - (2 * root.dotInset)
                            return Math.round(root.dotInset + (ratio * usableW) - 1.5)
                        }
                        color: (index <= root.activeStopIndex) ? ThemeService.surface : ThemeService.fgBright
                        opacity: (index <= root.activeStopIndex) ? 0.85 : 0.45
                    }
                }
            }

            // Slim M3 Vertical Pill Thumb (width 3, height 14, radius 1.5)
            Rectangle {
                id: thumb
                width: 3
                height: 14
                radius: 1.5
                color: ThemeService.fgBright
                anchors.verticalCenter: parent.verticalCenter
                x: {
                    if (root.isStepped) {
                        var count = root.stops.length
                        if (count <= 1) return root.dotInset - 1.5
                        var ratio = root.activeStopIndex / (count - 1)
                        var usableW = trackContainer.width - (2 * root.dotInset)
                        return Math.round(root.dotInset + (ratio * usableW) - 1.5)
                    } else {
                        return Math.max(0, Math.min(trackBg.width - width, (trackBg.width * root.continuousProgress) - (width / 2)))
                    }
                }

                scale: sliderMouse.containsMouse || sliderMouse.pressed ? 1.25 : 1.0
                Behavior on scale {
                    NumberAnimation {
                        duration: Motion.short3
                        easing.type: Easing.OutBack
                        easing.overshoot: Motion.springOvershoot
                    }
                }

                Behavior on x {
                    enabled: root.isStepped && !root.dragging
                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                }
            }

            MouseArea {
                id: sliderMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton

                function updateFromPos(mouseX) {
                    if (root.isStepped) {
                        var count = root.stops.length
                        if (count <= 1) return
                        var usableW = trackContainer.width - (2 * root.dotInset)
                        var relX = mouseX - root.dotInset
                        var ratio = Math.max(0.0, Math.min(1.0, relX / usableW))
                        var nearestIdx = Math.round(ratio * (count - 1))
                        var newVal = root.stops[nearestIdx]
                        root.liveValue = newVal
                        root.value = newVal
                        root.moved(newVal)
                    } else {
                        var pct = Math.max(0.0, Math.min(1.0, mouseX / trackBg.width))
                        var newVal = root.from + (pct * (root.to - root.from))
                        root.liveValue = newVal
                        root.moved(newVal)
                    }
                }

                onPressed: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        root.rightClicked()
                        return
                    }
                    root.dragging = true
                    updateFromPos(mouse.x)
                }

                onPositionChanged: function(mouse) {
                    if (pressed && !(mouse.buttons & Qt.RightButton)) {
                        updateFromPos(mouse.x)
                    }
                }

                onReleased: function(mouse) {
                    if (mouse.button === Qt.LeftButton) {
                        root.dragging = false
                        root.value = root.liveValue
                    }
                }
            }
        }

        Text {
            visible: root.showLabel
            text: root.labelText.length > 0 ? root.labelText : (Math.round(root.liveValue) + root.suffix)
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeSmall
            color: ThemeService.fgMuted
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
