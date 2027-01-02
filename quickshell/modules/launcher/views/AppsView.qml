pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../components"
import "../../../services"
import "../../../theme"

Item {
    id: pane
    required property var launcher
    readonly property alias searchInputRef: searchInput
    readonly property alias listViewRef: listView
    anchors.fill: parent
    visible: pane.launcher.currentView === "apps"

    Item {
        anchors {
            top: parent.top
            topMargin: 14
            left: parent.left
            leftMargin: 10
            right: parent.right
            rightMargin: 10
            bottom: searchContainer.top
            bottomMargin: 8
        }

        ListView {
            id: listView
            anchors.fill: parent
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: pane.launcher.filteredItems

            delegate: Rectangle {
                id: itemDelegate
                required property var modelData
                required property int index

                width: listView.width
                height: Appearance.launcherItemHeight
                radius: Appearance.launcherItemRadius

                readonly property bool isSelected: listView.currentIndex === index
                readonly property bool isHovered: itemMouse.containsMouse

                color: isSelected
                    ? ThemeService.withAlpha(ThemeService.accent, 0.16)
                    : (isHovered ? ThemeService.withAlpha(ThemeService.surface, 0.28) : "transparent")
                border.width: 0

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 14

                    // Left Icon Box (32x32)
                    Item {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        Layout.alignment: Qt.AlignVCenter

                        // Action Icon Badge
                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            visible: itemDelegate.modelData.type === "action"
                            color: itemDelegate.isSelected ? ThemeService.withAlpha(ThemeService.accent, 0.25) : ThemeService.withAlpha(ThemeService.surface, 0.35)
                            border.width: 0

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: itemDelegate.modelData.iconGlyph || "apps"
                                size: 16
                                color: itemDelegate.isSelected ? ThemeService.accent : ThemeService.muted
                            }
                        }

                        // App Icon
                        Image {
                            id: appIconImg
                            anchors.fill: parent
                            source: {
                                if (itemDelegate.modelData.type === "action" || !itemDelegate.modelData.icon) return ""
                                if (itemDelegate.modelData.icon.indexOf("image://icon/") === 0 && IconService.ready) {
                                    const rawName = itemDelegate.modelData.icon.slice(13)
                                    return IconService.resolveApp(rawName, itemDelegate.modelData.id) || itemDelegate.modelData.icon
                                }
                                return itemDelegate.modelData.icon
                            }
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                            cache: false
                            visible: itemDelegate.modelData.type !== "action" && (itemDelegate.modelData.icon || "") !== "" && status === Image.Ready
                        }

                        // Fallback icon when missing or failed
                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            visible: itemDelegate.modelData.type !== "action" && (!itemDelegate.modelData.icon || !appIconImg.visible)
                            color: ThemeService.withAlpha(ThemeService.surface, 0.4)
                            border.width: 0

                            Text {
                                anchors.centerIn: parent
                                text: (itemDelegate.modelData.name && itemDelegate.modelData.name.length > 0) ? itemDelegate.modelData.name.charAt(0).toUpperCase() : "A"
                                font.family: Fonts.uiFont
                                font.pixelSize: 14
                                font.bold: true
                                color: ThemeService.muted
                            }
                        }
                    }

                    // Middle Labels (Name + Relative Meta)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: itemDelegate.modelData.name || ""
                            font.family: pane.launcher.fontFamily
                            font.pixelSize: 14
                            font.weight: itemDelegate.isSelected ? Fonts.weightBold : Fonts.weightMedium
                            color: itemDelegate.isSelected ? ThemeService.bright_foreground : ThemeService.fg
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: itemDelegate.modelData.metaText || ""
                            font.family: pane.launcher.fontFamily
                            font.pixelSize: 12
                            color: ThemeService.muted
                            elide: Text.ElideRight
                        }
                    }
                }

                MouseArea {
                    id: itemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: {
                        if (listView.currentIndex !== itemDelegate.index) {
                            listView.currentIndex = itemDelegate.index
                        }
                    }
                    onClicked: {
                        listView.currentIndex = itemDelegate.index
                        pane.launcher.executeCurrentItem()
                    }
                }
            }
        }

        // Empty search results state
        Item {
            anchors.fill: parent
            visible: pane.launcher.filteredCount === 0 && searchInput.text.trim().length > 0

            Row {
                anchors.centerIn: parent
                spacing: 8

                MiraiIcon {
                    name: "search"
                    size: 16
                    color: ThemeService.muted
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "No matching applications"
                    font.family: pane.launcher.fontFamily
                    font.pixelSize: 13
                    color: ThemeService.muted
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // Bottom: Search Input Field
    Rectangle {
        id: searchContainer

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: 14
        }
        height: 56
        radius: 14

        color: ThemeService.blurEnabled ? ThemeService.withAlpha(ThemeService.bgDark, 0.95) : ThemeService.bgDark
        border.width: 0

        Item {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 12

            Text {
                anchors.left: parent.left
                anchors.right: clipToggleBtn.left
                anchors.rightMargin: 10
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                verticalAlignment: Text.AlignVCenter
                text: searchInput.text.startsWith(">") ? "Search action commands..." : "Search apps or type '> ' for commands..."
                font.family: pane.launcher.fontFamily
                font.pixelSize: 16
                color: ThemeService.muted
                visible: searchInput.text.length === 0
                elide: Text.ElideRight
            }

            TextInput {
                id: searchInput
                anchors.left: parent.left
                anchors.right: clipToggleBtn.left
                anchors.rightMargin: 10
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                verticalAlignment: TextInput.AlignVCenter
                font.family: pane.launcher.fontFamily
                font.pixelSize: 16
                color: ThemeService.fg
                selectionColor: ThemeService.selection
                selectedTextColor: ThemeService.bright_foreground
                clip: true
                focus: true

                onTextChanged: {
                    pane.launcher.filterItems()
                    listView.currentIndex = 0
                }

                Keys.onDownPressed: {
                    if (listView.count > 0) {
                        listView.currentIndex = (listView.currentIndex + 1) % listView.count
                        listView.positionViewAtIndex(listView.currentIndex, ListView.Contain)
                    }
                }

                Keys.onUpPressed: {
                    if (listView.count > 0) {
                        listView.currentIndex = (listView.currentIndex - 1 + listView.count) % listView.count
                        listView.positionViewAtIndex(listView.currentIndex, ListView.Contain)
                    }
                }

                Keys.onTabPressed: {
                    if (listView.count > 0) {
                        listView.currentIndex = (listView.currentIndex + 1) % listView.count
                        listView.positionViewAtIndex(listView.currentIndex, ListView.Contain)
                    }
                }

                Keys.onBacktabPressed: {
                    if (listView.count > 0) {
                        listView.currentIndex = (listView.currentIndex - 1 + listView.count) % listView.count
                        listView.positionViewAtIndex(listView.currentIndex, ListView.Contain)
                    }
                }

                Keys.onReturnPressed: pane.launcher.executeCurrentItem()
                Keys.onEnterPressed: pane.launcher.executeCurrentItem()
                Keys.onEscapePressed: pane.launcher.close()

                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_PageDown) {
                        if (listView.count > 0) {
                            listView.currentIndex = Math.min(listView.count - 1, listView.currentIndex + 5)
                            listView.positionViewAtIndex(listView.currentIndex, ListView.Contain)
                        }
                        event.accepted = true
                    } else if (event.key === Qt.Key_PageUp) {
                        if (listView.count > 0) {
                            listView.currentIndex = Math.max(0, listView.currentIndex - 5)
                            listView.positionViewAtIndex(listView.currentIndex, ListView.Contain)
                        }
                        event.accepted = true
                    }
                }
            }

            // Quick-access Clipboard Toggle Button
            Rectangle {
                id: clipToggleBtn
                anchors.right: shelfToggleBtn.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                width: clipToggleRow.implicitWidth + 18
                radius: 17
                color: ClipboardService.isOpen
                    ? ThemeService.accent
                    : (clipMouse.containsMouse ? ThemeService.withAlpha(ThemeService.surface, 0.45) : ThemeService.withAlpha(ThemeService.surface, 0.22))
                border.width: 0

                Behavior on color { ColorAnimation { duration: 150 } }

                Row {
                    id: clipToggleRow
                    anchors.centerIn: parent
                    spacing: 6

                    MiraiIcon {
                        name: "clipboard"
                        size: 13
                        color: ClipboardService.isOpen ? (ThemeService.accentForeground || ThemeService.bgDarker) : ThemeService.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Clipboard"
                        font.family: pane.launcher.fontFamily
                        font.pixelSize: 12
                        font.weight: ClipboardService.isOpen ? Fonts.weightBold : Fonts.weightMedium
                        color: ClipboardService.isOpen ? (ThemeService.accentForeground || ThemeService.bgDarker) : ThemeService.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: clipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        pane.launcher.switchToView("clipboard")
                    }
                }
            }

            // Quick-access Staging Shelf Toggle Button
            Rectangle {
                id: shelfToggleBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                width: shelfToggleRow.implicitWidth + 18
                radius: 17
                color: ShelfService.isOpen
                    ? ThemeService.accent
                    : (shelfMouse.containsMouse ? ThemeService.withAlpha(ThemeService.surface, 0.45) : ThemeService.withAlpha(ThemeService.surface, 0.22))
                border.width: 0

                Behavior on color { ColorAnimation { duration: 150 } }

                Row {
                    id: shelfToggleRow
                    anchors.centerIn: parent
                    spacing: 6

                    MiraiIcon {
                        name: "folder"
                        size: 14
                        color: ShelfService.isOpen ? (ThemeService.accentForeground || ThemeService.bgDarker) : ThemeService.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "Shelf"
                        font.family: pane.launcher.fontFamily
                        font.pixelSize: 12
                        font.weight: ShelfService.isOpen ? Fonts.weightBold : Fonts.weightMedium
                        color: ShelfService.isOpen ? (ThemeService.accentForeground || ThemeService.bgDarker) : ThemeService.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Live counter badge
                    Rectangle {
                        visible: ShelfService.count > 0
                        width: Math.max(18, shelfBadgeText.implicitWidth + 8)
                        height: 18
                        radius: 9
                        color: ShelfService.isOpen ? (ThemeService.accentForeground || ThemeService.bgDarker) : ThemeService.accent
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            id: shelfBadgeText
                            anchors.centerIn: parent
                            text: String(ShelfService.count)
                            font.family: pane.launcher.fontFamily
                            font.pixelSize: 10
                            font.weight: Fonts.weightBold
                            color: ShelfService.isOpen ? ThemeService.accent : (ThemeService.accentForeground || ThemeService.bgDarker)
                        }
                    }
                }

                MouseArea {
                    id: shelfMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        pane.launcher.switchToView("shelf")
                    }
                }
            }
        }
    }
}
