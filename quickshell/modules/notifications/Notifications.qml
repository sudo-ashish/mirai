import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Item {
    id: root

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: popupWindow
            required property var modelData
            screen: modelData
            visible: NotificationService.popupModel.count > 0

            WlrLayershell.namespace: "mirai-notifications"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors { top: true; bottom: true; left: true; right: true }

            // Click-through except over toasts
            mask: Region { item: popupColumn }

            ColumnLayout {
                id: popupColumn
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Appearance.notificationTopMargin
                spacing: Appearance.notificationSpacing

                Repeater {
                    model: NotificationService.popupModel

                    delegate: Item {
                        id: cardSlot
                        required property int index
                        required property var id
                        required property string app
                        required property string appIcon
                        required property string summary
                        required property string body
                        required property string image
                        required property string iconKey
                        required property int urgency
                        required property double expireTimeout
                        required property double remainingMs
                        required property double timestamp
                        required property string actionsJson

                        Layout.preferredWidth: card.implicitWidth
                        Layout.alignment: Qt.AlignHCenter
                        implicitHeight: card.implicitHeight

                        readonly property real lifetime: cardSlot.expireTimeout > 0 ? cardSlot.expireTimeout : (cardSlot.urgency === 2 ? 10000 : 5000)
                        readonly property real progressValue: lifetime > 0 ? (cardSlot.remainingMs / lifetime) : 1.0

                        // M3 Shared Axis Y + Z entrance transition
                        property real enterProgress: 0.0
                        NumberAnimation on enterProgress {
                            from: 0.0
                            to: 1.0
                            duration: Motion.enterYDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Motion.emphasizedDecelerateCurve
                        }

                        opacity: cardSlot.enterProgress
                        scale: Motion.enterZScaleStart + (1.0 - Motion.enterZScaleStart) * cardSlot.enterProgress
                        transform: Translate {
                            y: (1.0 - cardSlot.enterProgress) * -16
                        }

                        NotificationCard {
                            id: card
                            anchors.horizontalCenter: parent.horizontalCenter
                            notifId: cardSlot.id
                            app: cardSlot.app
                            appIcon: cardSlot.appIcon
                            summary: cardSlot.summary
                            body: cardSlot.body
                            image: cardSlot.image
                            iconKey: cardSlot.iconKey
                            urgency: cardSlot.urgency
                            timestamp: cardSlot.timestamp
                            actionsJson: cardSlot.actionsJson
                            progress: cardSlot.progressValue
                            hasTimeout: cardSlot.urgency !== 2 && cardSlot.expireTimeout > 0

                            Connections {
                                target: card
                                function onHoveredChanged() {
                                    NotificationService.setItemHovered(cardSlot.id, card.hovered);
                                }
                            }

                            onCloseRequested: NotificationService.dismissPopup(cardSlot.id)
                            onCardClicked: NotificationService.invokeAction(cardSlot.id, "default")
                            onActionRequested: function(actionId) {
                                NotificationService.invokeAction(cardSlot.id, actionId);
                            }
                        }
                    }
                }
            }
        }
    }
}
