import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import "../../../theme"
import "../../../components"
import "../../../services"

Item {
    id: root

    readonly property string fontFamily: Fonts.uiFont
    property bool isDraggingItem: false
    property int activeDragIndex: -1

    // Drag Badge Preview State (for Wayland cursor drag icon snapshot)
    property string dragBadgeImageSource: ""
    property string badgeThumb: ""
    property bool badgeIsImage: false
    property string badgeIconName: "folder"
    property int badgeCount: 1

    property string filterText: ""
    readonly property bool isSearching: filterText.trim().length > 0

    function _resolveShelfIcon(iconName, fallbackName) {
        const name = iconName && iconName.length > 0 ? iconName : (fallbackName || "text-x-generic");
        const resolved = IconService.resolve(name);
        if (resolved.length > 0) return resolved;
        if (fallbackName && fallbackName.length > 0) {
            const fallbackResolved = IconService.resolve(fallbackName);
            if (fallbackResolved.length > 0) return fallbackResolved;
        }
        return "";
    }

    focus: true
    Keys.onPressed: function(event) {
        if ((event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) || event.matches(StandardKey.Paste)) {
            if (ClipboardService && ClipboardService.items && ClipboardService.items.count > 0) {
                var first = ClipboardService.items.get(0)
                if (first && first.text) {
                    var lines = first.text.split(/[\r\n]+/)
                    var candidateUrls = []
                    for (var i = 0; i < lines.length; i++) {
                        var l = lines[i].trim()
                        if (l.length > 0 && (l.startsWith("file://") || l.startsWith("/") || l.startsWith("~"))) {
                            candidateUrls.push(l)
                        }
                    }
                    if (candidateUrls.length > 0) {
                        ShelfService.addUrls(candidateUrls)
                        event.accepted = true
                    }
                }
            }
        }
    }

    readonly property var filteredIndices: {
        var res = []
        if (!ShelfService.items) return res
        var count = ShelfService.items.count
        var q = root.filterText.trim().toLowerCase()
        for (var i = 0; i < count; i++) {
            var item = ShelfService.items.get(i)
            if (!item) continue
            var name = (item.fileName || "").toLowerCase()
            var path = (item.filePath || "").toLowerCase()
            if (!q || name.indexOf(q) !== -1 || path.indexOf(q) !== -1) {
                res.push(i)
            }
        }
        return res
    }

    readonly property int filteredCount: filteredIndices ? filteredIndices.length : 0

    function focusSearch() {
        if (searchInput) {
            searchInput.text = ""
            root.filterText = ""
            searchInput.forceActiveFocus()
        }
    }

    function getDragUris(index) {
        if (index < 0 || !ShelfService.items || index >= ShelfService.items.count) return []
        var item = ShelfService.items.get(index)
        if (!item) return []
        if (item.selected && ShelfService.selectedCount > 1) {
            return ShelfService.getSelectedUris()
        }
        return [item.filePath]
    }

    function updateDragBadge(index) {
        if (index < 0 || !ShelfService.items || index >= ShelfService.items.count) return
        var item = ShelfService.items.get(index)
        if (!item) return

        var isSel = !!item.selected
        var count = (isSel && ShelfService.selectedCount > 1) ? ShelfService.selectedCount : 1

        root.badgeThumb = item.isImage ? item.filePath : ""
        root.badgeIsImage = item.isImage
        root.badgeIconName = item.iconName || "folder"
        root.badgeCount = count

        Qt.callLater(function() {
            if (dragBadgeProxy && dragBadgeProxy.Window && dragBadgeProxy.Window.window) {
                dragBadgeProxy.grabToImage(function(result) {
                    if (result && result.url) {
                        root.dragBadgeImageSource = result.url
                    }
                }, Qt.size(dragBadgeProxy.width, dragBadgeProxy.height))
            }
        })
    }

    function onItemDragStarted(index) {
        if (index < 0 || !ShelfService.items || index >= ShelfService.items.count) return
        var item = ShelfService.items.get(index)
        if (!item) return

        if (!item.selected) {
            ShelfService.clearSelection()
            ShelfService.setSelected(index, true)
        }

        root.activeDragIndex = index
        root.isDraggingItem = true
        root.updateDragBadge(index)
    }

    function onItemDragEnded(index) {
        root.isDraggingItem = false
        root.activeDragIndex = -1
    }

    onVisibleChanged: {
        if (!visible) {
            root.isDraggingItem = false
            root.activeDragIndex = -1
        }
    }

    Component.onCompleted: {
        Qt.callLater(function() {
            if (dragBadgeProxy && dragBadgeProxy.Window && dragBadgeProxy.Window.window) {
                dragBadgeProxy.grabToImage(function(result) {
                    if (result && result.url) {
                        root.dragBadgeImageSource = result.url
                    }
                }, Qt.size(dragBadgeProxy.width, dragBadgeProxy.height))
            }
        })
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Offscreen visual drag badge component for grabToImage snapshot
    // ─────────────────────────────────────────────────────────────────────────
    Item {
        id: dragBadgeProxy
        x: -400
        y: -400
        width: 80
        height: 80
        visible: true
        layer.enabled: true

        // Background stack card 2 (for 3+ files)
        Rectangle {
            visible: root.badgeCount >= 3
            anchors.centerIn: parent
            width: 60
            height: 60
            radius: 10
            color: ThemeService.withAlpha(ThemeService.bgDarker, 0.90)
            border.width: 0
            transform: [
                Translate { x: -6; y: -6 },
                Rotation { angle: -6; origin.x: 30; origin.y: 30 }
            ]
        }

        // Background stack card 1 (for 2+ files)
        Rectangle {
            visible: root.badgeCount >= 2
            anchors.centerIn: parent
            width: 62
            height: 62
            radius: 10
            color: ThemeService.blurEnabled ? ThemeService.withAlpha(ThemeService.bgDark, 0.95) : ThemeService.bgDark
            border.width: 0
            transform: [
                Translate { x: 4; y: -4 },
                Rotation { angle: 5; origin.x: 31; origin.y: 31 }
            ]
        }

        // Main Front Card
        Rectangle {
            anchors.centerIn: parent
            width: 64
            height: 64
            radius: 12
            color: ThemeService.bgDarker
            border.width: 0
            clip: true

            Rectangle {
                id: badgeMask
                anchors.fill: parent
                radius: 10
                color: "black"
                layer.enabled: true
                visible: false
            }

            Image {
                visible: root.badgeIsImage && root.badgeThumb !== ""
                anchors.fill: parent
                source: root.badgeIsImage ? root.badgeThumb : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: false
                smooth: true
                mipmap: true
                sourceSize: Qt.size(128, 128)
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: badgeMask
                }
            }

            Rectangle {
                visible: !root.badgeIsImage || root.badgeThumb === ""
                anchors.fill: parent
                radius: 10
                color: Qt.rgba(1, 1, 1, 0.04)

                Image {
                    id: badgeImg
                    anchors.centerIn: parent
                    source: root._resolveShelfIcon(root.badgeIconName || "folder", "text-x-generic")
                    sourceSize: Qt.size(32, 32)
                    width: 16
                    height: 16
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    visible: status === Image.Ready
                }

                MiraiIcon {
                    visible: badgeImg.status !== Image.Ready
                    anchors.centerIn: parent
                    glyph: Icons.folder
                    size: 14
                    color: ThemeService.accent
                }
            }
        }

        // Badge Count Pill (+N)
        Rectangle {
            visible: root.badgeCount > 1
            anchors {
                top: parent.top
                right: parent.right
                topMargin: 2
                rightMargin: 2
            }
            width: Math.max(22, badgeCountText.implicitWidth + 8)
            height: 20
            radius: 10
            color: ThemeService.accent
            border.width: 0

            Text {
                id: badgeCountText
                anchors.centerIn: parent
                text: "+" + root.badgeCount
                font.family: root.fontFamily
                font.pixelSize: 10
                font.weight: Fonts.weightBold
                color: ThemeService.accentForeground || ThemeService.bgDarker
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Inbound DropArea
    // ─────────────────────────────────────────────────────────────────────────
    DropArea {
        id: dropArea
        anchors.fill: parent

        onEntered: function(drag) {
            if (root.isDraggingItem) return
            drag.acceptProposedAction()
        }

        onPositionChanged: function(drag) {
            if (root.isDraggingItem) return
            drag.acceptProposedAction()
        }

        onDropped: function(drop) {
            var urls = []
            if (drop.urls && drop.urls.length > 0) {
                for (var i = 0; i < drop.urls.length; i++) {
                    var u = drop.urls[i]
                    urls.push((u && u.toString) ? u.toString() : String(u))
                }
            }
            if (urls.length === 0) {
                var raw = ""
                if (typeof drop.getDataAsString === "function") {
                    raw = drop.getDataAsString("text/uri-list") || drop.getDataAsString("text/plain") || ""
                }
                if (!raw && typeof drop.getText === "function") {
                    raw = drop.getText("text/uri-list") || ""
                }
                if (!raw && drop.text) {
                    raw = drop.text
                }
                if (raw) {
                    var lines = raw.split(/[\r\n]+/)
                    for (var j = 0; j < lines.length; j++) {
                        var l = lines[j].trim()
                        if (l.length > 0 && !l.startsWith("#")) urls.push(l)
                    }
                }
            }
            if (urls.length > 0) {
                ShelfService.addUrls(urls)
                drop.acceptProposedAction()
            }
        }
    }

    readonly property bool hasSelection: ShelfService.selectedCount > 0

    // ─────────────────────────────────────────────────────────────────────────
    // Consolidated Single Top Header
    // ─────────────────────────────────────────────────────────────────────────
    RowLayout {
        id: shelfHeader
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: 2
            leftMargin: 4
            rightMargin: 4
        }
        height: 28
        spacing: 8

        // Left Side: Title & Dynamic Count / Selection Pill
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            Text {
                text: "Shelf"
                font.family: root.fontFamily
                font.pixelSize: 13
                font.weight: Fonts.weightBold
                color: ThemeService.fg
                anchors.verticalCenter: parent.verticalCenter
            }

            // Idle State: Compact item count badge pill
            Rectangle {
                visible: !root.hasSelection && (ShelfService.count > 0)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(22, countText.implicitWidth + 10)
                height: 20
                radius: 10
                color: ThemeService.withAlpha(ThemeService.surface, 0.40)

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: String(ShelfService.count)
                    font.family: root.fontFamily
                    font.pixelSize: 10
                    font.weight: Fonts.weightBold
                    color: ThemeService.muted
                }
            }

            // Selection State: Accent pill badge "3 / 4 selected"
            Rectangle {
                visible: root.hasSelection
                anchors.verticalCenter: parent.verticalCenter
                width: selCountRow.implicitWidth + 14
                height: 22
                radius: 11
                color: ThemeService.withAlpha(ThemeService.accent, 0.22)
                border.color: ThemeService.withAlpha(ThemeService.accent, 0.50)
                border.width: 1

                Row {
                    id: selCountRow
                    anchors.centerIn: parent
                    spacing: 5

                    MiraiIcon {
                        name: "check"
                        size: 10
                        color: ThemeService.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: ShelfService.selectedCount + " / " + ShelfService.count + " selected"
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.weight: Fonts.weightBold
                        color: ThemeService.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Right Side: Action Pills (Only visible when items exist)
        Row {
            visible: ShelfService.count > 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            // Dynamic Selection Toggle: "Select All" vs "Deselect"
            Rectangle {
                readonly property bool allSelected: ShelfService.count > 0 && ShelfService.selectedCount === ShelfService.count
                width: toggleSelRow.implicitWidth + 16
                height: 24
                radius: 12
                color: toggleSelMouse.containsMouse
                    ? (allSelected ? ThemeService.withAlpha(ThemeService.surface, 0.45) : ThemeService.withAlpha(ThemeService.accent, 0.28))
                    : ThemeService.withAlpha(ThemeService.surface, 0.25)
                border.width: 0

                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    id: toggleSelRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: parent.parent.allSelected ? "Deselect" : "Select All"
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        font.weight: Fonts.weightMedium
                        color: toggleSelMouse.containsMouse
                            ? (parent.parent.allSelected ? ThemeService.bright_foreground : ThemeService.accent)
                            : ThemeService.muted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: toggleSelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (parent.allSelected) {
                            ShelfService.clearSelection()
                        } else {
                            ShelfService.selectAll()
                        }
                    }
                }
            }

            // Destructive Action: "Remove (N)" when items selected, or "Clear" when idle
            Rectangle {
                width: destrRow.implicitWidth + 16
                height: 24
                radius: 12
                color: destrMouse.containsMouse
                    ? ThemeService.withAlpha(ThemeService.danger, 0.35)
                    : (root.hasSelection ? ThemeService.withAlpha(ThemeService.danger, 0.20) : ThemeService.withAlpha(ThemeService.surface, 0.25))
                border.width: 0

                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    id: destrRow
                    anchors.centerIn: parent
                    spacing: 4

                    MiraiIcon {
                        name: "close"
                        size: 10
                        color: destrMouse.containsMouse || root.hasSelection ? ThemeService.danger : ThemeService.muted
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.hasSelection
                            ? ("Remove (" + ShelfService.selectedCount + ")")
                            : "Clear"
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        font.weight: root.hasSelection ? Fonts.weightBold : Fonts.weightMedium
                        color: destrMouse.containsMouse || root.hasSelection ? ThemeService.danger : ThemeService.muted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: destrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.hasSelection) {
                            ShelfService.removeSelected()
                        } else {
                            ShelfService.clear()
                        }
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Main Staged Files List
    // ─────────────────────────────────────────────────────────────────────────
    ListView {
        id: shelfListView
        anchors {
            top: shelfHeader.bottom
            bottom: searchContainer.top
            left: parent.left
            right: parent.right
            topMargin: 6
            bottomMargin: 6
            leftMargin: 4
            rightMargin: 4
        }
        clip: true
        spacing: 6
        model: root.filteredIndices

        delegate: Item {
            id: delegateRoot
            required property int modelData
            required property int index

            readonly property int realIndex: delegateRoot.modelData
            readonly property var itemData: ShelfService.items ? ShelfService.items.get(realIndex) : null
            readonly property bool isSelected: !!(itemData && itemData.selected)

            width: ListView.view.width
            height: 56

            Item {
                id: dragSensor
                x: 0; y: 0; width: 1; height: 1; visible: false
                Drag.active: dragArea.drag.active
                Drag.source: delegateRoot
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction
                Drag.mimeData: ({
                    "text/uri-list": root.getDragUris(delegateRoot.realIndex).join("\r\n") + "\r\n"
                })
                Drag.hotSpot: Qt.point(dragBadgeProxy.width / 2, dragBadgeProxy.height / 2)
                Drag.imageSource: root.dragBadgeImageSource
            }

            Rectangle {
                id: card
                anchors.fill: parent
                radius: Appearance.launcherItemRadius

                opacity: (root.isDraggingItem && (delegateRoot.isSelected || root.activeDragIndex === delegateRoot.realIndex))
                    ? 0.50
                    : 1.0

                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                color: delegateRoot.isSelected
                    ? (dragArea.containsMouse ? ThemeService.withAlpha(ThemeService.accent, 0.22) : ThemeService.withAlpha(ThemeService.accent, 0.14))
                    : (dragArea.containsMouse ? ThemeService.withAlpha(ThemeService.surface, 0.35) : ThemeService.withAlpha(ThemeService.bgDark, 0.85))

                border.width: 0

                Behavior on color { ColorAnimation { duration: 140 } }

                // Soft left accent pill indicator on selection
                Rectangle {
                    id: leftAccentPill
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 3
                    }
                    width: 3
                    height: delegateRoot.isSelected ? 22 : 0
                    radius: 1.5
                    color: ThemeService.accent
                    visible: height > 0
                    opacity: delegateRoot.isSelected ? 1.0 : 0.0

                    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: dragArea.drag.active ? Qt.ClosedHandCursor : (dragArea.containsMouse ? Qt.OpenHandCursor : Qt.ArrowCursor)
                    drag.target: dragSensor
                    drag.axis: Drag.XAndYAxis

                    readonly property bool isDragging: drag.active
                    onIsDraggingChanged: {
                        if (isDragging) {
                            root.onItemDragStarted(delegateRoot.realIndex)
                        } else {
                            root.onItemDragEnded(delegateRoot.realIndex)
                        }
                    }

                    onPressed: function(mouse) {
                        root.updateDragBadge(delegateRoot.realIndex)
                    }

                    onClicked: function(mouse) {
                        ShelfService.toggleSelection(delegateRoot.realIndex, mouse.modifiers)
                    }

                    onReleased: {
                        dragSensor.x = 0; dragSensor.y = 0
                        root.isDraggingItem = false
                        root.activeDragIndex = -1
                    }

                    onCanceled: {
                        dragSensor.x = 0; dragSensor.y = 0
                        root.isDraggingItem = false
                        root.activeDragIndex = -1
                    }
                }

                readonly property bool showCheckbox: delegateRoot.isSelected || root.hasSelection || dragArea.containsMouse || selMouse.containsMouse

                Item {
                    id: selIndicatorBox
                    z: 20
                    anchors {
                        left: parent.left
                        top: parent.top
                        bottom: parent.bottom
                        leftMargin: 8
                    }
                    width: card.showCheckbox ? 24 : 0
                    opacity: card.showCheckbox ? 1.0 : 0.0
                    visible: width > 0

                    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: selIndicator
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 9
                        color: delegateRoot.isSelected
                            ? ThemeService.accent
                            : (selMouse.containsMouse ? ThemeService.withAlpha(ThemeService.surface, 0.40) : "transparent")
                        border.color: delegateRoot.isSelected
                            ? ThemeService.accent
                            : (selMouse.containsMouse ? ThemeService.withAlpha(ThemeService.border, 0.80) : ThemeService.withAlpha(ThemeService.border, 0.55))
                        border.width: delegateRoot.isSelected ? 0 : 1.5

                        scale: selMouse.pressed ? 0.88 : (selMouse.containsMouse ? 1.10 : 1.0)

                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }

                        MiraiIcon {
                            anchors.centerIn: parent
                            visible: delegateRoot.isSelected
                            name: "check"
                            size: 10
                            color: ThemeService.accentForeground || ThemeService.bgDarker
                        }
                    }

                    MouseArea {
                        id: selMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        onPressed: function(mouse) { mouse.accepted = true }
                        onClicked: function(mouse) {
                            mouse.accepted = true
                            ShelfService.toggleItem(delegateRoot.realIndex)
                        }
                    }
                }

                // Card Content: Icon, Filename, Path & Remove Button
                RowLayout {
                    id: contentRow
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                        rightMargin: 8
                        topMargin: 5
                        bottomMargin: 5
                    }
                    anchors.leftMargin: card.showCheckbox ? 38 : 12
                    spacing: 12

                    Behavior on anchors.leftMargin { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    // Native File Manager Icon or Thumbnail Container (38x38)
                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        Layout.alignment: Qt.AlignVCenter
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 0

                        Rectangle {
                            id: thumbMask
                            anchors.fill: parent
                            radius: 8
                            color: "black"
                            layer.enabled: true
                            visible: false
                        }

                        // Image Thumbnail (when item is an image)
                        Image {
                            id: thumbImg
                            visible: (delegateRoot.itemData ? delegateRoot.itemData.isImage : false) && status === Image.Ready
                            anchors.fill: parent
                            source: (delegateRoot.itemData && delegateRoot.itemData.isImage) ? delegateRoot.itemData.filePath : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            mipmap: true
                            sourceSize: Qt.size(96, 96)
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: thumbMask
                            }
                        }

                        // Native XDG MIME-type icon (matching Nautilus / GNOME)
                        Image {
                            id: mimeIconImg
                            visible: (!delegateRoot.itemData || !delegateRoot.itemData.isImage || thumbImg.status !== Image.Ready) && status === Image.Ready
                            anchors.centerIn: parent
                            source: root._resolveShelfIcon((delegateRoot.itemData && delegateRoot.itemData.iconName) ? delegateRoot.itemData.iconName : "text-x-generic", "text-x-generic")
                            sourceSize: Qt.size(64, 64)
                            width: 26
                            height: 26
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                            cache: true
                        }

                        // Robust fallback glyph when icon failed to load or is not ready
                        MiraiIcon {
                            id: fallbackIconText
                            visible: (!delegateRoot.itemData || !delegateRoot.itemData.isImage || thumbImg.status !== Image.Ready) && mimeIconImg.status !== Image.Ready
                            anchors.centerIn: parent
                            glyph: {
                                var cat = delegateRoot.itemData ? delegateRoot.itemData.fileCategory : "document"
                                if (cat === "image") return Icons.wallpaper
                                if (cat === "video") return Icons.movie
                                if (cat === "audio") return Icons.music
                                if (cat === "archive") return Icons.archive
                                if (cat === "code") return Icons.terminal
                                if (cat === "folder") return Icons.folder
                                return Icons.document
                            }
                            size: 18
                            color: ThemeService.accent
                        }
                    }

                    // Filename & Path
                    Column {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: delegateRoot.itemData ? (delegateRoot.itemData.fileName || "") : ""
                            font.family: root.fontFamily
                            font.pixelSize: 13
                            font.weight: Fonts.weightMedium
                            color: ThemeService.bright_foreground
                            elide: Text.ElideMiddle
                        }

                        Text {
                            width: parent.width
                            text: {
                                var p = (delegateRoot.itemData && delegateRoot.itemData.filePath) ? delegateRoot.itemData.filePath.replace(/^file:\/\//, "") : ""
                                var parts = p.split("/")
                                return parts.length > 2 ? (".../" + parts.slice(-2).join("/")) : p
                            }
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            color: ThemeService.withAlpha(ThemeService.fg, 0.60)
                            elide: Text.ElideMiddle
                        }
                    }

                    // Progressive Disclosure: Remove button (✕)
                    Rectangle {
                        z: 20
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        Layout.alignment: Qt.AlignVCenter
                        radius: 14
                        color: removeMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.22) : "transparent"

                        opacity: (dragArea.containsMouse || removeMouse.containsMouse) ? 1.0 : 0.0
                        visible: opacity > 0

                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 120 } }

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "close"
                            size: 10
                            color: removeMouse.containsMouse ? ThemeService.danger : ThemeService.muted
                        }

                        MouseArea {
                            id: removeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true
                            onClicked: function(mouse) {
                                mouse.accepted = true
                                ShelfService.removeAt(delegateRoot.realIndex)
                            }
                        }
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Bottom: Search Input Field
    // ─────────────────────────────────────────────────────────────────────────
    Rectangle {
        id: searchContainer
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 4
            rightMargin: 4
            bottomMargin: 4
        }
        height: 52
        radius: 14
        color: ThemeService.blurEnabled ? ThemeService.withAlpha(ThemeService.bgDark, 0.95) : ThemeService.bgDark
        border.width: 0

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 14
            spacing: 12

            MiraiIcon {
                name: "search"
                size: 18
                color: ThemeService.muted
                Layout.alignment: Qt.AlignVCenter
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Filter staged files..."
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    color: ThemeService.muted
                    visible: searchInput.text.length === 0
                    elide: Text.ElideRight
                }

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    color: ThemeService.fg
                    selectionColor: ThemeService.selection
                    selectedTextColor: ThemeService.bright_foreground
                    clip: true
                    focus: true

                    onTextChanged: {
                        root.filterText = text
                    }

                    Keys.onEscapePressed: {
                        if (text.length > 0) {
                            text = ""
                            root.filterText = ""
                        } else {
                            ShelfService.close()
                        }
                    }
                }
            }

            // Clear search query button (✕)
            Rectangle {
                visible: searchInput.text.length > 0
                Layout.alignment: Qt.AlignVCenter
                width: 22
                height: 22
                radius: 11
                color: clearQueryMouse.containsMouse
                    ? ThemeService.withAlpha(ThemeService.surface, 0.45)
                    : ThemeService.withAlpha(ThemeService.surface, 0.25)

                MiraiIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 10
                    color: ThemeService.muted
                }

                MouseArea {
                    id: clearQueryMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        searchInput.text = ""
                        root.filterText = ""
                        searchInput.forceActiveFocus()
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Empty State Placeholder
    // ─────────────────────────────────────────────────────────────────────────
    Column {
        anchors.centerIn: parent
        spacing: 12
        visible: (root.filteredCount === 0) && (!dropArea.containsDrag || root.isDraggingItem)

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 60
            height: 60
            radius: 30
            color: ThemeService.withAlpha(ThemeService.surface, 0.32)
            border.width: 0

            Image {
                id: emptyIconImg
                anchors.centerIn: parent
                source: root._resolveShelfIcon("folder", "text-x-generic")
                sourceSize: Qt.size(64, 64)
                width: 32
                height: 32
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                visible: status === Image.Ready
            }

            MiraiIcon {
                visible: emptyIconImg.status !== Image.Ready
                anchors.centerIn: parent
                glyph: Icons.folder
                size: 28
                color: ThemeService.accent
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.isSearching ? "No matching files found" : "Drop files here to stage"
            font.family: root.fontFamily
            font.pixelSize: 11
            color: ThemeService.muted
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Drop Banner Overlay
    // ─────────────────────────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: dropArea.containsDrag && !root.isDraggingItem
        radius: Appearance.launcherRadius
        color: ThemeService.withAlpha(ThemeService.accent, 0.12)
        border.width: 0
        z: 30

        Rectangle {
            anchors.centerIn: parent
            width: dropBannerCol.implicitWidth + 36
            height: dropBannerCol.implicitHeight + 24
            radius: 16
            color: ThemeService.withAlpha(ThemeService.bgDarker, 0.94)
            border.width: 0

            Column {
                id: dropBannerCol
                anchors.centerIn: parent
                spacing: 8

                Image {
                    id: dropBannerIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: root._resolveShelfIcon("folder", "text-x-generic")
                    sourceSize: Qt.size(64, 64)
                    width: 36
                    height: 36
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    visible: status === Image.Ready
                }

                MiraiIcon {
                    visible: dropBannerIcon.status !== Image.Ready
                    anchors.horizontalCenter: parent.horizontalCenter
                    glyph: Icons.folder
                    size: 32
                    color: ThemeService.accent
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Release to stage files"
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    font.weight: Fonts.weightBold
                    color: ThemeService.bright_foreground
                }
            }
        }
    }
}
