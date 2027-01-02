pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../components"
import "../../../services"
import "../../../theme"

Item {
    id: pane
    required property var launcher
    readonly property alias themesListRef: themesList
    readonly property alias themeSearchInputRef: themeSearchInput
    anchors {
        fill: parent
        topMargin: 12
        bottomMargin: 8
    }
    visible: pane.launcher.currentView === "theme"

    RowLayout {
        id: themeHeaderRow
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: 16
            rightMargin: 16
        }
        height: 24
        spacing: 8

        Row {
            spacing: 8
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            MiraiIcon {
                name: "search"
                size: 13
                color: ThemeService.muted
                anchors.verticalCenter: parent.verticalCenter
            }

            TextInput {
                id: themeSearchInput
                width: 220
                anchors.verticalCenter: parent.verticalCenter
                font.family: pane.launcher.fontFamily
                font.pixelSize: 13
                color: ThemeService.fg
                selectionColor: ThemeService.selection
                selectedTextColor: ThemeService.bright_foreground
                clip: true

                Text {
                    text: "Search themes..."
                    font.family: pane.launcher.fontFamily
                    font.pixelSize: 13
                    color: ThemeService.withAlpha(ThemeService.muted, 0.6)
                    visible: !themeSearchInput.text && !themeSearchInput.activeFocus
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                }

                onTextChanged: {
                    pane.launcher.themeFilter = text.trim()
                    pane.launcher.themeIndex = 0
                    if (themesList) {
                        themesList.currentIndex = 0
                        themesList.positionViewAtIndex(0, ListView.Center)
                    }
                }

                Keys.onLeftPressed: pane.launcher.prevTheme()
                Keys.onRightPressed: pane.launcher.nextTheme()
                Keys.onUpPressed: pane.launcher.prevTheme()
                Keys.onDownPressed: pane.launcher.nextTheme()
                Keys.onReturnPressed: pane.launcher.applyCurrentTheme()
                Keys.onEnterPressed: pane.launcher.applyCurrentTheme()
                Keys.onEscapePressed: pane.launcher.close()
            }
        }
    }

    ListView {
        id: themesList
        anchors {
            top: themeHeaderRow.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
            leftMargin: 16
            rightMargin: 16
        }
        height: 114
        orientation: ListView.Horizontal
        spacing: 12
        clip: true
        model: pane.launcher.filteredThemes
        currentIndex: pane.launcher.themeIndex

        preferredHighlightBegin: (width - 160) / 2
        preferredHighlightEnd: (width - 160) / 2
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: 220

        header: Item { width: (themesList.width - 160) / 2 }
        footer: Item { width: (themesList.width - 160) / 2 }

        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
            target: null
            onWheel: function(event) {
                if (event.angleDelta.y > 0 || event.angleDelta.x < 0) {
                    pane.launcher.prevTheme()
                } else if (event.angleDelta.y < 0 || event.angleDelta.x > 0) {
                    pane.launcher.nextTheme()
                }
            }
        }

        delegate: Item {
            id: cardItem
            required property var modelData
            required property int index

            readonly property bool isSelected: (pane.launcher.currentView === "theme") && (pane.launcher.themeIndex === cardItem.index)
            readonly property bool isCurrentTheme: modelData.isCurrent === true
            readonly property color themeAccent: (modelData.accent && modelData.accent !== "") ? modelData.accent : ThemeService.accent
            readonly property color themeBg: (modelData.background && modelData.background !== "") ? modelData.background : "#282828"
            readonly property color themeFg: (modelData.foreground && modelData.foreground !== "") ? modelData.foreground : ThemeService.bright_foreground
            readonly property var cardPalette: pane.launcher.getThemePalette(modelData)

            width: 160
            height: 114

            Rectangle {
                id: cardRect
                width: 160
                height: 98
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: cardItem.isSelected ? -4 : 0
                radius: 14

                scale: cardItem.isSelected ? 1.05 : (cardMouse.containsMouse ? 1.02 : 1.0)

                Behavior on scale {
                    NumberAnimation { duration: Motion.springDuration; easing.type: Easing.OutBack; easing.overshoot: Motion.springOvershoot }
                }
                Behavior on anchors.verticalCenterOffset {
                    NumberAnimation { duration: Motion.short4; easing.type: Easing.OutCubic }
                }

                color: cardItem.themeBg

                border.color: cardItem.isSelected
                    ? cardItem.themeAccent
                    : (cardItem.isCurrentTheme ? ThemeService.withAlpha(cardItem.themeAccent, 0.45) : ThemeService.withAlpha(ThemeService.border, 0.22))
                border.width: cardItem.isSelected ? 2 : 1

                Behavior on border.color { ColorAnimation { duration: 160 } }
                Behavior on border.width { NumberAnimation { duration: 160 } }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (cardItem.isSelected) {
                            pane.launcher.applyTheme(cardItem.modelData.id)
                        } else {
                            pane.launcher.selectTheme(cardItem.index)
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 12

                    // 6 Color dots palette row
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6

                        Repeater {
                            model: cardItem.cardPalette

                            Rectangle {
                                required property var modelData
                                width: 10
                                height: 10
                                radius: 5
                                color: modelData
                            }
                        }
                    }

                    // Theme name text
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cardItem.modelData.id ? cardItem.modelData.id.toLowerCase() : (cardItem.modelData.name || "").toLowerCase()
                        font.family: pane.launcher.fontFamily
                        font.pixelSize: 12
                        font.weight: cardItem.isSelected ? Fonts.weightBold : Fonts.weightMedium
                        color: cardItem.isSelected
                            ? cardItem.themeFg
                            : ThemeService.withAlpha(cardItem.themeFg, 0.72)
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Bottom Right: "Enter to apply" hint
    Text {
        anchors {
            right: parent.right
            rightMargin: 16
            bottom: parent.bottom
            bottomMargin: 4
        }
        text: "Enter to apply"
        font.family: pane.launcher.fontFamily
        font.pixelSize: 11
        color: ThemeService.withAlpha(ThemeService.muted, 0.7)
    }
}
