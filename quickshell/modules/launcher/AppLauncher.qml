import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"
import "LauncherModel.js" as LauncherModel
import "views"

PanelWindow {
    id: root

    readonly property string fontFamily: Fonts.uiFont

    property bool isOpen: false
    property string currentView: "apps" // "apps" | "power" | "theme" | "wallpaper" | "shelf" | "clipboard"
    property real animProgress: 0.0

    // Transitions between views
    readonly property bool viewTransitionsEnabled: root.isOpen && !openAnim.running && !closeAnim.running

    // Selection indices for each view
    property int powerIndex: 0
    property int themeIndex: 0
    property int wallpaperIndex: 0

    // Theme service bindings
    readonly property var themes: ThemeService.themes || []
    readonly property int themesCount: root.themes ? root.themes.length : 0
    readonly property string currentTheme: ThemeService.currentThemeId || ""

    // Wallpaper service bindings
    readonly property var wallpapers: WallpaperService.wallpapers || []
    readonly property int wallpapersCount: root.wallpapers ? root.wallpapers.length : 0
    readonly property string activeWallpaper: WallpaperService.activeWallpaper || ""

    // App launcher data
    property var allApps: []
    property var filteredItems: []
    property int filteredCount: 0
    property var historyMap: ({})
    readonly property string historyPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/mirai/launcher-history.json"

    FileView {
        id: historyFile
        path: root.historyPath
        watchChanges: true
        printErrors: false
        onLoaded: {
            var raw = text()
            if (raw && raw.trim().length > 0) {
                try {
                    var data = JSON.parse(raw)
                    if (data && typeof data === "object") {
                        root.historyMap = data
                        root.filterItems()
                    }
                } catch (e) {}
            }
        }
    }

    // Theme Search Filter & Palette Helpers
    property string themeFilter: ""

    readonly property var filteredThemes: {
        var list = root.themes || []
        if (!root.themeFilter || root.themeFilter.trim() === "") return list
        var q = root.themeFilter.trim().toLowerCase()
        return list.filter(function(t) {
            return (t.id && t.id.toLowerCase().indexOf(q) !== -1) ||
                   (t.name && t.name.toLowerCase().indexOf(q) !== -1)
        })
    }

    function getThemePalette(item) {
        if (item && Array.isArray(item.palette) && item.palette.length >= 6) {
            return item.palette
        }
        var acc = (item && item.accent) ? item.accent : ThemeService.accent
        return ["#ea6962", "#a9b665", "#d8a657", acc, "#d3869b", "#89b482"]
    }

    // Dynamic target dimensions per view
    readonly property real targetWidth: {
        if (root.currentView === "apps" || root.currentView === "shelf" || root.currentView === "clipboard") return Appearance.launcherWidth
        if (root.currentView === "power") return 500
        if (root.currentView === "theme") return 720
        if (root.currentView === "wallpaper") return 720
        return Appearance.launcherWidth
    }

    readonly property real targetHeight: {
        if (root.currentView === "apps") {
            var isSearching = appsPane.searchInputRef && appsPane.searchInputRef.text.trim().length > 0
            var count = root.filteredCount
            if (count <= 0) {
                if (!isSearching) return Appearance.launcherHeight
                return 130
            }
            var itemContentH = (count * Appearance.launcherItemHeight) + (Math.max(0, count - 1) * 2)
            var totalH = 92 + itemContentH
            return Math.min(Appearance.launcherHeight, totalH)
        }
        if (root.currentView === "clipboard") {
            var totalCount = ClipboardService.items ? ClipboardService.items.count : 0
            var clipCount = clipboardView ? clipboardView.filteredCount : totalCount
            if (totalCount <= 0) {
                return 150
            }
            if (clipCount <= 0) {
                return 210
            }
            var clipContentH = (clipCount * 56) + (Math.max(0, clipCount - 1) * 4)
            var totalClipH = 94 + clipContentH
            return Math.min(Appearance.launcherHeight, Math.max(160, totalClipH))
        }
        if (root.currentView === "shelf") return Appearance.launcherHeight
        if (root.currentView === "power") return 130
        if (root.currentView === "wallpaper") return 180
        if (root.currentView === "theme") return 210
        return Appearance.launcherHeight
    }

    // Material Design 3 (M3) Shared Axis Y + Z physics from bottom
    NumberAnimation {
        id: openAnim
        target: root
        property: "animProgress"
        to: 1.0
        duration: Motion.enterYDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedDecelerateCurve
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "animProgress"
        to: 0.0
        duration: Motion.exitYDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedAccelerateCurve
        onFinished: {
            root.animProgress = 0.0
            if (!root.isOpen) {
                PowerService.powerMenuOpen = false
                ThemeService.isOpen = false
                WallpaperService.isOpen = false
                ShelfService.isOpen = false
                ClipboardService.isOpen = false
                root.currentView = "apps"
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Navigation & View Switching Helpers
    // ─────────────────────────────────────────────────────────────────────────
    function beginView(view) {
        const wasOpen = root.isOpen
        if (closeAnim.running) {
            closeAnim.stop()
            root.animProgress = 1.0
        }
        root.currentView = view
        if (view !== "power") PowerService.powerMenuOpen = false
        if (view !== "theme") ThemeService.isOpen = false
        if (view !== "wallpaper") WallpaperService.isOpen = false
        if (view !== "shelf") ShelfService.isOpen = false
        if (view !== "clipboard") ClipboardService.isOpen = false
        return wasOpen
    }

    function showView(wasOpen) {
        root.isOpen = true
        if (!wasOpen || root.animProgress < 1.0) openAnim.restart()
    }

    function openApps(initialQuery) {
        const wasOpen = root.beginView("apps")
        if (!IconService.ready) IconService.refresh()
        root.loadApps()
        appsPane.searchInputRef.text = (typeof initialQuery === "string") ? initialQuery : ""
        root.filterItems()
        appsPane.listViewRef.currentIndex = 0
        root.showView(wasOpen)
        Qt.callLater(function() {
            appsPane.searchInputRef.forceActiveFocus()
        })
    }

    function openPower() {
        const wasOpen = root.beginView("power")
        root.powerIndex = 0
        PowerService.powerMenuOpen = true
        root.showView(wasOpen)
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }

    function openTheme() {
        const wasOpen = root.beginView("theme")
        ThemeService.refreshThemes()
        ThemeService.isOpen = true
        root.themeFilter = ""
        if (themePane.themeSearchInputRef) themePane.themeSearchInputRef.text = ""

        root.themeIndex = (ThemeService.middleIndex !== undefined)
            ? ThemeService.middleIndex
            : Math.floor(root.themesCount / 2)

        root.showView(wasOpen)
        Qt.callLater(function() {
            if (themePane.themeSearchInputRef) themePane.themeSearchInputRef.forceActiveFocus()
            if (themePane.themesListRef) {
                themePane.themesListRef.currentIndex = root.themeIndex
                themePane.themesListRef.positionViewAtIndex(root.themeIndex, ListView.Center)
            }
        })
    }

    function openWallpaper() {
        const wasOpen = root.beginView("wallpaper")
        WallpaperService.refresh()
        WallpaperService.isOpen = true

        // Center on active wallpaper
        var activeIdx = -1
        var curWp = WallpaperService.activeWallpaper || ConfigService.appearance.wallpaper
        var list = root.wallpapers
        for (var j = 0; j < list.length; j++) {
            if (list[j].path === curWp || list[j].isActive) {
                activeIdx = j
                break
            }
        }
        root.wallpaperIndex = activeIdx >= 0 ? activeIdx : (WallpaperService.middleIndex || 0)

        root.showView(wasOpen)
        Qt.callLater(function() {
            keyCatcher.forceActiveFocus()
            if (wallpaperPane.wallpapersListRef) {
                wallpaperPane.wallpapersListRef.currentIndex = root.wallpaperIndex
                wallpaperPane.wallpapersListRef.positionViewAtIndex(root.wallpaperIndex, ListView.Center)
            }
        })
    }

    function close() {
        if (!root.isOpen && !openAnim.running) return
        openAnim.stop()
        ShelfService.isOpen = false
        ClipboardService.isOpen = false
        root.isOpen = false
        closeAnim.restart()
    }

    function toggleApps(initialQuery) {
        if (root.isOpen && root.currentView === "apps") {
            root.close()
        } else {
            root.openApps(initialQuery)
        }
    }

    function togglePower() {
        if (root.isOpen && root.currentView === "power") {
            root.close()
        } else {
            root.openPower()
        }
    }

    function toggleTheme() {
        if (root.isOpen && root.currentView === "theme") {
            root.close()
        } else {
            root.openTheme()
        }
    }

    function toggleWallpaper() {
        if (root.isOpen && root.currentView === "wallpaper") {
            root.close()
        } else {
            root.openWallpaper()
        }
    }

    function openShelf() {
        const wasOpen = root.beginView("shelf")
        ShelfService.isOpen = true
        root.showView(wasOpen)
        Qt.callLater(function() {
            if (shelfView) shelfView.focusSearch()
            else keyCatcher.forceActiveFocus()
        })
    }

    function toggleShelf() {
        if (root.isOpen && root.currentView === "shelf") {
            root.close()
        } else {
            root.openShelf()
        }
    }

    function openClipboard() {
        const wasOpen = root.beginView("clipboard")
        ClipboardService.isOpen = true
        root.showView(wasOpen)
        Qt.callLater(function() {
            if (clipboardView) clipboardView.focusSearch()
        })
    }

    function toggleClipboard() {
        if (root.isOpen && root.currentView === "clipboard") {
            root.close()
        } else {
            root.openClipboard()
        }
    }

    function switchToView(viewName) {
        if (!viewName || viewName === root.currentView) return
        if (viewName === "apps") {
            root.openApps("")
        } else if (viewName === "power") {
            root.openPower()
        } else if (viewName === "theme") {
            root.openTheme()
        } else if (viewName === "wallpaper") {
            root.openWallpaper()
        } else if (viewName === "shelf") {
            root.openShelf()
        } else if (viewName === "clipboard") {
            root.openClipboard()
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Power Actions
    // ─────────────────────────────────────────────────────────────────────────
    PowerActions {
        id: powerMenu
        onDismiss: root.close()
    }
    readonly property var powerActions: powerMenu.items

    function nextPower() {
        root.powerIndex = (root.powerIndex + 1) % root.powerActions.length
    }

    function prevPower() {
        root.powerIndex = (root.powerIndex - 1 + root.powerActions.length) % root.powerActions.length
    }

    function selectPower(idx) {
        if (idx >= 0 && idx < root.powerActions.length) {
            root.powerIndex = idx
        }
    }

    function executeCurrentPower() {
        if (root.powerIndex >= 0 && root.powerIndex < root.powerActions.length) {
            root.powerActions[root.powerIndex].exec()
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Theme Switcher Actions
    // ─────────────────────────────────────────────────────────────────────────
    function nextTheme() {
        var list = root.filteredThemes
        if (list.length <= 0) return
        root.themeIndex = (root.themeIndex + 1) % list.length
        if (themePane.themesListRef) {
            themePane.themesListRef.currentIndex = root.themeIndex
            themePane.themesListRef.positionViewAtIndex(root.themeIndex, ListView.Center)
        }
    }

    function prevTheme() {
        var list = root.filteredThemes
        if (list.length <= 0) return
        root.themeIndex = (root.themeIndex - 1 + list.length) % list.length
        if (themePane.themesListRef) {
            themePane.themesListRef.currentIndex = root.themeIndex
            themePane.themesListRef.positionViewAtIndex(root.themeIndex, ListView.Center)
        }
    }

    function selectTheme(idx) {
        var list = root.filteredThemes
        if (idx >= 0 && idx < list.length) {
            root.themeIndex = idx
            if (themePane.themesListRef) {
                themePane.themesListRef.currentIndex = root.themeIndex
                themePane.themesListRef.positionViewAtIndex(root.themeIndex, ListView.Center)
            }
        }
    }

    function applyCurrentTheme() {
        var list = root.filteredThemes
        if (root.themeIndex >= 0 && root.themeIndex < list.length) {
            root.applyTheme(list[root.themeIndex].id)
        }
    }

    function applyTheme(themeId) {
        if (!themeId) return
        ThemeService.switchTheme(themeId)
        themeCloseTimer.restart()
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Wallpaper Switcher Actions
    // ─────────────────────────────────────────────────────────────────────────
    function nextWallpaper() {
        var list = root.wallpapers
        if (list.length <= 0) return
        root.wallpaperIndex = (root.wallpaperIndex + 1) % list.length
        if (wallpaperPane.wallpapersListRef) {
            wallpaperPane.wallpapersListRef.currentIndex = root.wallpaperIndex
            wallpaperPane.wallpapersListRef.positionViewAtIndex(root.wallpaperIndex, ListView.Center)
        }
    }

    function prevWallpaper() {
        var list = root.wallpapers
        if (list.length <= 0) return
        root.wallpaperIndex = (root.wallpaperIndex - 1 + list.length) % list.length
        if (wallpaperPane.wallpapersListRef) {
            wallpaperPane.wallpapersListRef.currentIndex = root.wallpaperIndex
            wallpaperPane.wallpapersListRef.positionViewAtIndex(root.wallpaperIndex, ListView.Center)
        }
    }

    function selectWallpaper(idx) {
        var list = root.wallpapers
        if (idx >= 0 && idx < list.length) {
            root.wallpaperIndex = idx
            if (wallpaperPane.wallpapersListRef) {
                wallpaperPane.wallpapersListRef.currentIndex = root.wallpaperIndex
                wallpaperPane.wallpapersListRef.positionViewAtIndex(root.wallpaperIndex, ListView.Center)
            }
        }
    }

    function applyCurrentWallpaper() {
        var list = root.wallpapers
        if (root.wallpaperIndex >= 0 && root.wallpaperIndex < list.length) {
            root.applyWallpaper(list[root.wallpaperIndex].path)
        }
    }

    function applyWallpaper(wallpaperPath) {
        if (!wallpaperPath) return
        WallpaperService.setWallpaper(wallpaperPath)
        themeCloseTimer.restart()
    }

    Timer {
        id: themeCloseTimer
        interval: 220
        repeat: false
        onTriggered: root.close()
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Apps Launcher Helpers
    // ─────────────────────────────────────────────────────────────────────────
    function loadApps() {
        root.allApps = DesktopEntries.applications.values || []
    }

    function recordLaunch(id) {
        if (!id) return
        var now = Date.now()
        var updated = Object.assign({}, root.historyMap)
        updated[id] = now
        root.historyMap = updated
        historyFile.setText(JSON.stringify(updated, null, 2))
    }

    function filterItems() {
        var q = appsPane.searchInputRef.text.trim()
        root.filteredItems = LauncherModel.filterAll(root.allApps, q, root.historyMap, IconService)
        root.filteredCount = root.filteredItems ? root.filteredItems.length : 0
        if (appsPane.listViewRef.currentIndex >= root.filteredCount) {
            appsPane.listViewRef.currentIndex = 0
        }
    }

    function executeCurrentItem() {
        if (!root.filteredItems || root.filteredItems.length === 0) return

        var item = root.filteredItems[appsPane.listViewRef.currentIndex]
        if (!item) return

        root.recordLaunch(item.id)

        if (item.type === "action") {
            if (item.id === "act-theme") {
                root.openTheme()
                return
            } else if (item.id === "act-wallpaper") {
                root.openWallpaper()
                return
            } else if (item.id === "act-shelf") {
                root.openShelf()
                return
            } else if (item.id === "act-clipboard") {
                root.openClipboard()
                return
            } else if (item.cmd) {
                Quickshell.execDetached(["bash", "-c", item.cmd])
            }
        } else if (item.entry) {
            try {
                if (item.entry.runInTerminal) {
                    Quickshell.execDetached(["gtk-launch", item.id])
                } else if (item.entry.execute) {
                    item.entry.execute()
                } else {
                    Quickshell.execDetached(["gtk-launch", item.id])
                }
            } catch (e) {
                Quickshell.execDetached(["gtk-launch", item.id])
            }
        }

        root.close()
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Window Setup
    // ─────────────────────────────────────────────────────────────────────────
    visible: root.isOpen || closeAnim.running
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    screen: {
        if (!Quickshell.screens || Quickshell.screens.length === 0) return null
        var foc = Hyprland.focusedMonitor
        if (foc && foc.name) {
            for (var i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === foc.name) {
                    return Quickshell.screens[i]
                }
            }
        }
        return Quickshell.screens[0]
    }

    WlrLayershell.namespace: "mirai-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: {
        if (!root.isOpen || closeAnim.running) return WlrKeyboardFocus.None
        if (root.currentView === "shelf") return WlrKeyboardFocus.OnDemand
        return WlrKeyboardFocus.Exclusive
    }
    exclusionMode: ExclusionMode.Ignore

    // Pass-through input region: When in shelf view, all mouse clicks outside launcherCard pass directly to the screen
    Region {
        id: shelfInputRegion
        x: launcherCard.x
        y: launcherCard.y
        width: launcherCard.width
        height: launcherCard.height
    }

    mask: (root.currentView === "shelf" && root.isOpen) ? shelfInputRegion : null

    onIsOpenChanged: {
        if (root.isOpen) {
            if (root.currentView === "apps") {
                Qt.callLater(function() { appsPane.searchInputRef.forceActiveFocus() })
            } else if (root.currentView === "clipboard") {
                Qt.callLater(function() { if (clipboardView) clipboardView.focusSearch() })
            } else if (root.currentView === "shelf") {
                Qt.callLater(function() { if (shelfView) shelfView.focusSearch() })
            } else {
                Qt.callLater(function() { keyCatcher.forceActiveFocus() })
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // IPC Handlers: Unified CLI compatibility
    // ─────────────────────────────────────────────────────────────────────────
    IpcHandler {
        target: "launcher"
        function open() { root.openApps("") }
        function search(query: string) { root.openApps(query) }
        function close() { root.close() }
        function toggle() { root.toggleApps("") }
    }

    IpcHandler {
        target: "powermenu"
        function open(): string { root.openPower(); return "ok" }
        function close(): string { root.close(); return "ok" }
        function toggle(): string { root.togglePower(); return (root.isOpen && root.currentView === "power") ? "open" : "closed" }
        function next(): string { root.nextPower(); return String(root.powerIndex) }
        function prev(): string { root.prevPower(); return String(root.powerIndex) }
        function select(index: string): string { root.selectPower(parseInt(index)); return "ok" }
        function getState(): string {
            return JSON.stringify({
                isOpen: root.isOpen,
                currentView: root.currentView,
                selectedIndex: root.powerIndex,
                selectedAction: root.powerActions[root.powerIndex] ? root.powerActions[root.powerIndex].id : null
            })
        }
    }

    IpcHandler {
        target: "themeswitcher"
        function open(): string { root.openTheme(); return "ok" }
        function close(): string { root.close(); return "ok" }
        function toggle(): string { root.toggleTheme(); return (root.isOpen && root.currentView === "theme") ? "open" : "closed" }
        function next(): string { root.nextTheme(); return String(root.themeIndex) }
        function prev(): string { root.prevTheme(); return String(root.themeIndex) }
        function select(index: string): string { root.selectTheme(parseInt(index)); return "ok" }
        function apply(themeId: string): string { root.applyTheme(themeId); return "ok" }
        function getState(): string {
            var sel = (root.themeIndex >= 0 && root.themeIndex < root.themesCount) ? root.themes[root.themeIndex] : null
            return JSON.stringify({
                isOpen: root.isOpen,
                currentView: root.currentView,
                selectedIndex: root.themeIndex,
                selectedTheme: sel ? sel.id : null,
                selectedThemeName: sel ? sel.name : null,
                currentTheme: root.currentTheme,
                themesCount: root.themesCount
            })
        }
    }

    IpcHandler {
        target: "wallpaperswitcher"
        function open(): string { root.openWallpaper(); return "ok" }
        function close(): string { root.close(); return "ok" }
        function toggle(): string { root.toggleWallpaper(); return (root.isOpen && root.currentView === "wallpaper") ? "open" : "closed" }
        function next(): string { root.nextWallpaper(); return String(root.wallpaperIndex) }
        function prev(): string { root.prevWallpaper(); return String(root.wallpaperIndex) }
        function select(index: string): string { root.selectWallpaper(parseInt(index)); return "ok" }
        function apply(wallPath: string): string { root.applyWallpaper(wallPath); return "ok" }
        function getState(): string {
            var sel = (root.wallpaperIndex >= 0 && root.wallpaperIndex < root.wallpapersCount) ? root.wallpapers[root.wallpaperIndex] : null
            return JSON.stringify({
                isOpen: root.isOpen,
                currentView: root.currentView,
                selectedIndex: root.wallpaperIndex,
                selectedWallpaper: sel ? sel.path : null,
                selectedWallpaperName: sel ? sel.name : null,
                activeWallpaper: root.activeWallpaper,
                wallpapersCount: root.wallpapersCount
            })
        }
    }

    // Backdrop Scrim
    Rectangle {
        anchors.fill: parent
        color: ThemeService.withAlpha(ThemeService.bgDarker, 0.45)
        opacity: (root.isOpen && root.currentView !== "shelf") ? 1.0 : 0.0
        visible: root.currentView !== "shelf"
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.currentView !== "shelf"
            onClicked: {
                if (root.currentView !== "shelf") {
                    root.close()
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Reactive IconService Integration & Desktop/Package Watchers
    // ─────────────────────────────────────────────────────────────────────────
    Connections {
        target: IconService
        function onRevisionChanged() {
            root.filterItems();
        }
    }

    Connections {
        target: PackageService
        function onPkgStampUpdated() {
            IconService.refresh()
            root.loadApps()
            root.filterItems()
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            IconService.refresh()
            root.loadApps()
            root.filterItems()
        }
    }

    Connections {
        target: ShelfService
        function onIsOpenChanged() {
            if (ShelfService.isOpen) {
                if (root.currentView !== "shelf" || !root.isOpen) {
                    root.openShelf()
                }
            } else if (!ShelfService.isOpen) {
                if (root.isOpen && root.currentView === "shelf") {
                    root.close()
                }
            }
        }
        function onOpenRequested() {
            root.openShelf()
        }
    }

    Connections {
        target: ClipboardService
        function onIsOpenChanged() {
            if (ClipboardService.isOpen) {
                if (root.currentView !== "clipboard" || !root.isOpen) {
                    root.openClipboard()
                }
            } else if (!ClipboardService.isOpen) {
                if (root.isOpen && root.currentView === "clipboard") {
                    root.close()
                }
            }
        }
        function onOpenRequested() {
            root.openClipboard()
        }
    }

    // Keyboard Controller for non-input views (power, theme, wallpaper, shelf)
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.isOpen && root.currentView !== "apps"

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                if (root.currentView === "shelf" && ShelfService.selectedCount > 0) {
                    ShelfService.clearSelection()
                    event.accepted = true
                    return
                }
                root.close()
                event.accepted = true
                return
            }

            if (root.currentView === "power") {
                if (event.key === Qt.Key_Left) {
                    root.prevPower()
                    event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    root.nextPower()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.executeCurrentPower()
                    event.accepted = true
                }
            } else if (root.currentView === "theme") {
                if (event.key === Qt.Key_Left) {
                    root.prevTheme()
                    event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    root.nextTheme()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.applyCurrentTheme()
                    event.accepted = true
                }
            } else if (root.currentView === "wallpaper") {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                    root.prevWallpaper()
                    event.accepted = true
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                    root.nextWallpaper()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.applyCurrentWallpaper()
                    event.accepted = true
                }
            } else if (root.currentView === "shelf") {
                if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
                    ShelfService.selectAll()
                    event.accepted = true
                    return
                }
                if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                    if (ShelfService.selectedCount > 0) {
                        ShelfService.removeSelected()
                        event.accepted = true
                        return
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Main Unified Deck Card
    // ─────────────────────────────────────────────────────────────────────────
    Rectangle {
        id: launcherCard

        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 28
        }

        width: Math.min(parent.width - 32, root.targetWidth)
        height: Math.min(parent.height - 60, root.targetHeight)
        radius: Appearance.launcherRadius

        Behavior on width {
            enabled: root.viewTransitionsEnabled
            NumberAnimation {
                duration: Motion.medium3
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.emphasizedCurve
            }
        }
        Behavior on height {
            enabled: root.viewTransitionsEnabled
            NumberAnimation {
                duration: Motion.medium3
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.emphasizedCurve
            }
        }

        color: ThemeService.withAlpha(ThemeService.bgDarker, ThemeService.baseOpacity)
        border.color: (root.currentView === "clipboard") ? "transparent" : ThemeService.withAlpha(ThemeService.border, 0.28)
        border.width: (root.currentView === "clipboard") ? 0 : 1
        clip: true

        transform: Translate {
            y: (1.0 - root.animProgress) * (launcherCard.height + 64)
        }
        opacity: Math.min(1.0, root.animProgress * 1.5)
        scale: Motion.enterZScaleStart + (1.0 - Motion.enterZScaleStart) * Math.max(0, Math.min(1.0, root.animProgress))

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.currentView === "apps") {
                    appsPane.searchInputRef.forceActiveFocus()
                } else if (root.currentView === "clipboard") {
                    if (clipboardView) clipboardView.focusSearch()
                } else if (root.currentView === "shelf") {
                    if (shelfView) shelfView.focusSearch()
                } else {
                    keyCatcher.forceActiveFocus()
                }
            }
        }

        AppsView {
            id: appsPane
            launcher: root
        }

        PowerView {
            id: powerPane
            launcher: root
        }

        ThemeView {
            id: themePane
            launcher: root
        }

        WallpaperView {
            id: wallpaperPane
            launcher: root
        }

        // ─────────────────────────────────────────────────────────────────────
        // VIEW 5: Staging Drop Shelf View
        // ─────────────────────────────────────────────────────────────────────
        ShelfView {
            id: shelfView
            anchors {
                fill: parent
                margins: 12
            }
            visible: root.currentView === "shelf"
        }

        // ─────────────────────────────────────────────────────────────────────
        // VIEW 6: Text-Only Clipboard Manager View
        // ─────────────────────────────────────────────────────────────────────
        ClipboardView {
            id: clipboardView
            anchors.fill: parent
            visible: root.currentView === "clipboard"
            onRequestClose: root.close()
        }
    }

    Component.onCompleted: {
        root.loadApps()
        root.filterItems()
    }
}
