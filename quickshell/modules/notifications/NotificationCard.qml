import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../services"
import "../../components"
import "../../services/NotificationLogic.js" as NotificationLogic

Rectangle {
    id: root

    property var notifId: 0
    property string app: ""
    property string appIcon: ""
    property string summary: ""
    property string body: ""
    property string image: ""
    property string iconKey: ""
    property int urgency: 1 // 0=Low, 1=Normal, 2=Critical
    property double timestamp: 0
    property string actionsJson: "[]"
    property real progress: 1.0 // 1.0 -> 0.0 remaining lifetime
    property bool hasTimeout: true

    readonly property bool hovered: hoverTracker.hovered

    signal closeRequested()
    signal cardClicked()
    signal actionRequested(string actionId)

    function iconSource(icon) {
        const value = String(icon || "").trim();
        if (value.length === 0) return "";
        return IconService.resolve(value);
    }

    readonly property string smallIconSource: image.length > 0 ? (image.charAt(0) === "/" ? "file://" + image : image) : iconSource(appIcon)
    readonly property bool hasIconSource: smallIconSource.length > 0
    readonly property string sanitizedBody: NotificationLogic.sanitizeBody(body, app, appIcon)
    readonly property string styledBody: NotificationLogic.styledBody(body, app, appIcon)

    readonly property color accentColor: urgency === 2 ? ThemeService.danger : (urgency === 0 ? ThemeService.fgMuted : ThemeService.accent)

    property var actionList: []
    Component.onCompleted: updateActionList()
    onActionsJsonChanged: updateActionList()

    function updateActionList() {
        try {
            actionList = JSON.parse(actionsJson || "[]");
        } catch (e) {
            actionList = [];
        }
    }

    implicitWidth: Appearance.notificationWidth
    implicitHeight: mainColumn.implicitHeight + Appearance.spacingLarge * 2
    radius: Appearance.notificationRadius
    color: ThemeService.withAlpha(ThemeService.bgDark, ThemeService.baseOpacity)
    border.color: ThemeService.border
    border.width: Appearance.borderWidthThin
    clip: true

    HoverHandler { id: hoverTracker }

    // Main clickable surface
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                root.closeRequested();
            } else {
                root.cardClicked();
            }
        }
    }

    ColumnLayout {
        id: mainColumn
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Appearance.spacingLarge
        anchors.leftMargin: Appearance.spacingLarge + 2
        anchors.rightMargin: Appearance.spacingLarge + 2
        spacing: Appearance.spacingMedium

        // Top Row: App Icon / Glyph, App Name, Close Button
        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacingMedium

            // Icon / Glyph Slot
            Item {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                Layout.alignment: Qt.AlignVCenter

                Image {
                    id: iconImg
                    anchors.fill: parent
                    source: root.smallIconSource
                    sourceSize.width: 44
                    sourceSize.height: 44
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    visible: root.hasIconSource && iconImg.status === Image.Ready
                }

                MiraiIcon {
                    anchors.centerIn: parent
                    visible: !iconImg.visible
                    name: root.iconKey && root.iconKey.length > 0 ? root.iconKey : "bell"
                    size: Fonts.sizeMedium + 1
                    color: root.accentColor
                }
            }

            // App Name
            Text {
                Layout.fillWidth: true
                text: (root.app.length > 0 ? root.app : "System").toUpperCase()
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeXs + 1
                font.weight: Fonts.weightBold
                color: ThemeService.fgMuted
                elide: Text.ElideRight
            }

            // Close Button
            Rectangle {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: 11
                color: closeBtnArea.containsMouse ? ThemeService.surfaceHigh : "transparent"

                MiraiIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: Fonts.sizeSmall + 2
                    color: closeBtnArea.containsMouse ? ThemeService.danger : ThemeService.fgMuted
                }

                MouseArea {
                    id: closeBtnArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        // Summary Title
        Text {
            Layout.fillWidth: true
            visible: root.summary.length > 0
            text: root.summary
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeRegular + 1
            font.weight: Fonts.weightBold
            color: ThemeService.fg
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            maximumLineCount: 2
        }

        // Body Text
        Text {
            Layout.fillWidth: true
            visible: root.sanitizedBody.length > 0
            text: root.styledBody
            textFormat: Text.StyledText
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeRegular
            color: ThemeService.fg
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            maximumLineCount: 4
        }

        // Actions Row
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacingSmall
            visible: root.actionList.length > 0
            spacing: Appearance.spacingMedium

            Repeater {
                model: root.actionList

                delegate: Rectangle {
                    required property var modelData
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: actionLabel.implicitWidth + 20
                    radius: Appearance.radiusSmall + 2
                    color: actionMouseArea.containsMouse ? ThemeService.surfaceHigh : ThemeService.surface
                    border.color: ThemeService.border
                    border.width: Appearance.borderWidthThin

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: modelData.text || modelData.id
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeSmall
                        font.weight: Fonts.weightBold
                        color: ThemeService.fg
                    }

                    MouseArea {
                        id: actionMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.actionRequested(modelData.id)
                    }
                }
            }
        }
    }
}
