import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../theme"
import "../../services"
import "../../components"
import "PackageModel.js" as PackageModel

Scope {
    id: root

    // =========================================================================
    // Window & Browse State
    // =========================================================================
    property bool isOpen: false
    property string searchQuery: ""
    property string sourceFilter: "all" // "all" | "official" | "aur" | "installed"

    property string selectedName: ""
    property string selectedSource: ""
    property string selectedRepo: ""
    property string selectedVersion: ""
    property var selectedMeta: null
    property bool loadingInfo: false

    property bool showConsole: false
    property bool copiedLogsToast: false
    property string confirmRemovePkg: ""

    // =========================================================================
    // Persistent Cache (survives closing/reopening window)
    // =========================================================================
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")
    readonly property string indexFilePath: cacheDir + "/mirai/pkg-index.tsv"

    property var pkgIndexList: []
    property var pkgByName: ({})
    property var infoCache: ({})
    property bool isIndexing: false
    property bool isSyncingIndex: false
    property bool isSearchingOnline: false
    property int _searchGen: 0

    ListModel {
        id: resultsModel
    }

    // =========================================================================
    // Window Lifecycle & IPC
    // =========================================================================
    function openWindow(initialQuery) {
        var wasOpen = root.isOpen;
        if (typeof initialQuery === "string" && initialQuery.trim().length > 0) {
            root.searchQuery = initialQuery.trim();
        }
        root.isOpen = true;
        if (PackageService.isBusy) {
            root.showConsole = true;
        }
        PackageService.refreshInstalledPackages();
        root.ensureIndexLoaded();
        if (wasOpen) {
            root.focusWindow();
        }
        Qt.callLater(function() {
            root.focusSearch();
        });
    }

    function closeWindow() {
        root.confirmRemovePkg = "";
        root.isOpen = false;
    }

    function toggleWindow() {
        if (root.isOpen) {
            root.closeWindow();
        } else {
            root.openWindow("");
        }
    }

    function focusWindow() {
        try {
            Hyprland.dispatch("hl.dsp.focus({ window = \"title:^Mirai App Installer$\" })");
        } catch (e) {
            Hyprland.dispatch("focuswindow title:^Mirai App Installer$");
        }
    }

    function focusSearch() {
        var item = winLoader.item;
        if (item && item.searchField) {
            item.searchField.forceActiveFocus();
        }
    }

    IpcHandler {
        target: "pkgwindow"

        function open(): string {
            root.openWindow("");
            return "ok";
        }

        function openSearch(query: string): string {
            root.openWindow(query || "");
            return "ok";
        }

        function close(): string {
            root.closeWindow();
            return "ok";
        }

        function toggle(): string {
            root.toggleWindow();
            return root.isOpen ? "open" : "closed";
        }

        function ping(): string {
            return "pong";
        }
    }

    Connections {
        target: PackageService

        function onRequestOpen(query) {
            root.openWindow(query);
        }

        function onRequestToggle() {
            root.toggleWindow();
        }

        function onIsBusyChanged() {
            if (PackageService.isBusy) {
                root.showConsole = true;
                root.confirmRemovePkg = "";
            }
        }

        function onInstalledRefreshed() {
            if (root.sourceFilter === "installed") {
                root.refreshResults();
            }
        }

        function onPackageInstalled(name) {
            root.confirmRemovePkg = "";
            if (root.sourceFilter === "installed") {
                root.refreshResults();
            }
        }

        function onPackageRemoved(name) {
            root.confirmRemovePkg = "";
            if (root.sourceFilter === "installed") {
                root.refreshResults();
            }
        }
    }

    // =========================================================================
    // Local Index & Package Sync Processes
    // =========================================================================
    function ensureIndexLoaded() {
        if (root.pkgIndexList.length === 0 && !indexEnsureProc.running) {
            root.isIndexing = true;
            indexEnsureProc.running = true;
        } else {
            root.refreshResults();
        }
    }

    function syncIndexNow() {
        if (root.isSyncingIndex || syncProc.running) return;
        root.isSyncingIndex = true;
        syncProc.running = true;
    }

    Process {
        id: indexEnsureProc
        command: ["mirai-pkg", "index"]
        onExited: {
            indexFile.reload();
        }
    }

    Process {
        id: syncProc
        command: ["mirai-pkg", "sync", "--force"]
        onExited: {
            root.isSyncingIndex = false;
            indexFile.reload();
            PackageService.refreshInstalledPackages();
        }
    }

    FileView {
        id: indexFile
        path: root.indexFilePath
        watchChanges: false
        preload: false
        printErrors: false

        onLoaded: {
            var parsed = PackageModel.parsePackageIndex(text());
            root.pkgIndexList = parsed.items;
            root.pkgByName = parsed.byName;
            root.isIndexing = false;
            root.refreshResults();
        }

        onLoadFailed: {
            root.isIndexing = false;
            root.refreshResults();
        }
    }

    // =========================================================================
    // Search & Result Management
    // =========================================================================
    function refreshResults() {
        root._searchGen += 1;
        onlineSearchDebounce.stop();
        if (onlineSearchProc.running) {
            onlineSearchProc.running = false;
        }
        root.isSearchingOnline = false;

        var q = root.searchQuery.trim();
        var matches = PackageModel.filterPackages(
            root.pkgIndexList,
            root.pkgByName,
            q,
            PackageService.installedMap,
            PackageService.installedList,
            root.sourceFilter,
            root.sourceFilter === "installed" ? 250 : 120
        );

        resultsModel.clear();
        var keepIdx = -1;
        for (var i = 0; i < matches.length; i++) {
            var item = matches[i];
            resultsModel.append({
                name: item.name,
                source: item.source,
                repo: item.repo,
                version: item.version || "",
                description: item.description || "",
                category: item.category || ""
            });
            if (item.name === root.selectedName) {
                keepIdx = i;
            }
        }

        if (resultsModel.count > 0) {
            var targetIdx = keepIdx >= 0 ? keepIdx : 0;
            root.selectByIndex(targetIdx);
        } else {
            root.selectedName = "";
            root.selectedSource = "";
            root.selectedRepo = "";
            root.selectedVersion = "";
            root.selectedMeta = null;
        }

        if (q.length >= 3 && root.sourceFilter !== "installed") {
            onlineSearchDebounce.restart();
        }
    }

    property bool _pendingOnlineRestart: false

    Timer {
        id: onlineSearchDebounce
        interval: 320
        repeat: false
        onTriggered: {
            var q = root.searchQuery.trim();
            if (q.length < 3 || root.sourceFilter === "installed") return;
            if (onlineSearchProc.running) {
                root._pendingOnlineRestart = true;
                onlineSearchProc.running = false;
                return;
            }
            root._pendingOnlineRestart = false;
            root.isSearchingOnline = true;
            onlineSearchProc.command = ["mirai-pkg", "search", "--gen", String(root._searchGen), q];
            onlineSearchProc.running = true;
        }
    }

    Process {
        id: onlineSearchProc
        stdout: SplitParser {
            onRead: line => {
                if (!line || line.trim().length === 0) return;
                try {
                    var item = JSON.parse(line);
                    if (!item || !item.name || item.gen !== root._searchGen) return;
                    if (root.sourceFilter === "official" && item.source !== "official") return;
                    if (root.sourceFilter === "aur" && item.source !== "aur") return;

                    // Update description/version if already present from local index, else append
                    for (var i = 0; i < resultsModel.count; i++) {
                        if (resultsModel.get(i).name === item.name) {
                            if (item.description) {
                                resultsModel.setProperty(i, "description", item.description);
                            }
                            if (item.version && !resultsModel.get(i).version) {
                                resultsModel.setProperty(i, "version", item.version);
                            }
                            if (root.selectedName === item.name && root.selectedMeta && !root.selectedMeta.description && item.description) {
                                var updated = Object.assign({}, root.selectedMeta);
                                updated.description = item.description;
                                root.selectedMeta = updated;
                            }
                            return;
                        }
                    }

                    if (resultsModel.count < 140) {
                        resultsModel.append({
                            name: item.name,
                            source: item.source || "official",
                            repo: item.repo || item.source || "official",
                            version: item.version || "",
                            description: item.description || "",
                            category: ""
                        });
                        if (resultsModel.count === 1) {
                            root.selectByIndex(0);
                        }
                    }
                } catch (e) { }
            }
        }
        onExited: {
            if (root._pendingOnlineRestart) {
                root._pendingOnlineRestart = false;
                onlineSearchDebounce.restart();
            } else {
                root.isSearchingOnline = false;
            }
        }
    }

    function selectByIndex(index) {
        if (index < 0 || index >= resultsModel.count) return;
        var row = resultsModel.get(index);
        if (!row) return;

        var win = winLoader.item;
        if (win && win.pkgListView) {
            win.pkgListView.currentIndex = index;
        }

        if (root.selectedName === row.name && root.selectedMeta) {
            return;
        }

        root.confirmRemovePkg = "";
        root.selectedName = row.name;
        root.selectedSource = row.source || "official";
        root.selectedRepo = row.repo || row.source || "official";
        root.selectedVersion = row.version || "";

        var cacheKey = root.selectedSource + ":" + root.selectedName;
        if (root.infoCache[cacheKey]) {
            root.selectedMeta = root.infoCache[cacheKey];
            root.loadingInfo = false;
            return;
        }

        root.selectedMeta = {
            name: row.name,
            repo: root.selectedRepo,
            version: row.version || "",
            description: row.description || "",
            url: "",
            licenses: [],
            depends: [],
            size: "",
            maintainer: "",
            votes: 0
        };
        infoDebounce.restart();
    }

    property bool _pendingInfoRestart: false

    Timer {
        id: infoDebounce
        interval: 90
        repeat: false
        onTriggered: {
            if (!root.selectedName) return;
            if (infoProc.running) {
                root._pendingInfoRestart = true;
                infoProc.running = false;
                return;
            }
            root._pendingInfoRestart = false;
            root.loadingInfo = true;
            infoProc.targetName = root.selectedName;
            infoProc.targetKey = root.selectedSource + ":" + root.selectedName;
            infoProc.command = ["mirai-pkg", "info", root.selectedSource, root.selectedName];
            infoProc.running = true;
        }
    }

    Process {
        id: infoProc
        property string targetName: ""
        property string targetKey: ""

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var raw = text.trim();
                if (!raw) return;
                try {
                    var parsed = JSON.parse(raw);
                    if (parsed && parsed.name) {
                        var cache = Object.assign({}, root.infoCache);
                        cache[infoProc.targetKey] = parsed;
                        root.infoCache = cache;

                        if (parsed.name === root.selectedName) {
                            root.selectedMeta = parsed;
                            if (parsed.version) root.selectedVersion = parsed.version;
                            if (parsed.repo) root.selectedRepo = parsed.repo;
                        }
                        if (parsed.description) {
                            for (var i = 0; i < resultsModel.count; i++) {
                                if (resultsModel.get(i).name === parsed.name && !resultsModel.get(i).description) {
                                    resultsModel.setProperty(i, "description", parsed.description);
                                    break;
                                }
                            }
                        }
                    }
                } catch (e) { }
            }
        }

        onExited: {
            if (root._pendingInfoRestart || (root.selectedName && root.selectedName !== infoProc.targetName && !root.infoCache[root.selectedSource + ":" + root.selectedName])) {
                root._pendingInfoRestart = false;
                infoDebounce.restart();
            } else {
                root.loadingInfo = false;
            }
        }
    }

    function copyAllLogs() {
        if (!PackageService.logModel) return;
        var lines = [];
        for (var i = 0; i < PackageService.logModel.count; i++) {
            lines.push(PackageService.logModel.get(i).text || "");
        }
        var payload = lines.join("\n");
        if (!payload) return;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", payload]);
        root.copiedLogsToast = true;
        copiedTimer.restart();
    }

    Timer {
        id: copiedTimer
        interval: 2200
        repeat: false
        onTriggered: root.copiedLogsToast = false;
    }

    // =========================================================================
    // Floating Application Window
    // =========================================================================
    LazyLoader {
        id: winLoader
        active: root.isOpen

        FloatingWindow {
            id: pkgWindow

            property alias searchField: searchInput
            property alias pkgListView: pkgList

            title: "Mirai App Installer"
            visible: root.isOpen
            implicitWidth: Fonts.scale(980)
            implicitHeight: Fonts.scale(680)
            minimumSize: Qt.size(760, 500)
            color: "transparent"

            onVisibleChanged: {
                if (!visible && root.isOpen) {
                    root.closeWindow();
                }
            }

            Component.onCompleted: {
                if (root.selectedName) {
                    for (let i = 0; i < resultsModel.count; i++) {
                        if (resultsModel.get(i).name === root.selectedName) {
                            pkgList.currentIndex = i;
                            break;
                        }
                    }
                }
                root.focusSearch();
            }

            Shortcut {
                sequence: "Ctrl+F"
                onActivated: searchInput.forceActiveFocus()
            }

            Shortcut {
                sequence: "/"
                onActivated: {
                    if (!searchInput.activeFocus) {
                        searchInput.forceActiveFocus();
                    }
                }
            }

            Shortcut {
                sequence: "Escape"
                onActivated: {
                    if (root.confirmRemovePkg.length > 0) {
                        root.confirmRemovePkg = "";
                    } else if (searchInput.text.length > 0) {
                        searchInput.text = "";
                    } else {
                        root.closeWindow();
                    }
                }
            }

            Rectangle {
                id: mainSurface
                anchors.fill: parent
                radius: 20
                color: ThemeService.withAlpha(ThemeService.bgDark, ThemeService.baseOpacity)
                border.color: ThemeService.withAlpha(ThemeService.border, 0.45)
                border.width: 1
                clip: true

                // Subtle top specular highlight
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    radius: 20
                    color: ThemeService.withAlpha(ThemeService.fgBright, 0.08)
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // =========================================================
                    // 1. Header Bar (Branding, Search, Sync, Console, Close)
                    // =========================================================
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Fonts.scale(62)
                        color: ThemeService.withAlpha(ThemeService.bg, 0.42)

                        MouseArea {
                            anchors.fill: parent
                            onPressed: pkgWindow.startSystemMove()
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 16
                            spacing: 14

                            // App Branding
                            RowLayout {
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: Fonts.scale(34)
                                    Layout.preferredHeight: Fonts.scale(34)
                                    radius: 10
                                    color: ThemeService.withAlpha(ThemeService.accent, 0.16)
                                    border.color: ThemeService.withAlpha(ThemeService.accent, 0.32)
                                    border.width: 1

                                    MiraiIcon {
                                        anchors.centerIn: parent
                                        name: "package"
                                        size: Fonts.scale(18)
                                        color: ThemeService.accent
                                    }
                                }

                                ColumnLayout {
                                    spacing: 1

                                    Text {
                                        text: "App Installer"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeBase
                                        font.weight: Fonts.weightBold
                                        color: ThemeService.fgBright
                                    }

                                    Text {
                                        text: root.pkgIndexList.length > 0
                                            ? (root.pkgIndexList.length.toLocaleString() + " packages indexed")
                                            : (root.isIndexing ? "Indexing Arch & AUR..." : "Arch & AUR")
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeXs
                                        color: ThemeService.fgMuted
                                    }
                                }
                            }

                            // Search Input
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Fonts.scale(38)
                                radius: 11
                                color: ThemeService.bgDarker
                                border.color: searchInput.activeFocus
                                    ? ThemeService.accent
                                    : ThemeService.withAlpha(ThemeService.border, 0.45)
                                border.width: 1

                                Behavior on border.color {
                                    ColorAnimation { duration: Motion.short3 }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    MiraiIcon {
                                        name: "search"
                                        size: Fonts.scale(16)
                                        color: searchInput.activeFocus ? ThemeService.accent : ThemeService.fgMuted
                                    }

                                    TextInput {
                                        id: searchInput
                                        Layout.fillWidth: true
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeDefault
                                        color: ThemeService.fgBright
                                        clip: true
                                        text: root.searchQuery

                                        onTextChanged: {
                                            if (root.searchQuery !== text) {
                                                root.searchQuery = text;
                                                root.refreshResults();
                                            }
                                        }

                                        Connections {
                                            target: root
                                            function onSearchQueryChanged() {
                                                if (searchInput.text !== root.searchQuery) {
                                                    searchInput.text = root.searchQuery;
                                                }
                                            }
                                        }

                                        Keys.onUpPressed: {
                                            if (pkgList.currentIndex > 0) {
                                                root.selectByIndex(pkgList.currentIndex - 1);
                                            }
                                        }

                                        Keys.onDownPressed: {
                                            if (pkgList.currentIndex + 1 < resultsModel.count) {
                                                root.selectByIndex(pkgList.currentIndex + 1);
                                            }
                                        }

                                        Keys.onReturnPressed: event => {
                                            if ((event.modifiers & Qt.ControlModifier) && root.selectedName && !PackageService.isBusy) {
                                                if (!PackageService.isInstalled(root.selectedName)) {
                                                    PackageService.installPackage(root.selectedName);
                                                }
                                            } else if (onlineSearchDebounce.running) {
                                                onlineSearchDebounce.stop();
                                                onlineSearchDebounce.triggered();
                                            }
                                        }

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Search Arch official repos & AUR packages... (Ctrl+F)"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeDefault
                                            color: ThemeService.fgMuted
                                            visible: searchInput.text.length === 0
                                        }
                                    }

                                    MiraiIcon {
                                        visible: root.isSearchingOnline
                                        name: "spinner"
                                        size: Fonts.scale(15)
                                        color: ThemeService.accent

                                        RotationAnimation on rotation {
                                            from: 0
                                            to: 360
                                            duration: 900
                                            loops: Animation.Infinite
                                            running: root.isSearchingOnline
                                        }
                                    }

                                    Rectangle {
                                        visible: searchInput.text.length > 0
                                        Layout.preferredWidth: Fonts.scale(22)
                                        Layout.preferredHeight: Fonts.scale(22)
                                        radius: width / 2
                                        color: clearSearchMouse.containsMouse ? ThemeService.surface : "transparent"

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "close"
                                            size: Fonts.scale(13)
                                            color: ThemeService.fgMuted
                                        }

                                        MouseArea {
                                            id: clearSearchMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.searchQuery = "";
                                                root.refreshResults();
                                            }
                                        }
                                    }
                                }
                            }

                            // Header Actions
                            RowLayout {
                                spacing: 8

                                // Sync Index Button
                                Rectangle {
                                    Layout.preferredHeight: Fonts.scale(34)
                                    Layout.preferredWidth: syncRow.implicitWidth + 20
                                    radius: 10
                                    color: syncMouse.containsMouse ? ThemeService.surface : ThemeService.bgDarker
                                    border.color: ThemeService.withAlpha(ThemeService.border, 0.45)
                                    border.width: 1

                                    RowLayout {
                                        id: syncRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MiraiIcon {
                                            name: "refresh"
                                            size: Fonts.scale(15)
                                            color: root.isSyncingIndex ? ThemeService.accent : ThemeService.fg

                                            RotationAnimation on rotation {
                                                from: 0
                                                to: 360
                                                duration: 900
                                                loops: Animation.Infinite
                                                running: root.isSyncingIndex
                                            }
                                        }

                                        Text {
                                            text: root.isSyncingIndex ? "Syncing..." : "Sync"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeSmall
                                            font.weight: Fonts.weightMedium
                                            color: root.isSyncingIndex ? ThemeService.accent : ThemeService.fg
                                        }
                                    }

                                    MouseArea {
                                        id: syncMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: root.isSyncingIndex ? Qt.ArrowCursor : Qt.PointingHandCursor
                                        enabled: !root.isSyncingIndex
                                        onClicked: root.syncIndexNow()
                                    }
                                }

                                // Console Drawer Toggle Button
                                Rectangle {
                                    Layout.preferredHeight: Fonts.scale(34)
                                    Layout.preferredWidth: consoleBtnRow.implicitWidth + 20
                                    radius: 10
                                    color: {
                                        if (root.showConsole) return ThemeService.withAlpha(ThemeService.accent, 0.16);
                                        if (consoleBtnMouse.containsMouse) return ThemeService.surface;
                                        return ThemeService.bgDarker;
                                    }
                                    border.color: root.showConsole
                                        ? ThemeService.withAlpha(ThemeService.accent, 0.55)
                                        : ThemeService.withAlpha(ThemeService.border, 0.45)
                                    border.width: 1

                                    RowLayout {
                                        id: consoleBtnRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Rectangle {
                                            visible: PackageService.isBusy || PackageService.installSuccess || PackageService.installFailed
                                            Layout.preferredWidth: 7
                                            Layout.preferredHeight: 7
                                            radius: 4
                                            color: PackageService.isBusy
                                                ? ThemeService.accent
                                                : (PackageService.installSuccess ? ThemeService.success : ThemeService.danger)
                                        }

                                        MiraiIcon {
                                            name: "terminal"
                                            size: Fonts.scale(15)
                                            color: root.showConsole ? ThemeService.accent : ThemeService.fg
                                        }

                                        Text {
                                            text: "Console"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeSmall
                                            font.weight: root.showConsole ? Fonts.weightSemiBold : Fonts.weightMedium
                                            color: root.showConsole ? ThemeService.accent : ThemeService.fg
                                        }
                                    }

                                    MouseArea {
                                        id: consoleBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showConsole = !root.showConsole
                                    }
                                }

                                // Close Button
                                Rectangle {
                                    Layout.preferredWidth: Fonts.scale(34)
                                    Layout.preferredHeight: Fonts.scale(34)
                                    radius: width / 2
                                    color: closeBtnMouse.containsMouse
                                        ? ThemeService.withAlpha(ThemeService.danger, 0.18)
                                        : ThemeService.bgDarker
                                    border.color: closeBtnMouse.containsMouse
                                        ? ThemeService.withAlpha(ThemeService.danger, 0.5)
                                        : ThemeService.withAlpha(ThemeService.border, 0.42)
                                    border.width: 1

                                    MiraiIcon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: Fonts.scale(16)
                                        color: closeBtnMouse.containsMouse ? ThemeService.danger : ThemeService.fgMuted
                                    }

                                    MouseArea {
                                        id: closeBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.closeWindow()
                                    }
                                }
                            }
                        }

                        // Header Bottom Border
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: ThemeService.withAlpha(ThemeService.border, 0.35)
                        }
                    }

                    // =========================================================
                    // 2. Scope Filter Pills Bar
                    // =========================================================
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Fonts.scale(46)
                        color: ThemeService.withAlpha(ThemeService.bg, 0.20)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            spacing: 8

                            Repeater {
                                model: [
                                    { id: "all", label: "All Sources", icon: "apps" },
                                    { id: "official", label: "Official Repos", icon: "package" },
                                    { id: "aur", label: "AUR", icon: "terminal" },
                                    { id: "installed", label: "Installed (" + PackageService.installedCount + ")", icon: "check" }
                                ]

                                delegate: Rectangle {
                                    id: scopePill
                                    required property var modelData
                                    readonly property bool active: root.sourceFilter === modelData.id

                                    Layout.preferredHeight: Fonts.scale(30)
                                    Layout.preferredWidth: scopeRow.implicitWidth + 22
                                    radius: 9
                                    color: {
                                        if (active) return ThemeService.withAlpha(ThemeService.accent, 0.16);
                                        if (scopeMouse.containsMouse) return ThemeService.surface;
                                        return ThemeService.bgDarker;
                                    }
                                    border.color: active
                                        ? ThemeService.withAlpha(ThemeService.accent, 0.55)
                                        : ThemeService.withAlpha(ThemeService.border, 0.42)
                                    border.width: 1

                                    Row {
                                        id: scopeRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MiraiIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: scopePill.modelData.icon
                                            size: Fonts.scale(14)
                                            color: scopePill.active ? ThemeService.accent : ThemeService.fgMuted
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: scopePill.modelData.label
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeSmall
                                            font.weight: scopePill.active ? Fonts.weightSemiBold : Fonts.weightMedium
                                            color: scopePill.active ? ThemeService.accent : ThemeService.fg
                                        }
                                    }

                                    MouseArea {
                                        id: scopeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.sourceFilter !== scopePill.modelData.id) {
                                                root.sourceFilter = scopePill.modelData.id;
                                                root.refreshResults();
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: {
                                    if (root.searchQuery.trim().length === 0 && root.sourceFilter !== "installed") {
                                        return "Featured Apps • " + resultsModel.count + " shown";
                                    }
                                    return resultsModel.count + (resultsModel.count === 1 ? " match" : " matches");
                                }
                                font.family: Fonts.uiFont
                                font.pixelSize: Fonts.sizeXs
                                color: ThemeService.fgMuted
                            }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: ThemeService.withAlpha(ThemeService.border, 0.25)
                        }
                    }

                    // =========================================================
                    // 3. Split Master-Detail Body
                    // =========================================================
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        // -----------------------------------------------------
                        // Left Pane: Package Results List
                        // -----------------------------------------------------
                        Item {
                            Layout.preferredWidth: Math.round(mainSurface.width * 0.52)
                            Layout.fillHeight: true

                            ListView {
                                id: pkgList
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                clip: true
                                model: resultsModel
                                boundsBehavior: Flickable.StopAtBounds
                                currentIndex: -1

                                ScrollBar.vertical: ScrollBar {
                                    policy: ScrollBar.AsNeeded
                                }

                                delegate: Rectangle {
                                    id: pkgRow
                                    required property int index
                                    required property string name
                                    required property string source
                                    required property string repo
                                    required property string version
                                    required property string description
                                    required property string category

                                    readonly property bool isSelected: root.selectedName === name
                                    readonly property bool isInstalled: PackageService.isInstalled(name)
                                    readonly property bool isActiveTarget: PackageService.isBusy && PackageService.activePackage === name
                                    readonly property bool isAur: source === "aur"

                                    width: pkgList.width - 6
                                    height: Fonts.scale(description.length > 0 ? 64 : 52)
                                    radius: 12
                                    color: {
                                        if (isSelected) return ThemeService.withAlpha(ThemeService.accent, 0.14);
                                        if (rowMouse.containsMouse) return ThemeService.withAlpha(ThemeService.surface, 0.72);
                                        return ThemeService.withAlpha(ThemeService.bg, 0.35);
                                    }
                                    border.color: isSelected
                                        ? ThemeService.withAlpha(ThemeService.accent, 0.6)
                                        : ThemeService.withAlpha(ThemeService.border, 0.30)
                                    border.width: 1

                                    Behavior on color {
                                        ColorAnimation { duration: Motion.short2 }
                                    }

                                    MouseArea {
                                        id: rowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectByIndex(pkgRow.index)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 10

                                        // Package Status Icon Badge
                                        Rectangle {
                                            Layout.preferredWidth: Fonts.scale(34)
                                            Layout.preferredHeight: Fonts.scale(34)
                                            radius: 9
                                            color: pkgRow.isInstalled
                                                ? ThemeService.withAlpha(ThemeService.success, 0.16)
                                                : (pkgRow.isAur
                                                    ? ThemeService.withAlpha(ThemeService.warning, 0.14)
                                                    : ThemeService.withAlpha(ThemeService.accent, 0.12))

                                            MiraiIcon {
                                                anchors.centerIn: parent
                                                name: pkgRow.isActiveTarget
                                                    ? "spinner"
                                                    : (pkgRow.isInstalled ? "check" : "package")
                                                size: Fonts.scale(16)
                                                color: pkgRow.isActiveTarget
                                                    ? ThemeService.accent
                                                    : (pkgRow.isInstalled
                                                        ? ThemeService.success
                                                        : (pkgRow.isAur ? ThemeService.warning : ThemeService.accent))

                                                RotationAnimation on rotation {
                                                    from: 0
                                                    to: 360
                                                    duration: 900
                                                    loops: Animation.Infinite
                                                    running: pkgRow.isActiveTarget
                                                }
                                            }
                                        }

                                        // Name, Version & Optional Description
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Text {
                                                    text: pkgRow.name
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.sizeDefault
                                                    font.weight: pkgRow.isSelected ? Fonts.weightBold : Fonts.weightSemiBold
                                                    color: ThemeService.fgBright
                                                    elide: Text.ElideRight
                                                    Layout.maximumWidth: Fonts.scale(220)
                                                }

                                                // Repo Pill
                                                Rectangle {
                                                    Layout.preferredHeight: Fonts.scale(18)
                                                    Layout.preferredWidth: repoTxt.implicitWidth + 10
                                                    radius: 5
                                                    color: pkgRow.isAur
                                                        ? ThemeService.withAlpha(ThemeService.warning, 0.16)
                                                        : ThemeService.withAlpha(ThemeService.info, 0.14)

                                                    Text {
                                                        id: repoTxt
                                                        anchors.centerIn: parent
                                                        text: (pkgRow.repo || pkgRow.source || "repo").toUpperCase()
                                                        font.family: Fonts.monoFont
                                                        font.pixelSize: Fonts.scale(9)
                                                        font.weight: Fonts.weightBold
                                                        color: pkgRow.isAur ? ThemeService.warning : ThemeService.info
                                                    }
                                                }

                                                Text {
                                                    visible: pkgRow.version.length > 0
                                                    text: pkgRow.version
                                                    font.family: Fonts.monoFont
                                                    font.pixelSize: Fonts.sizeXs
                                                    color: ThemeService.fgMuted
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            Text {
                                                visible: pkgRow.description.length > 0
                                                Layout.fillWidth: true
                                                text: pkgRow.description
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeXs
                                                color: ThemeService.fgMuted
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Right Quick Status / Action Pill
                                        Rectangle {
                                            Layout.preferredHeight: Fonts.scale(26)
                                            Layout.preferredWidth: rowActionText.implicitWidth + 18
                                            radius: 8
                                            color: {
                                                if (pkgRow.isActiveTarget) return ThemeService.withAlpha(ThemeService.accent, 0.20);
                                                if (pkgRow.isInstalled) return ThemeService.withAlpha(ThemeService.success, 0.16);
                                                if (rowInstallMouse.containsMouse && !PackageService.isBusy) return ThemeService.accent;
                                                return ThemeService.withAlpha(ThemeService.accent, 0.16);
                                            }

                                            Text {
                                                id: rowActionText
                                                anchors.centerIn: parent
                                                text: {
                                                    if (pkgRow.isActiveTarget) return PackageService.isRemoving ? "Removing..." : "Installing...";
                                                    if (pkgRow.isInstalled) return "Installed";
                                                    return "Install";
                                                }
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.scale(11)
                                                font.weight: Fonts.weightSemiBold
                                                color: {
                                                    if (pkgRow.isActiveTarget) return ThemeService.accent;
                                                    if (pkgRow.isInstalled) return ThemeService.success;
                                                    if (rowInstallMouse.containsMouse && !PackageService.isBusy) return ThemeService.onAccent;
                                                    return ThemeService.accent;
                                                }
                                            }

                                            MouseArea {
                                                id: rowInstallMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !pkgRow.isInstalled && !PackageService.isBusy
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: mouse => {
                                                    mouse.accepted = true;
                                                    root.selectByIndex(pkgRow.index);
                                                    PackageService.installPackage(pkgRow.name);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Empty List State
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 10
                                visible: resultsModel.count === 0 && !root.isIndexing
                                width: parent.width - 48

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: Fonts.scale(48)
                                    Layout.preferredHeight: Fonts.scale(48)
                                    radius: 14
                                    color: ThemeService.withAlpha(ThemeService.fgMuted, 0.12)

                                    MiraiIcon {
                                        anchors.centerIn: parent
                                        name: root.isSearchingOnline ? "spinner" : "package"
                                        size: Fonts.scale(24)
                                        color: ThemeService.fgMuted
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.isSearchingOnline
                                        ? "Searching Arch & AUR..."
                                        : (root.searchQuery.trim().length > 0
                                            ? "No matching packages found"
                                            : "No packages to display")
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeBase
                                    font.weight: Fonts.weightSemiBold
                                    color: ThemeService.fgBright
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    text: root.searchQuery.trim().length > 0
                                        ? "Try another package name, check your source filter, or click Sync to refresh the package index."
                                        : "Sync the package index to browse Arch official repositories and the AUR."
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeSmall
                                    color: ThemeService.fgMuted
                                }
                            }
                        }

                        // Vertical Split Divider
                        Rectangle {
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            color: ThemeService.withAlpha(ThemeService.border, 0.30)
                        }

                        // -----------------------------------------------------
                        // Right Pane: Package Inspector
                        // -----------------------------------------------------
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool hasSelection: root.selectedName.length > 0
                            readonly property bool selInstalled: hasSelection && PackageService.isInstalled(root.selectedName)
                            readonly property bool selRunning: PackageService.isBusy && PackageService.activePackage === root.selectedName
                            readonly property bool selAur: root.selectedSource === "aur"

                            Flickable {
                                id: detailScroll
                                visible: parent.hasSelection
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    bottom: detailFooter.top
                                }
                                contentWidth: width
                                contentHeight: detailCol.implicitHeight + 36
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ScrollBar.vertical: ScrollBar {
                                    policy: ScrollBar.AsNeeded
                                }

                                ColumnLayout {
                                    id: detailCol
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: 20
                                    spacing: 16

                                    // Inspector Hero Header
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 14

                                        Rectangle {
                                            Layout.preferredWidth: Fonts.scale(52)
                                            Layout.preferredHeight: Fonts.scale(52)
                                            radius: 14
                                            color: detailPane.selInstalled
                                                ? ThemeService.withAlpha(ThemeService.success, 0.16)
                                                : (detailPane.selAur
                                                    ? ThemeService.withAlpha(ThemeService.warning, 0.16)
                                                    : ThemeService.withAlpha(ThemeService.accent, 0.16))
                                            border.color: detailPane.selInstalled
                                                ? ThemeService.withAlpha(ThemeService.success, 0.40)
                                                : (detailPane.selAur
                                                    ? ThemeService.withAlpha(ThemeService.warning, 0.40)
                                                    : ThemeService.withAlpha(ThemeService.accent, 0.40))
                                            border.width: 1

                                            MiraiIcon {
                                                anchors.centerIn: parent
                                                name: detailPane.selInstalled ? "check" : "package"
                                                size: Fonts.scale(26)
                                                color: detailPane.selInstalled
                                                    ? ThemeService.success
                                                    : (detailPane.selAur ? ThemeService.warning : ThemeService.accent)
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 5

                                            Text {
                                                Layout.fillWidth: true
                                                text: root.selectedName
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.scale(19)
                                                font.weight: Fonts.weightBold
                                                color: ThemeService.fgBright
                                                elide: Text.ElideRight
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Rectangle {
                                                    width: dRepoTxt.implicitWidth + 14
                                                    height: Fonts.scale(22)
                                                    radius: 6
                                                    color: detailPane.selAur
                                                        ? ThemeService.withAlpha(ThemeService.warning, 0.18)
                                                        : ThemeService.withAlpha(ThemeService.info, 0.16)

                                                    Text {
                                                        id: dRepoTxt
                                                        anchors.centerIn: parent
                                                        text: (root.selectedRepo || root.selectedSource || "official").toUpperCase()
                                                        font.family: Fonts.monoFont
                                                        font.pixelSize: Fonts.scale(10)
                                                        font.weight: Fonts.weightBold
                                                        color: detailPane.selAur ? ThemeService.warning : ThemeService.info
                                                    }
                                                }

                                                Rectangle {
                                                    visible: root.selectedVersion.length > 0
                                                    width: dVerTxt.implicitWidth + 14
                                                    height: Fonts.scale(22)
                                                    radius: 6
                                                    color: ThemeService.withAlpha(ThemeService.surface, 0.9)

                                                    Text {
                                                        id: dVerTxt
                                                        anchors.centerIn: parent
                                                        text: "v" + root.selectedVersion
                                                        font.family: Fonts.monoFont
                                                        font.pixelSize: Fonts.scale(10)
                                                        color: ThemeService.fg
                                                    }
                                                }

                                                Rectangle {
                                                    visible: detailPane.selInstalled
                                                    width: dInstTxt.implicitWidth + 14
                                                    height: Fonts.scale(22)
                                                    radius: 6
                                                    color: ThemeService.withAlpha(ThemeService.success, 0.18)

                                                    Text {
                                                        id: dInstTxt
                                                        anchors.centerIn: parent
                                                        text: "Installed"
                                                        font.family: Fonts.uiFont
                                                        font.pixelSize: Fonts.scale(10)
                                                        font.weight: Fonts.weightBold
                                                        color: ThemeService.success
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Description Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: descCol.implicitHeight + 24
                                        radius: 13
                                        color: ThemeService.withAlpha(ThemeService.bg, 0.45)
                                        border.color: ThemeService.withAlpha(ThemeService.border, 0.35)
                                        border.width: 1

                                        ColumnLayout {
                                            id: descCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 6

                                            RowLayout {
                                                Layout.fillWidth: true

                                                Text {
                                                    text: "DESCRIPTION"
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.scale(10)
                                                    font.weight: Fonts.weightBold
                                                    color: ThemeService.fgMuted
                                                }

                                                Item { Layout.fillWidth: true }

                                                MiraiIcon {
                                                    visible: root.loadingInfo
                                                    name: "spinner"
                                                    size: Fonts.scale(13)
                                                    color: ThemeService.accent

                                                    RotationAnimation on rotation {
                                                        from: 0
                                                        to: 360
                                                        duration: 900
                                                        loops: Animation.Infinite
                                                        running: root.loadingInfo
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: {
                                                    if (root.selectedMeta && root.selectedMeta.description) {
                                                        return root.selectedMeta.description;
                                                    }
                                                    return root.loadingInfo ? "Fetching package description..." : "No description provided.";
                                                }
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeDefault
                                                color: (root.selectedMeta && root.selectedMeta.description)
                                                    ? ThemeService.fgBright
                                                    : ThemeService.fgMuted
                                                wrapMode: Text.WordWrap
                                                lineHeight: 1.35
                                            }
                                        }
                                    }

                                    // Package Metadata Card
                                    Rectangle {
                                        id: metaCard
                                        Layout.fillWidth: true
                                        implicitHeight: metaCol.implicitHeight + 8
                                        radius: 13
                                        color: ThemeService.withAlpha(ThemeService.bg, 0.45)
                                        border.color: ThemeService.withAlpha(ThemeService.border, 0.35)
                                        border.width: 1

                                        readonly property var metaRows: {
                                            var m = root.selectedMeta || {};
                                            var rows = [];
                                            rows.push({
                                                label: "Source",
                                                value: detailPane.selAur ? "Arch User Repository (AUR)" : ("Official Repository (" + (m.repo || root.selectedRepo || "arch") + ")"),
                                                isLink: false
                                            });
                                            if (m.url) rows.push({ label: "Homepage", value: m.url, isLink: true });
                                            if (m.licenses && m.licenses.length > 0) rows.push({ label: "License", value: m.licenses.join(", "), isLink: false });
                                            if (m.size) rows.push({ label: "Installed Size", value: m.size, isLink: false });
                                            if (m.maintainer) rows.push({ label: detailPane.selAur ? "Maintainer" : "Packager", value: m.maintainer, isLink: false });
                                            if (detailPane.selAur && m.votes > 0) rows.push({ label: "AUR Votes", value: String(m.votes), isLink: false });
                                            if (m.depends && m.depends.length > 0) {
                                                var shown = m.depends.slice(0, 8).join(", ");
                                                if (m.depends.length > 8) shown += " (+" + (m.depends.length - 8) + " more)";
                                                rows.push({ label: "Dependencies", value: shown, isLink: false });
                                            }
                                            return rows;
                                        }

                                        ColumnLayout {
                                            id: metaCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.topMargin: 4
                                            spacing: 0

                                            Repeater {
                                                model: metaCard.metaRows

                                                delegate: Item {
                                                    id: metaRowItem
                                                    required property var modelData
                                                    required property int index

                                                    Layout.fillWidth: true
                                                    implicitHeight: metaRowLayout.implicitHeight + 20

                                                    RowLayout {
                                                        id: metaRowLayout
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        anchors.leftMargin: 14
                                                        anchors.rightMargin: 14
                                                        spacing: 12

                                                        Text {
                                                            Layout.preferredWidth: Fonts.scale(100)
                                                            text: metaRowItem.modelData.label
                                                            font.family: Fonts.uiFont
                                                            font.pixelSize: Fonts.sizeSmall
                                                            color: ThemeService.fgMuted
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: metaRowItem.modelData.value
                                                            font.family: metaRowItem.modelData.isLink ? Fonts.monoFont : Fonts.uiFont
                                                            font.pixelSize: Fonts.sizeSmall
                                                            color: metaRowItem.modelData.isLink ? ThemeService.accent : ThemeService.fgBright
                                                            font.underline: metaRowItem.modelData.isLink && linkMouse.containsMouse
                                                            wrapMode: Text.WrapAnywhere

                                                            MouseArea {
                                                                id: linkMouse
                                                                anchors.fill: parent
                                                                enabled: metaRowItem.modelData.isLink
                                                                hoverEnabled: metaRowItem.modelData.isLink
                                                                cursorShape: metaRowItem.modelData.isLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                                onClicked: {
                                                                    if (metaRowItem.modelData.isLink) {
                                                                        Qt.openUrlExternally(metaRowItem.modelData.value);
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }

                                                    Rectangle {
                                                        visible: metaRowItem.index > 0
                                                        anchors.top: parent.top
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.leftMargin: 14
                                                        anchors.rightMargin: 14
                                                        height: 1
                                                        color: ThemeService.withAlpha(ThemeService.border, 0.24)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Inspector Action Footer
                            Rectangle {
                                id: detailFooter
                                visible: parent.hasSelection
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: Fonts.scale(68)
                                color: ThemeService.withAlpha(ThemeService.bg, 0.36)

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 1
                                    color: ThemeService.withAlpha(ThemeService.border, 0.28)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 20
                                    anchors.rightMargin: 20
                                    spacing: 10

                                    // Primary Action Button: Install / Reinstall / Running Cancel
                                    Rectangle {
                                        id: primaryActionBtn
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: Fonts.scale(40)
                                        radius: 11

                                        readonly property bool canRun: !PackageService.isBusy || detailPane.selRunning
                                        color: {
                                            if (detailPane.selRunning) {
                                                return primaryBtnMouse.containsMouse
                                                    ? ThemeService.withAlpha(ThemeService.danger, 0.28)
                                                    : ThemeService.withAlpha(ThemeService.danger, 0.18);
                                            }
                                            if (!canRun) return ThemeService.withAlpha(ThemeService.surface, 0.5);
                                            if (detailPane.selInstalled) {
                                                return primaryBtnMouse.containsMouse
                                                    ? ThemeService.surfaceHigh
                                                    : ThemeService.surface;
                                            }
                                            return primaryBtnMouse.containsMouse
                                                ? ThemeService.withAlpha(ThemeService.accent, 0.88)
                                                : ThemeService.accent;
                                        }
                                        border.color: detailPane.selRunning
                                            ? ThemeService.withAlpha(ThemeService.danger, 0.55)
                                            : (detailPane.selInstalled ? ThemeService.withAlpha(ThemeService.border, 0.45) : "transparent")
                                        border.width: 1

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 8

                                            MiraiIcon {
                                                name: detailPane.selRunning
                                                    ? "close"
                                                    : (detailPane.selInstalled ? "refresh" : "package")
                                                size: Fonts.scale(16)
                                                color: detailPane.selRunning
                                                    ? ThemeService.danger
                                                    : (detailPane.selInstalled ? ThemeService.fgBright : ThemeService.onAccent)
                                            }

                                            Text {
                                                text: {
                                                    if (detailPane.selRunning) {
                                                        return PackageService.isRemoving ? "Cancel Removal" : "Cancel Installation";
                                                    }
                                                    if (PackageService.isBusy) {
                                                        return "Busy with " + PackageService.activePackage;
                                                    }
                                                    return detailPane.selInstalled ? "Reinstall Package" : "Install Package";
                                                }
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeDefault
                                                font.weight: Fonts.weightBold
                                                color: {
                                                    if (detailPane.selRunning) return ThemeService.danger;
                                                    if (!primaryActionBtn.canRun) return ThemeService.fgMuted;
                                                    return detailPane.selInstalled ? ThemeService.fgBright : ThemeService.onAccent;
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: primaryBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: primaryActionBtn.canRun
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: {
                                                if (detailPane.selRunning) {
                                                    PackageService.cancelInstall();
                                                } else {
                                                    root.confirmRemovePkg = "";
                                                    PackageService.installPackage(root.selectedName);
                                                }
                                            }
                                        }
                                    }

                                    // Secondary Button: Remove (with 2-step confirmation)
                                    Rectangle {
                                        id: removeActionBtn
                                        visible: detailPane.selInstalled && !detailPane.selRunning
                                        readonly property bool isConfirming: root.confirmRemovePkg === root.selectedName

                                        Layout.preferredHeight: Fonts.scale(40)
                                        Layout.preferredWidth: isConfirming ? Fonts.scale(162) : Fonts.scale(118)
                                        radius: 11
                                        color: isConfirming
                                            ? (removeBtnMouse.containsMouse ? ThemeService.danger : ThemeService.withAlpha(ThemeService.danger, 0.88))
                                            : (removeBtnMouse.containsMouse ? ThemeService.withAlpha(ThemeService.danger, 0.20) : ThemeService.withAlpha(ThemeService.danger, 0.12))
                                        border.color: ThemeService.withAlpha(ThemeService.danger, isConfirming ? 0.9 : 0.45)
                                        border.width: 1

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 6

                                            MiraiIcon {
                                                name: "trash"
                                                size: Fonts.scale(15)
                                                color: removeActionBtn.isConfirming ? ThemeService.onAccent : ThemeService.danger
                                            }

                                            Text {
                                                text: removeActionBtn.isConfirming ? "Confirm Remove" : "Remove"
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeSmall
                                                font.weight: Fonts.weightBold
                                                color: removeActionBtn.isConfirming ? ThemeService.onAccent : ThemeService.danger
                                            }
                                        }

                                        MouseArea {
                                            id: removeBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !PackageService.isBusy
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: {
                                                if (root.confirmRemovePkg === root.selectedName) {
                                                    root.confirmRemovePkg = "";
                                                    PackageService.removePackage(root.selectedName);
                                                } else {
                                                    root.confirmRemovePkg = root.selectedName;
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Empty Inspector Placeholder
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 10
                                visible: !parent.hasSelection
                                width: parent.width - 48

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: Fonts.scale(54)
                                    Layout.preferredHeight: Fonts.scale(54)
                                    radius: 15
                                    color: ThemeService.withAlpha(ThemeService.accent, 0.12)

                                    MiraiIcon {
                                        anchors.centerIn: parent
                                        name: "package"
                                        size: Fonts.scale(26)
                                        color: ThemeService.accent
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Select a Package"
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeBase
                                    font.weight: Fonts.weightBold
                                    color: ThemeService.fgBright
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    text: "Choose any package from the list to inspect its version, dependencies, and install or remove it."
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeSmall
                                    color: ThemeService.fgMuted
                                }
                            }

                            // Expose id cleanly inside parent bindings
                            id: detailPane
                        }
                    }

                    // =========================================================
                    // 4. Bottom Integrated Activity Bar & Terminal Console
                    // =========================================================
                    Rectangle {
                        id: activityDock
                        readonly property bool hasActivity: PackageService.isBusy || PackageService.installSuccess || PackageService.installFailed || PackageService.logModel.count > 0
                        visible: hasActivity || root.showConsole
                        Layout.fillWidth: true
                        Layout.preferredHeight: activityHeader.height + (root.showConsole ? consoleArea.height : 0)
                        color: ThemeService.bgDarker

                        Behavior on Layout.preferredHeight {
                            NumberAnimation { duration: Motion.short3; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: {
                                if (PackageService.isBusy) return ThemeService.withAlpha(ThemeService.accent, 0.55);
                                if (PackageService.installSuccess) return ThemeService.withAlpha(ThemeService.success, 0.55);
                                if (PackageService.installFailed) return ThemeService.withAlpha(ThemeService.danger, 0.55);
                                return ThemeService.withAlpha(ThemeService.border, 0.35);
                            }
                        }

                        // Status Strip
                        Item {
                            id: activityHeader
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Fonts.scale(42)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 16
                                spacing: 10

                                MiraiIcon {
                                    name: PackageService.isBusy
                                        ? "spinner"
                                        : (PackageService.installSuccess ? "check" : (PackageService.installFailed ? "warning" : "terminal"))
                                    size: Fonts.scale(15)
                                    color: PackageService.isBusy
                                        ? ThemeService.accent
                                        : (PackageService.installSuccess ? ThemeService.success : (PackageService.installFailed ? ThemeService.danger : ThemeService.fgMuted))

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        running: PackageService.isBusy
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (PackageService.isBusy) {
                                            return (PackageService.isRemoving ? "Removing " : "Installing ") + PackageService.activePackage + "...";
                                        }
                                        if (PackageService.installSuccess) {
                                            return (PackageService.activeAction === "remove" ? "Removed " : "Installed ") + PackageService.activePackage + " successfully";
                                        }
                                        if (PackageService.installFailed) {
                                            return "Failed on " + PackageService.activePackage + " (exit code " + PackageService.activeExitCode + ")";
                                        }
                                        return "Operation Console";
                                    }
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeSmall
                                    font.weight: Fonts.weightSemiBold
                                    color: ThemeService.fgBright
                                    elide: Text.ElideRight
                                }

                                // Toggle Console Collapse
                                Rectangle {
                                    Layout.preferredHeight: Fonts.scale(26)
                                    Layout.preferredWidth: toggleConsoleTxt.implicitWidth + 16
                                    radius: 7
                                    color: toggleConMouse.containsMouse ? ThemeService.surface : ThemeService.withAlpha(ThemeService.bg, 0.55)

                                    Text {
                                        id: toggleConsoleTxt
                                        anchors.centerIn: parent
                                        text: root.showConsole ? "Hide Output" : "Show Output"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeXs
                                        color: ThemeService.fg
                                    }

                                    MouseArea {
                                        id: toggleConMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showConsole = !root.showConsole
                                    }
                                }

                                // Copy Logs Button
                                Rectangle {
                                    visible: PackageService.logModel.count > 0
                                    Layout.preferredHeight: Fonts.scale(26)
                                    Layout.preferredWidth: copyLogsTxt.implicitWidth + 16
                                    radius: 7
                                    color: copyLogsMouse.containsMouse ? ThemeService.surface : ThemeService.withAlpha(ThemeService.bg, 0.55)

                                    Text {
                                        id: copyLogsTxt
                                        anchors.centerIn: parent
                                        text: root.copiedLogsToast ? "Copied" : "Copy Logs"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeXs
                                        color: root.copiedLogsToast ? ThemeService.success : ThemeService.fg
                                    }

                                    MouseArea {
                                        id: copyLogsMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.copyAllLogs()
                                    }
                                }

                                // Cancel / Clear Button
                                Rectangle {
                                    Layout.preferredHeight: Fonts.scale(26)
                                    Layout.preferredWidth: actCtrlTxt.implicitWidth + 16
                                    radius: 7
                                    color: PackageService.isBusy
                                        ? (actCtrlMouse.containsMouse ? ThemeService.danger : ThemeService.withAlpha(ThemeService.danger, 0.18))
                                        : (actCtrlMouse.containsMouse ? ThemeService.surface : ThemeService.withAlpha(ThemeService.bg, 0.55))

                                    Text {
                                        id: actCtrlTxt
                                        anchors.centerIn: parent
                                        text: PackageService.isBusy ? "Cancel" : "Clear"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeXs
                                        font.weight: Fonts.weightSemiBold
                                        color: PackageService.isBusy
                                            ? (actCtrlMouse.containsMouse ? ThemeService.onAccent : ThemeService.danger)
                                            : ThemeService.fgMuted
                                    }

                                    MouseArea {
                                        id: actCtrlMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (PackageService.isBusy) {
                                                PackageService.cancelInstall();
                                            } else {
                                                PackageService.dismiss();
                                                root.showConsole = false;
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Scrollable Log Console
                        Rectangle {
                            id: consoleArea
                            visible: root.showConsole
                            anchors.top: activityHeader.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Fonts.scale(156)
                            color: ThemeService.bgDarker

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1
                                color: ThemeService.withAlpha(ThemeService.border, 0.25)
                            }

                            ListView {
                                id: logListView
                                anchors.fill: parent
                                anchors.margins: 10
                                clip: true
                                model: PackageService.logModel
                                boundsBehavior: Flickable.StopAtBounds

                                ScrollBar.vertical: ScrollBar {
                                    policy: ScrollBar.AsNeeded
                                }

                                Component.onCompleted: {
                                    if (count > 0) {
                                        Qt.callLater(function() {
                                            if (logListView && logListView.count > 0) {
                                                logListView.positionViewAtEnd();
                                            }
                                        });
                                    }
                                }

                                onCountChanged: {
                                    if (count > 0) {
                                        Qt.callLater(function() {
                                            if (logListView && logListView.count > 0) {
                                                logListView.positionViewAtEnd();
                                            }
                                        });
                                    }
                                }

                                delegate: Item {
                                    id: logLineItem
                                    required property string text
                                    width: logListView.width - 10
                                    implicitHeight: logLineTxt.implicitHeight + 2

                                    Text {
                                        id: logLineTxt
                                        width: parent.width
                                        text: logLineItem.text
                                        font.family: Fonts.monoFont
                                        font.pixelSize: Fonts.scale(11)
                                        wrapMode: Text.WrapAnywhere
                                        color: {
                                            if (logLineItem.text.indexOf("ERROR") !== -1 || logLineItem.text.indexOf("error:") !== -1 || logLineItem.text.indexOf("failed") !== -1) {
                                                return ThemeService.danger;
                                            }
                                            if (logLineItem.text.indexOf("==>") === 0 || logLineItem.text.indexOf("::") === 0) {
                                                return ThemeService.accent;
                                            }
                                            return ThemeService.fg;
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: PackageService.logModel.count === 0
                                anchors.centerIn: parent
                                text: "Package manager output will appear here when installing or removing packages."
                                font.family: Fonts.monoFont
                                font.pixelSize: Fonts.sizeSmall
                                color: ThemeService.fgMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
