import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../../theme"
import "../../services"
import "../../components"
import "components"
import "SettingsRegistry.js" as Registry

Scope {
    id: root

    property bool isOpen: false
    property string activeRoute: "appearance"
    readonly property string activePage: activeRoute.split("/")[0]
    property string searchQuery: ""
    property string highlight: ""
    property var positions: ({})
    property var results: Registry.results(searchQuery)
    property var _history: ["appearance"]
    property int _historyIndex: 0
    readonly property bool canGoBack: _historyIndex > 0
    readonly property bool canGoForward: _historyIndex < (_history.length - 1)

    function focusWindow() {
        if (Hyprland.usingLua) {
            Hyprland.dispatch("hl.dsp.focus({ window = \"title:^Mirai Settings$\" })");
        } else {
            Hyprland.dispatch("focuswindow title:^Mirai Settings$");
        }
    }

    function navigateTo(route) {
        if (!route || route === root.activeRoute) return;
        var nextHist = root._history.slice(0, root._historyIndex + 1);
        nextHist.push(route);
        root._history = nextHist;
        root._historyIndex = nextHist.length - 1;
        root.activeRoute = route;
    }

    function goBack() {
        if (!root.canGoBack) return;
        root._historyIndex -= 1;
        root.activeRoute = root._history[root._historyIndex];
    }

    function goForward() {
        if (!root.canGoForward) return;
        root._historyIndex += 1;
        root.activeRoute = root._history[root._historyIndex];
    }

    function open() {
        if (root.isOpen) {
            root.focusWindow();
            return;
        }
        root.isOpen = true;
    }

    function close() {
        root.isOpen = false;
    }

    function toggle() {
        if (root.isOpen) {
            root.close();
        } else {
            root.open();
        }
    }

    function openPage(pageName) {
        if (!pageName) return;
        var p = String(pageName).toLowerCase().trim();
        const route = ({keybinds:"shortcuts", theme:"appearance/theme", wallpaper:"appearance/wallpaper"})[p] || p
        if (Registry.lookup(route)) root.navigateTo(route)
        root.open();
    }

    LazyLoader {
        id: windowLoader
        active: root.isOpen

        FloatingWindow {
            id: win
            title: "Mirai Settings"
            implicitWidth: Fonts.scale(940)
            implicitHeight: Fonts.scale(660)
            minimumSize: Qt.size(720, 480)
            color: ThemeService.withAlpha(ThemeService.bgDarker, Appearance.elevatedOpacity)
            visible: true

            onVisibleChanged: {
                if (!visible) {
                    root.isOpen = false;
                }
            }

            onClosed: {
                root.isOpen = false;
            }

            Item {
                id: windowContent
                function choose(entry) {
                    if (!entry) return
                    root.highlight = entry.keyword || ""
                    root.navigateTo(entry.id)
                    if (root.highlight) reveal.restart()
                }
                Timer {
                    id: reveal
                    interval: 100
                    function find(item) {
                        if (!item || !item.visible) return null
                        if (item.highlighted === true) return item
                        for (const child of item.children) {
                            const result = find(child)
                            if (result) return result
                        }
                        return null
                    }
                    onTriggered: {
                        const row = find(pageLoader.item)
                        if (row) pageScrollView.restore(row.mapToItem(pageLoader.item, 0, 0).y - 16)
                    }
                }


                Shortcut {
                    sequence: "Ctrl+F"
                    onActivated: { filterInput.forceActiveFocus(); filterInput.selectAll() }
                }
                anchors.fill: parent
                focus: true

                Rectangle {
                    anchors.fill: parent
                    z: -1
                    color: ThemeService.withAlpha(ThemeService.bgDarker, Appearance.elevatedOpacity)
                }

                Shortcut {
                    enabled: root.isOpen
                    sequence: "Alt+Left"
                    onActivated: root.goBack()
                }

                Shortcut {
                    enabled: root.isOpen
                    sequence: "Alt+Right"
                    onActivated: root.goForward()
                }

                Keys.onEscapePressed: event => {
                    if (root.searchQuery.length > 0 || filterInput.activeFocus) {
                        root.searchQuery = "";
                        if (filterInput.text !== "") {
                            filterInput.text = "";
                        }
                        windowContent.forceActiveFocus();
                        event.accepted = true;
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 0

                    // =========================================================
                    // Left Navigation Sidebar
                    // =========================================================
                    Rectangle {
                        Layout.preferredWidth: Math.min(Fonts.scale(224), win.width * 0.31)
                        Layout.fillHeight: true
                        color: "transparent"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            // Search Input
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Fonts.scale(38)
                                radius: 10
                                color: ThemeService.bg
                                border.color: filterInput.activeFocus
                                    ? ThemeService.accent
                                    : ThemeService.withAlpha(ThemeService.border, 0.45)
                                border.width: 1

                                Behavior on border.color {
                                    ColorAnimation { duration: Motion.short3 }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    MiraiIcon {
                                        name: "search"
                                        size: Fonts.scale(17)
                                        color: filterInput.activeFocus ? ThemeService.accent : ThemeService.fgMuted
                                    }

                                    TextInput {
                                        id: filterInput
                                        Layout.fillWidth: true
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeDefault
                                        color: ThemeService.fgBright
                                        clip: true
                                        text: root.searchQuery
                                        onTextChanged: { root.highlight = ""; root.searchQuery = text }
                                        onAccepted: windowContent.choose(root.results[0])

                                        Connections {
                                            target: root
                                            function onSearchQueryChanged() {
                                                if (filterInput.text !== root.searchQuery) {
                                                    filterInput.text = root.searchQuery;
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Search Settings"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeDefault
                                            color: ThemeService.fgMuted
                                            visible: filterInput.text.length === 0
                                        }
                                    }
                                }
                            }

                            // Navigation Categories
                            ScrollView {
                                id: navScrollView
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                contentWidth: availableWidth
                                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                                ScrollBar.vertical.policy: ScrollBar.AsNeeded

                                ColumnLayout {
                                    id: navCol
                                    width: navScrollView.availableWidth
                                    spacing: 4

                                    Repeater {
                                        model: root.results
                                        delegate: ColumnLayout {
                                            id: navEntry
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Text {
                                                visible: !root.searchQuery.trim() && !!navEntry.modelData.group
                                                Layout.topMargin: 10
                                                Layout.leftMargin: 12
                                                text: navEntry.modelData.group || ""
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeSm
                                                font.weight: Fonts.weightSemiBold
                                                color: ThemeService.fgMuted
                                            }
                                            SettingsNavItem {
                                                Layout.fillWidth: true
                                                entry: navEntry.modelData
                                                selected: root.activeRoute === entry.id && (entry.keyword || "") === root.highlight
                                                onActivated: windowContent.choose(entry)
                                            }
                                        }
                                    }

                                    Text {
                                        visible: root.results.length === 0
                                        Layout.fillWidth: true
                                        Layout.topMargin: 18
                                        text: "No matching settings"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeSm
                                        color: ThemeService.fgMuted
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                }
                            }
                            SettingsNavItem {
                                Layout.fillWidth: true
                                entry: Registry.lookup("about")
                                visible: !root.searchQuery.trim()
                                selected: root.activeRoute === "about"
                                badge: UpdateService.available
                                onActivated: windowContent.choose(entry)
                            }
                        }
                    }

                    // Subtle Vertical Separator Hairline
                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: ThemeService.withAlpha(ThemeService.border, 0.25)
                    }

                    // =========================================================
                    // Right Content Area
                    // =========================================================
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Minimal Navigation Strip (Back / Forward + Drag Handle)
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Fonts.scale(54)

                                MouseArea {
                                    id: headerDragArea
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton
                                    property point _pressPos: Qt.point(0, 0)
                                    property bool _dragStarted: false

                                    onPressed: mouse => {
                                        _pressPos = Qt.point(mouse.x, mouse.y);
                                        _dragStarted = false;
                                    }
                                    onPositionChanged: mouse => {
                                        if (pressed && !_dragStarted && (Math.abs(mouse.x - _pressPos.x) > 3 || Math.abs(mouse.y - _pressPos.y) > 3)) {
                                            _dragStarted = true;
                                            win.startSystemMove();
                                        }
                                    }
                                }

                                RowLayout {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 22
                                    spacing: 6

                                    // Back Button
                                    Rectangle {
                                        Layout.preferredWidth: Fonts.scale(34)
                                        Layout.preferredHeight: Fonts.scale(30)
                                        radius: 9
                                        color: (root.canGoBack && backMouse.containsMouse)
                                            ? ThemeService.surface
                                            : ThemeService.withAlpha(ThemeService.bg, root.canGoBack ? 1.0 : 0.55)
                                        border.color: ThemeService.withAlpha(ThemeService.border, root.canGoBack ? 0.45 : 0.22)
                                        border.width: 1

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "arrowLeft"
                                            size: Fonts.scale(17)
                                            color: root.canGoBack ? ThemeService.fgBright : ThemeService.withAlpha(ThemeService.fgMuted, 0.35)
                                        }

                                        MouseArea {
                                            id: backMouse
                                            anchors.fill: parent
                                            enabled: root.canGoBack
                                            hoverEnabled: true
                                            cursorShape: root.canGoBack ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: root.goBack()
                                        }
                                    }

                                    // Forward Button
                                    Rectangle {
                                        Layout.preferredWidth: Fonts.scale(34)
                                        Layout.preferredHeight: Fonts.scale(30)
                                        radius: 9
                                        color: (root.canGoForward && fwdMouse.containsMouse)
                                            ? ThemeService.surface
                                            : ThemeService.withAlpha(ThemeService.bg, root.canGoForward ? 1.0 : 0.55)
                                        border.color: ThemeService.withAlpha(ThemeService.border, root.canGoForward ? 0.45 : 0.22)
                                        border.width: 1

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "arrowRight"
                                            size: Fonts.scale(17)
                                            color: root.canGoForward ? ThemeService.fgBright : ThemeService.withAlpha(ThemeService.fgMuted, 0.35)
                                        }

                                        MouseArea {
                                            id: fwdMouse
                                            anchors.fill: parent
                                            enabled: root.canGoForward
                                            hoverEnabled: true
                                            cursorShape: root.canGoForward ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: root.goForward()
                                        }
                                    }
                                }
                            }

                            // Scrollable Page Content Pane
                            ScrollView {
                                id: pageScrollView
                                function restore(y) {
                                    contentItem.contentY = Math.max(0, Math.min(y, contentItem.contentHeight - height))
                                }
                                Connections {
                                    target: pageScrollView.contentItem
                                    function onContentYChanged() {
                                        if (pageScrollView.contentItem.moving)
                                            root.positions[root.activeRoute] = pageScrollView.contentItem.contentY
                                    }
                                }
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                contentWidth: availableWidth
                                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                                ScrollBar.vertical.policy: ScrollBar.AsNeeded

                                Connections {
                                    target: root
                                    function onActiveRouteChanged() {
                                        let flick = pageScrollView.contentItem as Flickable;
                                        if (flick) {
                                            flick.contentY = 0;
                                        }
                                        pageFadeAnim.restart();
                                    }
                                }

                                NumberAnimation {
                                    id: pageFadeAnim
                                    target: pageLoader
                                    property: "opacity"
                                    from: 0.0
                                    to: 1.0
                                    duration: Motion.fadeThroughEnterDuration
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.standardDecelerateCurve
                                }

                                Item {
                                    width: pageScrollView.availableWidth
                                    implicitHeight: pageLoader.implicitHeight + 28

                                    Loader {
                                        id: pageLoader
                                        width: Math.min(parent.width - 44, Fonts.scale(760))
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 4

                                        source: Registry.lookup(root.activeRoute).file
                                        onLoaded: Qt.callLater(() => pageScrollView.restore(root.positions[root.activeRoute] || 0))

                                        Binding {
                                            target: pageLoader.item
                                            property: "searchQuery"
                                            value: root.highlight || root.searchQuery
                                            when: pageLoader.item !== null
                                        }

                                        Connections {
                                            target: pageLoader.item
                                            ignoreUnknownSignals: true
                                            function onNavigateRequested(route) {
                                                root.navigateTo(route);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "settings"

        function toggle(): bool {
            root.toggle();
            return root.isOpen;
        }

        function open(): string {
            root.open();
            return "open";
        }

        function close(): string {
            root.close();
            return "closed";
        }

        function openPage(pageName: string): string {
            root.openPage(pageName);
            return root.activePage;
        }

        function isOpen(): string {
            return root.isOpen ? "true" : "false";
        }

        function ping(): string {
            return "pong";
        }
    }
}
