import QtQuick
import "../../../theme"
import "../../../services"

Rectangle {
    id: root

    property var model: []
    property int currentIndex: 0
    property var currentValue: null

    signal selected(int index, var value)

    readonly property int count: model ? model.length : 0
    readonly property int segmentMinWidth: {
        if (!model || model.length === 0) return Fonts.scale(80);
        var maxLen = 0;
        for (var i = 0; i < model.length; i++) {
            var lbl = getLabel(model[i]);
            if (lbl.length > maxLen) maxLen = lbl.length;
        }
        return Math.max(Fonts.scale(56), Math.round(maxLen * Fonts.sizeSmall * 0.72 + Fonts.scale(26)));
    }

    implicitWidth: Math.max(180, count * segmentMinWidth + 6)
    implicitHeight: Fonts.scale(36)
    radius: 10
    color: ThemeService.bgDarker
    border.color: ThemeService.withAlpha(ThemeService.border, 0.45)
    border.width: 1
    clip: true

    readonly property real itemWidth: count > 0 ? (width - 6) / count : width

    function getLabel(item) {
        if (!item) return "";
        if (typeof item === "string") return item;
        return item.label !== undefined ? String(item.label) : String(item);
    }

    function getValue(item) {
        if (!item) return null;
        if (typeof item === "string") return item;
        return item.value !== undefined ? item.value : item;
    }

    onCurrentIndexChanged: {
        if (model && currentIndex >= 0 && currentIndex < model.length) {
            root.currentValue = getValue(model[currentIndex]);
        }
    }

    onCurrentValueChanged: {
        if (!model) return;
        for (var i = 0; i < model.length; i++) {
            if (getValue(model[i]) === root.currentValue) {
                if (root.currentIndex !== i) {
                    root.currentIndex = i;
                }
                break;
            }
        }
    }

    // Active Sliding Pill
    Rectangle {
        id: indicator
        y: 3
        height: parent.height - 6
        width: root.itemWidth
        x: 3 + (root.currentIndex * root.itemWidth)
        radius: 8
        color: ThemeService.surface
        border.color: ThemeService.withAlpha(ThemeService.accent, 0.5)
        border.width: 1
        visible: root.count > 0

        Behavior on x {
            NumberAnimation {
                duration: Motion.short4
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standardDecelerateCurve
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Motion.short4
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standardDecelerateCurve
            }
        }
    }

    // Segments
    Row {
        anchors.fill: parent
        anchors.margins: 3

        Repeater {
            model: root.model

            delegate: Item {
                id: segmentItem
                required property var modelData
                required property int index

                width: root.itemWidth
                height: parent.height

                readonly property bool isActive: root.currentIndex === segmentItem.index

                Text {
                    anchors.centerIn: parent
                    text: root.getLabel(segmentItem.modelData)
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeSmall
                    font.weight: segmentItem.isActive ? Fonts.weightSemiBold : Fonts.weightMedium
                    color: segmentItem.isActive ? ThemeService.accent : ThemeService.fgMuted

                    Behavior on color {
                        ColorAnimation { duration: Motion.short3 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        root.currentIndex = segmentItem.index;
                        var val = root.getValue(segmentItem.modelData);
                        root.currentValue = val;
                        root.selected(segmentItem.index, val);
                    }
                }
            }
        }
    }
}
