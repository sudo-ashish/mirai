import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: root

    property string text: ""
    property string iconName: ""
    property string variant: "neutral" // "neutral" | "accent" | "danger" | "warning"
    property bool compact: false
    property bool interactive: true

    signal clicked()

    readonly property bool isIconOnly: text.length === 0 && iconName.length > 0
    readonly property color toneColor: {
        switch (variant) {
            case "accent": return ThemeService.accent;
            case "danger": return ThemeService.danger;
            case "warning": return ThemeService.warning;
            default: return ThemeService.fgBright;
        }
    }

    implicitWidth: isIconOnly ? implicitHeight : (contentRow.implicitWidth + (compact ? 20 : 24))
    implicitHeight: compact ? Fonts.scale(30) : Fonts.scale(34)
    radius: 9
    opacity: interactive ? 1.0 : 0.55

    color: {
        if (interactive && mouseArea.containsMouse) {
            switch (variant) {
                case "danger": return ThemeService.withAlpha(ThemeService.danger, 0.22);
                case "accent": return ThemeService.withAlpha(ThemeService.accent, 0.22);
                default: return ThemeService.surface;
            }
        }
        switch (variant) {
            case "accent": return ThemeService.withAlpha(ThemeService.accent, 0.14);
            case "danger": return ThemeService.withAlpha(ThemeService.danger, 0.14);
            case "warning": return ThemeService.withAlpha(ThemeService.warning, 0.14);
            default: return ThemeService.bgDarker;
        }
    }

    border.color: {
        switch (variant) {
            case "accent": return ThemeService.withAlpha(ThemeService.accent, 0.48);
            case "danger": return ThemeService.withAlpha(ThemeService.danger, 0.48);
            case "warning": return ThemeService.withAlpha(ThemeService.warning, 0.48);
            default: return ThemeService.withAlpha(ThemeService.border, 0.5);
        }
    }
    border.width: 1

    Behavior on color {
        ColorAnimation { duration: Motion.short3 }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        MiraiIcon {
            visible: root.iconName.length > 0
            name: root.iconName
            size: root.compact ? Fonts.scale(15) : Fonts.scale(16)
            color: root.variant === "neutral"
                ? (mouseArea.containsMouse ? ThemeService.fgBright : ThemeService.fg)
                : root.toneColor
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.text.length > 0
            text: root.text
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeSmall
            font.weight: root.variant === "accent" ? Fonts.weightSemiBold : Fonts.weightMedium
            color: root.variant === "neutral" ? ThemeService.fg : root.toneColor
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: function(mouse) {
            mouse.accepted = true;
            root.clicked();
        }
    }
}
