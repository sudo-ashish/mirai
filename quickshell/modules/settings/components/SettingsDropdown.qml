import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../theme"
import "../../../services"
import "../../../components"

Item {
    id: root

    property var model: []
    property string currentValue: ""
    property string placeholder: "Select..."
    property bool searchable: true

    signal selected(string value)

    implicitWidth: Fonts.scale(220)
    implicitHeight: Fonts.scale(36)

    property string _filterText: ""
    readonly property var filteredModel: {
        var list = root.model || [];
        var q = root._filterText.trim().toLowerCase();
        if (q.length === 0) return list;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var item = String(list[i]);
            if (item.toLowerCase().indexOf(q) !== -1) {
                out.push(item);
            }
        }
        return out;
    }

    Rectangle {
        id: triggerBox
        anchors.fill: parent
        radius: 9
        color: ThemeService.bgDarker
        border.color: (menuPopup.opened || triggerMouse.containsMouse)
            ? ThemeService.accent
            : ThemeService.withAlpha(ThemeService.border, 0.55)
        border.width: 1

        Behavior on border.color {
            ColorAnimation { duration: Motion.short3 }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: root.currentValue.length > 0 ? root.currentValue : root.placeholder
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeDefault
                color: root.currentValue.length > 0 ? ThemeService.fgBright : ThemeService.fgMuted
                elide: Text.ElideRight
            }

            MiraiIcon {
                name: menuPopup.opened ? "chevronUp" : "chevronDown"
                size: Fonts.scale(14)
                color: menuPopup.opened ? ThemeService.accent : ThemeService.fgMuted
            }
        }

        MouseArea {
            id: triggerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (menuPopup.opened) {
                    menuPopup.close();
                } else {
                    menuPopup.open();
                }
            }
        }
    }

    Popup {
        id: menuPopup
        x: 0
        y: root.height + 6
        width: Math.max(root.width, Fonts.scale(240))
        height: Math.min(Fonts.scale(260), popupCol.implicitHeight + 16)
        padding: 8
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

        onOpened: {
            root._filterText = "";
            if (root.searchable && searchInput) {
                searchInput.forceActiveFocus();
            }
        }

        background: Rectangle {
            radius: 12
            color: ThemeService.bg
            border.color: ThemeService.withAlpha(ThemeService.border, 0.65)
            border.width: 1
        }

        contentItem: ColumnLayout {
            id: popupCol
            spacing: 6

            // Optional Filter Input
            Rectangle {
                visible: root.searchable
                Layout.fillWidth: true
                Layout.preferredHeight: Fonts.scale(32)
                radius: 8
                color: ThemeService.bgDarker
                border.color: searchInput.activeFocus ? ThemeService.accent : ThemeService.withAlpha(ThemeService.border, 0.45)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    MiraiIcon {
                        name: "search"
                        size: Fonts.scale(13)
                        color: searchInput.activeFocus ? ThemeService.accent : ThemeService.fgMuted
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Fonts.uiFont
                        font.pixelSize: Fonts.sizeSm
                        color: ThemeService.fgBright
                        clip: true
                        text: root._filterText
                        onTextChanged: root._filterText = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Filter..."
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSm
                            color: ThemeService.fgMuted
                            visible: searchInput.text.length === 0
                        }
                    }
                }
            }

            ListView {
                id: listView
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: Math.min(Fonts.scale(200), contentHeight)
                clip: true
                spacing: 2
                model: root.filteredModel
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: listView.contentHeight > listView.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                    width: 4
                    contentItem: Rectangle {
                        implicitWidth: 4
                        radius: 2
                        color: ThemeService.fgMuted
                        opacity: 0.45
                    }
                }

                delegate: Rectangle {
                    id: itemRow
                    required property var modelData
                    readonly property string valStr: String(modelData)
                    readonly property bool isCurrent: valStr === root.currentValue

                    width: listView.width
                    height: Fonts.scale(32)
                    radius: 8
                    color: isCurrent
                        ? ThemeService.withAlpha(ThemeService.accent, 0.16)
                        : (rowMouse.containsMouse ? ThemeService.surface : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: itemRow.valStr
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSm
                            font.weight: itemRow.isCurrent ? Fonts.weightSemiBold : Fonts.weightNormal
                            color: itemRow.isCurrent ? ThemeService.accent : ThemeService.fgBright
                            elide: Text.ElideRight
                        }

                        MiraiIcon {
                            visible: itemRow.isCurrent
                            name: "check"
                            size: Fonts.scale(13)
                            color: ThemeService.accent
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.currentValue = itemRow.valStr;
                            root.selected(itemRow.valStr);
                            menuPopup.close();
                        }
                    }
                }
            }
        }
    }
}
