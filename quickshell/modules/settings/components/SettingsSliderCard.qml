import QtQuick
import "../../../theme"
import "../../../services"

Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property color iconColor: ThemeService.accent
    property color iconBgColor: ThemeService.withAlpha(iconColor, 0.14)
    property string valueLabel: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property var stops: []
    property bool muted: false
    property color fillColor: muted ? ThemeService.fgMuted : ThemeService.accent

    signal moved(real val)

    implicitWidth: parent ? parent.width : 500
    implicitHeight: innerRow.implicitHeight
    radius: 15
    color: ThemeService.bg
    border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
    border.width: 1

    SettingsSliderRow {
        id: innerRow
        anchors.left: parent.left
        anchors.right: parent.right
        title: root.title
        subtitle: root.subtitle
        iconName: root.iconName
        iconColor: root.iconColor
        iconBgColor: root.iconBgColor
        valueLabel: root.valueLabel
        value: root.value
        from: root.from
        to: root.to
        stops: root.stops
        muted: root.muted
        fillColor: root.fillColor
        onMoved: function(val) {
            root.value = val;
            root.moved(val);
        }
    }
}
