import QtQuick
import "../../../theme"
import "../../../services"

Item {
    id: root

    property real value: 50
    property real liveValue: value
    property real from: 0
    property real to: 100
    property bool muted: false
    property bool dragging: false
    property color fillColor: muted ? ThemeService.fgMuted : ThemeService.accent

    // Optional discrete stops (e.g. [9, 10, 11, 12, 14, 16, 20])
    property var stops: []
    readonly property bool isStepped: stops && stops.length > 0

    signal moved(real val)
    signal rightClicked()

    implicitWidth: 320
    implicitHeight: Fonts.scale(26)
    height: implicitHeight

    onValueChanged: {
        if (!dragging) {
            liveValue = value;
        }
    }

    readonly property int activeStopIndex: {
        if (!isStepped) return 0;
        var rounded = Math.round(liveValue);
        var idx = stops.indexOf(rounded);
        if (idx >= 0) return idx;
        var best = 0;
        var bestDiff = 1e9;
        for (var i = 0; i < stops.length; i++) {
            var diff = Math.abs(stops[i] - liveValue);
            if (diff < bestDiff) {
                bestDiff = diff;
                best = i;
            }
        }
        return best;
    }

    readonly property real range: Math.max(0.001, to - from)
    readonly property real continuousProgress: Math.max(0.0, Math.min(1.0, (liveValue - from) / range))
    readonly property real ratio: {
        if (isStepped) {
            return stops.length > 1 ? (activeStopIndex / (stops.length - 1)) : 0.0;
        }
        return continuousProgress;
    }

    readonly property real trackHeight: Fonts.scale(24)
    readonly property real dotInset: trackHeight / 2
    readonly property real usableWidth: Math.max(1, trackBg.width - (2 * dotInset))
    readonly property real thumbCenterX: dotInset + (ratio * usableWidth)

    // Recessed Pill Track
    Rectangle {
        id: trackBg
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: root.trackHeight
        radius: height / 2
        color: ThemeService.bgDarker
        border.color: ThemeService.withAlpha(ThemeService.border, 0.45)
        border.width: 1
        clip: true

        // Active Pill Fill Wrapping Thumb
        Rectangle {
            id: fillPill
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(trackBg.height, Math.min(trackBg.width, root.thumbCenterX + (trackBg.height / 2)))
            radius: trackBg.radius
            color: root.muted
                ? ThemeService.withAlpha(ThemeService.fgMuted, 0.24)
                : ThemeService.withAlpha(root.fillColor, 0.28)

            Behavior on width {
                enabled: root.isStepped && !root.dragging
                NumberAnimation { duration: Motion.short3; easing.type: Easing.OutCubic }
            }
        }

        // Stepped Dot Markers inside Pill Track
        Repeater {
            model: root.isStepped ? root.stops.length : 0

            Rectangle {
                required property int index
                visible: index !== root.activeStopIndex
                width: 4
                height: 4
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                x: {
                    var count = root.stops.length;
                    var r = count > 1 ? (index / (count - 1)) : 0.0;
                    return Math.round(root.dotInset + (r * root.usableWidth) - 2);
                }
                color: (index < root.activeStopIndex)
                    ? ThemeService.withAlpha(root.fillColor, 0.85)
                    : ThemeService.withAlpha(ThemeService.fgMuted, 0.55)
            }
        }

        // Circular Accent Thumb Dot
        Rectangle {
            id: thumb
            readonly property real thumbSize: Math.max(12, trackBg.height - 6)
            width: thumbSize
            height: thumbSize
            radius: thumbSize / 2
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(3, Math.min(trackBg.width - thumbSize - 3, root.thumbCenterX - (thumbSize / 2)))
            color: root.muted ? ThemeService.fgMuted : root.fillColor

            scale: (sliderMouse.containsMouse || sliderMouse.pressed) ? 1.12 : 1.0
            Behavior on scale {
                NumberAnimation {
                    duration: Motion.short2
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on x {
                enabled: root.isStepped && !root.dragging
                NumberAnimation { duration: Motion.short3; easing.type: Easing.OutCubic }
            }
        }
    }

    MouseArea {
        id: sliderMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        function updateFromPos(mouseX) {
            var relX = mouseX - root.dotInset;
            var pct = Math.max(0.0, Math.min(1.0, relX / root.usableWidth));
            if (root.isStepped) {
                var count = root.stops.length;
                if (count <= 1) return;
                var nearestIdx = Math.round(pct * (count - 1));
                var snapped = root.stops[nearestIdx];
                root.liveValue = snapped;
                root.value = snapped;
                root.moved(snapped);
            } else {
                var newVal = root.from + (pct * (root.to - root.from));
                root.liveValue = newVal;
                root.moved(newVal);
            }
        }

        onPressed: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            root.dragging = true;
            updateFromPos(mouse.x);
        }

        onPositionChanged: function(mouse) {
            if (pressed && !(mouse.buttons & Qt.RightButton)) {
                updateFromPos(mouse.x);
            }
        }

        onReleased: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
                root.dragging = false;
                root.value = root.liveValue;
            }
        }
    }
}
