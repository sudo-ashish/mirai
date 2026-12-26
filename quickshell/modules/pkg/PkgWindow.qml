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
    // Window & Navigation State
    // =========================================================================
    property bool isOpen: false
    property string searchQuery: ""
    property string sourceFilter: "all" // "all" | "official" | "aur" | "installed"
    property string activeView: "browse" // "browse" | "detail" | "logs"
    property string _prevView: "browse"

    property string selectedName: ""
    property string selectedSource: ""
    property string selectedRepo: ""
    property string selectedVersion: ""
    property var selectedMeta: null
    property bool loadingInfo: false

    property bool copiedLogsToast: false
    property string confirmRemovePkg: ""

    // =========================================================================
    // Persistent Index & Metadata Cache
    // =========================================================================
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")
    readonly property string indexFilePath: cacheDir + "/mirai/pkg-index.tsv"

    property var pkgIndexList: []
    property var pkgByName: ({})
    property var infoCache: ({})
    property bool isIndexing: false
    property bool isSyncingIndex: false
    property bool isSearchingOnline: false
    property bool _pendingOnlineRestart: false
    property bool _pendingInfoRestart: false
    property int _searchGen: 0

    ListModel {
        id: resultsModel
    }

    // Reusable M3 pill button matching Mirai SettingsActionButton
    component PkgButton: Rectangle {
        id: btnRoot

        property string text: ""
        property string iconName: ""
        property string variant: "neutral" // "neutral" | "accent" | "danger"
        property bool compact: false
        property bool interactive: true

        signal clicked()

        readonly property color toneColor: {
            if (variant === "accent") return ThemeService.accent;
            if (variant === "danger") return ThemeService.danger;
            return ThemeService.fgBright;
        }

        implicitWidth: btnRow.implicitWidth + (compact ? 20 : 24)
        implicitHeight: compact ? Fonts.scale(30) : Fonts.scale(34)
        radius: 9
        opacity: interactive ? 1.0 : 0.52

        color: {
            if (interactive && btnMouse.containsMouse) {
                if (variant === "danger") return ThemeService.withAlpha(ThemeService.danger, 0.22);
                if (variant === "accent") return ThemeService.withAlpha(ThemeService.accent, 0.22);
                return ThemeService.surface;
            }
            if (variant === "accent") return ThemeService.withAlpha(ThemeService.accent, 0.14);
            if (variant === "danger") return ThemeService.withAlpha(ThemeService.danger, 0.14);
            return ThemeService.bgDarker;
        }

        border.color: {
            if (variant === "accent") return ThemeService.withAlpha(ThemeService.accent, 0.48);
            if (variant === "danger") return ThemeService.withAlpha(ThemeService.danger, 0.48);
            return ThemeService.withAlpha(ThemeService.border, 0.5);
        }
        border.width: 1

        Behavior on color {
            ColorAnimation { duration: Motion.short3 }
        }

        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: 6

            MiraiIcon {
                visible: btnRoot.iconName.length > 0
                name: btnRoot.iconName
                size: btnRoot.compact ? Fonts.scale(15) : Fonts.scale(16)
                color: btnRoot.variant === "neutral"
                    ? (btnMouse.containsMouse ? ThemeService.fgBright : ThemeService.fg)
                    : btnRoot.toneColor
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: btnRoot.text.length > 0
                text: btnRoot.text
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeSmall
                font.weight: btnRoot.variant === "accent" ? Fonts.weightSemiBold : Fonts.weightMedium
                color: btnRoot.variant === "neutral" ? ThemeService.fg : btnRoot.toneColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            enabled: btnRoot.interactive
            hoverEnabled: true
            cursorShape: btnRoot.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mouse => {
                mouse.accepted = true;
                btnRoot.clicked();
            }
        }
    }

    // =========================================================================
    // Window Lifecycle & Navigation
    // =========================================================================
    function openWindow(initialQuery) {
        const wasOpen = root.isOpen;
        if (typeof initialQuery === "string" && initialQuery.trim().length > 0) {
            root.searchQuery = initialQuery.trim();
            root.activeView = "browse";
        }
        root.isOpen = true;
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
        const item = windowLoader.item;
        if (item && item.searchField) {
            item.searchField.forceActiveFocus();
        }
    }

    function showBrowse() {
        root.confirmRemovePkg = "";
        root.activeView = "browse";
    }

    function showDetail() {
        root._prevView = "browse";
        root.confirmRemovePkg = "";
        root.activeView = "detail";
    }

    function showLogs() {
        if (root.activeView !== "logs") {
            root._prevView = root.activeView;
            root.activeView = "logs";
        }
    }

    function goBack() {
        root.confirmRemovePkg = "";
        if (root.activeView === "logs") {
            root.activeView = (root._prevView && root._prevView !== "logs") ? root._prevView : "browse";
        } else if (root.activeView === "detail") {
            root.activeView = "browse";
        }
    }

    // =========================================================================
    // IPC & Service Connections
    // =========================================================================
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
    // Index Sync & Local File Loader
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
            const parsed = PackageModel.parsePackageIndex(text());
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
    // Search & Result Filtering
    // =========================================================================
    function refreshResults() {
        root._searchGen += 1;
        onlineSearchDebounce.stop();
        if (onlineSearchProc.running) {
            onlineSearchProc.running = false;
        }
        root.isSearchingOnline = false;

        const q = root.searchQuery.trim();
        const matches = PackageModel.filterPackages(
            root.pkgIndexList,
            root.pkgByName,
            q,
            PackageService.installedMap,
            PackageService.installedList,
            root.sourceFilter,
            root.sourceFilter === "installed" ? 250 : 120
        );

        resultsModel.clear();
        for (let i = 0; i < matches.length; i++) {
            const item = matches[i];
            resultsModel.append({
                name: item.name,
                source: item.source,
                repo: item.repo,
                version: item.version || "",
                description: item.description || "",
                category: item.category || ""
            });
        }

        if (q.length >= 3 && root.sourceFilter !== "installed") {
            onlineSearchDebounce.restart();
        }
    }

    Timer {
        id: onlineSearchDebounce
        interval: 320
        repeat: false
        onTriggered: {
            const q = root.searchQuery.trim();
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
                    const item = JSON.parse(line);
                    if (!item || !item.name || item.gen !== root._searchGen) return;
                    if (root.sourceFilter === "official" && item.source !== "official") return;
                    if (root.sourceFilter === "aur" && item.source !== "aur") return;

                    for (let i = 0; i < resultsModel.count; i++) {
                        if (resultsModel.get(i).name === item.name) {
                            if (item.description) {
                                resultsModel.setProperty(i, "description", item.description);
                            }
                            if (item.version && !resultsModel.get(i).version) {
                                resultsModel.setProperty(i, "version", item.version);
                            }
                            if (root.selectedName === item.name && root.selectedMeta && !root.selectedMeta.description && item.description) {
                                const updated = Object.assign({}, root.selectedMeta);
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

    // =========================================================================
    // Package Selection & Metadata Inspector
    // =========================================================================
    function openPackageDetail(index) {
        if (index < 0 || index >= resultsModel.count) return;
        const row = resultsModel.get(index);
        if (!row) return;

        root.confirmRemovePkg = "";
        root.selectedName = row.name;
        root.selectedSource = row.source || "official";
        root.selectedRepo = row.repo || row.source || "official";
        root.selectedVersion = row.version || "";

        const cacheKey = root.selectedSource + ":" + root.selectedName;
        if (root.infoCache[cacheKey]) {
            root.selectedMeta = root.infoCache[cacheKey];
            root.loadingInfo = false;
        } else {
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
        root.showDetail();
    }

    Timer {
        id: infoDebounce
        interval: 60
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
                const raw = text.trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && parsed.name) {
                        const cache = Object.assign({}, root.infoCache);
                        cache[infoProc.targetKey] = parsed;
                        root.infoCache = cache;

                        if (parsed.name === root.selectedName) {
                            root.selectedMeta = parsed;
                            if (parsed.version) root.selectedVersion = parsed.version;
                            if (parsed.repo) root.selectedRepo = parsed.repo;
                        }
                        if (parsed.description) {
                            for (let i = 0; i < resultsModel.count; i++) {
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
        const lines = [];
        for (let i = 0; i < PackageService.logModel.count; i++) {
            lines.push(PackageService.logModel.get(i).text || "");
        }
        const payload = lines.join("\n");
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
    // Floating Application Window (Matching Mirai Settings Design Theme)
    // =========================================================================
    LazyLoader {
        id: windowLoader
        active: root.isOpen

        FloatingWindow {
            id: win

            property alias searchField: filterInput

            title: "Mirai App Installer"
            implicitWidth: Fonts.scale(940)
            implicitHeight: Fonts.scale(660)
            minimumSize: Qt.size(720, 480)
            color: ThemeService.withAlpha(ThemeService.bgDarker, Appearance.elevatedOpacity)
            visible: true

            onVisibleChanged: {
                if (!visible) {
                    root.closeWindow();
                }
            }

            onClosed: {
                root.closeWindow();
            }

            Item {
                id: windowContent
                anchors.fill: parent
                focus: true

                Rectangle {
                    anchors.fill: parent
                    z: -1
                    color: ThemeService.withAlpha(ThemeService.bgDarker, Appearance.elevatedOpacity)
                }

                Shortcut {
                    enabled: root.isOpen
                    sequence: "Ctrl+F"
                    onActivated: filterInput.forceActiveFocus()
                }

                Shortcut {
                    enabled: root.isOpen
                    sequence: "/"
                    onActivated: {
                        if (!filterInput.activeFocus) {
                            filterInput.forceActiveFocus();
                        }
                    }
                }

                Shortcut {
                    enabled: root.isOpen
                    sequence: "Alt+Left"
                    onActivated: root.goBack()
                }

                Keys.onEscapePressed: event => {
                    if (root.confirmRemovePkg.length > 0) {
                        root.confirmRemovePkg = "";
                        event.accepted = true;
                    } else if (root.searchQuery.length > 0 || filterInput.activeFocus) {
                        root.searchQuery = "";
                        if (filterInput.text !== "") {
                            filterInput.text = "";
                        }
                        windowContent.forceActiveFocus();
                        event.accepted = true;
                    } else if (root.activeView !== "browse") {
                        root.goBack();
                        event.accepted = true;
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 0

                    // =========================================================
                    // Left Navigation Sidebar (Exact Mirai Settings Style)
                    // =========================================================
                    Rectangle {
                        Layout.preferredWidth: Fonts.scale(232)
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

                                        onTextChanged: {
                                            if (root.searchQuery !== text) {
                                                root.searchQuery = text;
                                                if (root.activeView !== "browse") {
                                                    root.activeView = "browse";
                                                }
                                                root.refreshResults();
                                            }
                                        }

                                        Connections {
                                            target: root
                                            function onSearchQueryChanged() {
                                                if (filterInput.text !== root.searchQuery) {
                                                    filterInput.text = root.searchQuery;
                                                }
                                            }
                                        }

                                        Keys.onReturnPressed: {
                                            if (root.activeView !== "browse") {
                                                root.activeView = "browse";
                                            }
                                            if (onlineSearchDebounce.running) {
                                                onlineSearchDebounce.stop();
                                                onlineSearchDebounce.triggered();
                                            }
                                        }

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Search Packages"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeDefault
                                            color: ThemeService.fgMuted
                                            visible: filterInput.text.length === 0
                                        }
                                    }

                                    Rectangle {
                                        visible: filterInput.text.length > 0
                                        Layout.preferredWidth: Fonts.scale(18)
                                        Layout.preferredHeight: Fonts.scale(18)
                                        radius: width / 2
                                        color: clearSearchMouse.containsMouse ? ThemeService.surface : "transparent"

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "close"
                                            size: Fonts.scale(12)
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

                            // Navigation Source Scopes
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: [
                                        { id: "all", label: "Discover", icon: "apps", badge: "" },
                                        { id: "official", label: "Official Repos", icon: "package", badge: "" },
                                        { id: "aur", label: "AUR", icon: "terminal", badge: "" },
                                        { id: "installed", label: "Installed", icon: "check", badge: String(PackageService.installedCount) }
                                    ]

                                    delegate: Rectangle {
                                        id: navBtn
                                        required property var modelData
                                        readonly property bool isActive: root.activeView !== "logs" && root.sourceFilter === modelData.id

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: Fonts.scale(42)
                                        radius: 11
                                        color: {
                                            if (isActive) return ThemeService.withAlpha(ThemeService.accent, 0.16);
                                            if (navMouse.containsMouse) return ThemeService.withAlpha(ThemeService.surface, 0.72);
                                            return "transparent";
                                        }

                                        Behavior on color {
                                            ColorAnimation { duration: Motion.short3 }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 11

                                            MiraiIcon {
                                                name: navBtn.modelData.icon
                                                size: Fonts.scale(20)
                                                color: navBtn.isActive ? ThemeService.accent : ThemeService.fgMuted
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: navBtn.modelData.label
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeBase
                                                font.weight: navBtn.isActive ? Fonts.weightSemiBold : Fonts.weightMedium
                                                color: navBtn.isActive ? ThemeService.fgBright : ThemeService.fg
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                visible: navBtn.modelData.badge.length > 0
                                                text: navBtn.modelData.badge
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeXs
                                                color: navBtn.isActive ? ThemeService.accent : ThemeService.fgMuted
                                            }
                                        }

                                        MouseArea {
                                            id: navMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.sourceFilter = navBtn.modelData.id;
                                                root.showBrowse();
                                                root.refreshResults();
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Subtle Sidebar Footer Separator
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: ThemeService.withAlpha(ThemeService.border, 0.25)
                            }

                            // Bottom Sidebar Utilities (Logs & Sync Index)
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                // Console / Operation Log Nav Item
                                Rectangle {
                                    id: logsNavBtn
                                    readonly property bool isActive: root.activeView === "logs"
                                    readonly property bool hasStatus: PackageService.isBusy || PackageService.installSuccess || PackageService.installFailed

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Fonts.scale(42)
                                    radius: 11
                                    color: {
                                        if (isActive) return ThemeService.withAlpha(ThemeService.accent, 0.16);
                                        if (logsNavMouse.containsMouse) return ThemeService.withAlpha(ThemeService.surface, 0.72);
                                        return "transparent";
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 11

                                        MiraiIcon {
                                            name: PackageService.isBusy ? "spinner" : "terminal"
                                            size: Fonts.scale(19)
                                            color: {
                                                if (PackageService.isBusy) return ThemeService.accent;
                                                if (PackageService.installSuccess) return ThemeService.success;
                                                if (PackageService.installFailed) return ThemeService.danger;
                                                return logsNavBtn.isActive ? ThemeService.accent : ThemeService.fgMuted;
                                            }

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
                                            text: "Operation Log"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeBase
                                            font.weight: logsNavBtn.isActive ? Fonts.weightSemiBold : Fonts.weightMedium
                                            color: logsNavBtn.isActive ? ThemeService.fgBright : ThemeService.fg
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            visible: logsNavBtn.hasStatus
                                            Layout.preferredWidth: 7
                                            Layout.preferredHeight: 7
                                            radius: 4
                                            color: PackageService.isBusy
                                                ? ThemeService.accent
                                                : (PackageService.installSuccess ? ThemeService.success : ThemeService.danger)
                                        }
                                    }

                                    MouseArea {
                                        id: logsNavMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showLogs()
                                    }
                                }

                                // Sync Index Nav Item
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Fonts.scale(42)
                                    radius: 11
                                    color: syncNavMouse.containsMouse && !root.isSyncingIndex
                                        ? ThemeService.withAlpha(ThemeService.surface, 0.72)
                                        : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 11

                                        MiraiIcon {
                                            name: "refresh"
                                            size: Fonts.scale(19)
                                            color: root.isSyncingIndex ? ThemeService.accent : ThemeService.fgMuted

                                            RotationAnimation on rotation {
                                                from: 0
                                                to: 360
                                                duration: 900
                                                loops: Animation.Infinite
                                                running: root.isSyncingIndex
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.isSyncingIndex ? "Syncing Index..." : "Sync Index"
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeBase
                                            font.weight: Fonts.weightMedium
                                            color: root.isSyncingIndex ? ThemeService.accent : ThemeService.fg
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: syncNavMouse
                                        anchors.fill: parent
                                        enabled: !root.isSyncingIndex
                                        hoverEnabled: true
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: root.syncIndexNow()
                                    }
                                }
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

                            // Minimal Navigation Strip (Matches SettingsWindow Top Strip)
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
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 22
                                    anchors.rightMargin: 22
                                    spacing: 10

                                    // Back Button
                                    Rectangle {
                                        readonly property bool canGoBack: root.activeView !== "browse"

                                        Layout.preferredWidth: Fonts.scale(34)
                                        Layout.preferredHeight: Fonts.scale(30)
                                        radius: 9
                                        color: (canGoBack && backMouse.containsMouse)
                                            ? ThemeService.surface
                                            : ThemeService.withAlpha(ThemeService.bg, canGoBack ? 1.0 : 0.55)
                                        border.color: ThemeService.withAlpha(ThemeService.border, canGoBack ? 0.45 : 0.22)
                                        border.width: 1

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: "arrowLeft"
                                            size: Fonts.scale(17)
                                            color: parent.canGoBack ? ThemeService.fgBright : ThemeService.withAlpha(ThemeService.fgMuted, 0.35)
                                        }

                                        MouseArea {
                                            id: backMouse
                                            anchors.fill: parent
                                            enabled: parent.canGoBack
                                            hoverEnabled: true
                                            cursorShape: parent.canGoBack ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: root.goBack()
                                        }
                                    }

                                    Text {
                                        text: {
                                            if (root.activeView === "logs") return "Operation Log";
                                            if (root.activeView === "detail" && root.selectedName) return root.selectedName;
                                            if (root.sourceFilter === "official") return "Official Packages";
                                            if (root.sourceFilter === "aur") return "AUR Packages";
                                            if (root.sourceFilter === "installed") return "Installed Packages";
                                            return "App Installer";
                                        }
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeBase
                                        font.weight: Fonts.weightSemiBold
                                        color: ThemeService.fgBright
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    RowLayout {
                                        visible: root.isSearchingOnline || root.isIndexing
                                        spacing: 6

                                        MiraiIcon {
                                            name: "spinner"
                                            size: Fonts.scale(14)
                                            color: ThemeService.accent

                                            RotationAnimation on rotation {
                                                from: 0
                                                to: 360
                                                duration: 900
                                                loops: Animation.Infinite
                                                running: root.isSearchingOnline || root.isIndexing
                                            }
                                        }

                                        Text {
                                            text: root.isIndexing ? "Indexing..." : "Searching..."
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeXs
                                            color: ThemeService.fgMuted
                                        }
                                    }

                                    Text {
                                        visible: !root.isSearchingOnline && !root.isIndexing && root.pkgIndexList.length > 0 && root.activeView === "browse"
                                        text: root.pkgIndexList.length.toLocaleString() + " indexed"
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeXs
                                        color: ThemeService.fgMuted
                                    }
                                }
                            }

                            // =================================================
                            // Active Package Operation Status Card (only when active/done)
                            // =================================================
                            Rectangle {
                                id: statusBanner
                                readonly property bool shouldShow: PackageService.isBusy || PackageService.installSuccess || PackageService.installFailed
                                visible: shouldShow && root.activeView !== "logs"
                                Layout.fillWidth: true
                                Layout.leftMargin: 22
                                Layout.rightMargin: 22
                                Layout.bottomMargin: 14
                                implicitHeight: statusRow.implicitHeight + 22
                                radius: 15
                                color: ThemeService.bg
                                border.color: {
                                    if (PackageService.isBusy) return ThemeService.withAlpha(ThemeService.accent, 0.50);
                                    if (PackageService.installSuccess) return ThemeService.withAlpha(ThemeService.success, 0.50);
                                    return ThemeService.withAlpha(ThemeService.danger, 0.50);
                                }
                                border.width: 1

                                RowLayout {
                                    id: statusRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: Fonts.scale(34)
                                        Layout.preferredHeight: Fonts.scale(34)
                                        radius: width / 2
                                        color: PackageService.isBusy
                                            ? ThemeService.withAlpha(ThemeService.accent, 0.14)
                                            : (PackageService.installSuccess
                                                ? ThemeService.withAlpha(ThemeService.success, 0.14)
                                                : ThemeService.withAlpha(ThemeService.danger, 0.14))

                                        MiraiIcon {
                                            anchors.centerIn: parent
                                            name: PackageService.isBusy
                                                ? "spinner"
                                                : (PackageService.installSuccess ? "check" : "warning")
                                            size: Fonts.scale(18)
                                            color: PackageService.isBusy
                                                ? ThemeService.accent
                                                : (PackageService.installSuccess ? ThemeService.success : ThemeService.danger)

                                            RotationAnimation on rotation {
                                                from: 0
                                                to: 360
                                                duration: 900
                                                loops: Animation.Infinite
                                                running: PackageService.isBusy
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (PackageService.isBusy) {
                                                    return (PackageService.isRemoving ? "Removing " : "Installing ") + PackageService.activePackage + "...";
                                                }
                                                if (PackageService.installSuccess) {
                                                    return (PackageService.activeAction === "remove" ? "Removed " : "Installed ") + PackageService.activePackage;
                                                }
                                                return "Failed on " + PackageService.activePackage + " (exit code " + PackageService.activeExitCode + ")";
                                            }
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeBase
                                            font.weight: Fonts.weightSemiBold
                                            color: ThemeService.fgBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: PackageService.logModel.count > 0
                                            text: PackageService.logModel.count > 0
                                                ? (PackageService.logModel.get(PackageService.logModel.count - 1).text || "")
                                                : ""
                                            font.family: Fonts.monoFont
                                            font.pixelSize: Fonts.sizeXs
                                            color: ThemeService.fgMuted
                                            elide: Text.ElideRight
                                        }
                                    }

                                    PkgButton {
                                        text: "Logs"
                                        iconName: "terminal"
                                        compact: true
                                        onClicked: root.showLogs()
                                    }

                                    PkgButton {
                                        text: PackageService.isBusy ? "Cancel" : "Dismiss"
                                        variant: PackageService.isBusy ? "danger" : "neutral"
                                        compact: true
                                        onClicked: {
                                            if (PackageService.isBusy) {
                                                PackageService.cancelInstall();
                                            } else {
                                                PackageService.dismiss();
                                            }
                                        }
                                    }
                                }
                            }

                            // =================================================
                            // Main Content Area (Browse / Detail / Logs)
                            // =================================================
                            Item {
                                id: contentStack
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Connections {
                                    target: root
                                    function onActiveViewChanged() {
                                        viewFadeAnim.restart();
                                    }
                                }

                                NumberAnimation {
                                    id: viewFadeAnim
                                    target: contentStack
                                    property: "opacity"
                                    from: 0.0
                                    to: 1.0
                                    duration: Motion.fadeThroughEnterDuration
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.standardDecelerateCurve
                                }

                                // ---------------------------------------------
                                // VIEW 1: Package List (Browse / Search)
                                // ---------------------------------------------
                                ColumnLayout {
                                    visible: root.activeView === "browse"
                                    anchors.fill: parent
                                    anchors.leftMargin: 22
                                    anchors.rightMargin: 22
                                    anchors.bottomMargin: 20
                                    spacing: 8

                                    // Section Title Label (Matches SettingsSection)
                                    Text {
                                        Layout.leftMargin: 6
                                        text: {
                                            if (root.searchQuery.trim().length > 0) {
                                                return "Results (" + resultsModel.count + ")";
                                            }
                                            if (root.sourceFilter === "installed") {
                                                return "Installed Packages (" + resultsModel.count + ")";
                                            }
                                            return "Popular & Essential Apps";
                                        }
                                        font.family: Fonts.uiFont
                                        font.pixelSize: Fonts.sizeSm
                                        font.weight: Fonts.weightMedium
                                        color: ThemeService.fgMuted
                                    }

                                    // Single Clean Elevated Card Holding Rows
                                    Rectangle {
                                        id: listCard
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 15
                                        color: ThemeService.bg
                                        clip: true

                                        ListView {
                                            id: pkgList
                                            anchors.fill: parent
                                            clip: true
                                            model: resultsModel
                                            boundsBehavior: Flickable.StopAtBounds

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

                                                readonly property bool isInstalled: PackageService.isInstalled(name)
                                                readonly property bool isActiveTarget: PackageService.isBusy && PackageService.activePackage === name
                                                readonly property bool isAur: source === "aur"

                                                width: pkgList.width
                                                height: Math.max(Fonts.scale(56), pkgRowContent.implicitHeight + 20)
                                                color: pkgRowMouse.containsMouse
                                                    ? ThemeService.withAlpha(ThemeService.surface, 0.65)
                                                    : "transparent"

                                                Behavior on color {
                                                    ColorAnimation { duration: Motion.short3 }
                                                }

                                                MouseArea {
                                                    id: pkgRowMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.openPackageDetail(pkgRow.index)
                                                }

                                                RowLayout {
                                                    id: pkgRowContent
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.leftMargin: 16
                                                    anchors.rightMargin: 16
                                                    spacing: 12

                                                    // Circular Badge (Matching SettingsRow)
                                                    Rectangle {
                                                        Layout.preferredWidth: Fonts.scale(34)
                                                        Layout.preferredHeight: Fonts.scale(34)
                                                        radius: width / 2
                                                        color: pkgRow.isInstalled
                                                            ? ThemeService.withAlpha(ThemeService.success, 0.14)
                                                            : (pkgRow.isAur
                                                                ? ThemeService.withAlpha(ThemeService.warning, 0.14)
                                                                : ThemeService.withAlpha(ThemeService.accent, 0.14))

                                                        MiraiIcon {
                                                            anchors.centerIn: parent
                                                            name: pkgRow.isActiveTarget
                                                                ? "spinner"
                                                                : (pkgRow.isInstalled ? "check" : "package")
                                                            size: Fonts.scale(17)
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

                                                    // Package Name & Concise One-Line Subtitle
                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 2

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: pkgRow.name
                                                            font.family: Fonts.uiFont
                                                            font.pixelSize: Fonts.sizeBase
                                                            font.weight: Fonts.weightMedium
                                                            color: ThemeService.fgBright
                                                            elide: Text.ElideRight
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: {
                                                                const parts = [];
                                                                parts.push(pkgRow.isAur ? "aur" : (pkgRow.repo || "repo"));
                                                                if (pkgRow.version) parts.push(pkgRow.version);
                                                                if (pkgRow.description) parts.push(pkgRow.description);
                                                                return parts.join(" • ");
                                                            }
                                                            font.family: Fonts.uiFont
                                                            font.pixelSize: Fonts.sizeSm
                                                            color: ThemeService.fgMuted
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    // Quick Install / Installed Pill
                                                    PkgButton {
                                                        text: {
                                                            if (pkgRow.isActiveTarget) return PackageService.isRemoving ? "Removing..." : "Installing...";
                                                            if (pkgRow.isInstalled) return "Installed";
                                                            return "Install";
                                                        }
                                                        variant: pkgRow.isInstalled ? "neutral" : "accent"
                                                        compact: true
                                                        interactive: pkgRow.isInstalled || !PackageService.isBusy
                                                        onClicked: {
                                                            if (pkgRow.isInstalled) {
                                                                root.openPackageDetail(pkgRow.index);
                                                            } else {
                                                                PackageService.installPackage(pkgRow.name);
                                                            }
                                                        }
                                                    }
                                                }

                                                // Inset Hairline Divider
                                                Rectangle {
                                                    visible: pkgRow.index > 0
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.leftMargin: 16
                                                    anchors.rightMargin: 16
                                                    height: 1
                                                    color: ThemeService.withAlpha(ThemeService.border, 0.28)
                                                }
                                            }
                                        }

                                        // Empty State
                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: 10
                                            visible: resultsModel.count === 0 && !root.isIndexing
                                            width: parent.width - 48

                                            MiraiIcon {
                                                Layout.alignment: Qt.AlignHCenter
                                                name: root.isSearchingOnline ? "spinner" : "package"
                                                size: Fonts.scale(28)
                                                color: ThemeService.fgMuted
                                            }

                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: root.isSearchingOnline
                                                    ? "Searching Arch & AUR..."
                                                    : (root.searchQuery.trim().length > 0 ? "No matching packages found" : "No packages found")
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
                                                text: "Try another query, switch repository scope, or sync the package index."
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeSm
                                                color: ThemeService.fgMuted
                                            }
                                        }

                                        // Crisp Border Overlay (Matches SettingsSection)
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: listCard.radius
                                            color: "transparent"
                                            border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
                                            border.width: 1
                                            z: 10
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // VIEW 2: Package Details Page (Matches SettingsPage)
                                // ---------------------------------------------
                                ScrollView {
                                    id: detailScroll
                                    visible: root.activeView === "detail"
                                    anchors.fill: parent
                                    clip: true
                                    contentWidth: availableWidth
                                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                                    ScrollBar.vertical: ScrollBar.AsNeeded

                                    readonly property bool selInstalled: root.selectedName.length > 0 && PackageService.isInstalled(root.selectedName)
                                    readonly property bool selRunning: PackageService.isBusy && PackageService.activePackage === root.selectedName
                                    readonly property bool selAur: root.selectedSource === "aur"

                                    ColumnLayout {
                                        width: Math.min(detailScroll.availableWidth - 44, Fonts.scale(720))
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 20

                                        // Hero Summary Card (Exact SettingsHeroCard Style)
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: heroCol.implicitHeight + 44
                                            radius: 16
                                            color: ThemeService.bg
                                            border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
                                            border.width: 1

                                            ColumnLayout {
                                                id: heroCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.leftMargin: 24
                                                anchors.rightMargin: 24
                                                spacing: 10

                                                Rectangle {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    Layout.preferredWidth: Fonts.scale(56)
                                                    Layout.preferredHeight: Fonts.scale(56)
                                                    radius: width / 2
                                                    color: detailScroll.selInstalled
                                                        ? ThemeService.withAlpha(ThemeService.success, 0.14)
                                                        : (detailScroll.selAur
                                                            ? ThemeService.withAlpha(ThemeService.warning, 0.14)
                                                            : ThemeService.withAlpha(ThemeService.accent, 0.14))

                                                    MiraiIcon {
                                                        anchors.centerIn: parent
                                                        name: detailScroll.selInstalled ? "check" : "package"
                                                        size: Fonts.scale(26)
                                                        color: detailScroll.selInstalled
                                                            ? ThemeService.success
                                                            : (detailScroll.selAur ? ThemeService.warning : ThemeService.accent)
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: root.selectedName
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.sizeXl
                                                    font.weight: Fonts.weightBold
                                                    color: ThemeService.fgBright
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: {
                                                        const parts = [];
                                                        parts.push(detailScroll.selAur ? "AUR" : (root.selectedRepo || "official"));
                                                        if (root.selectedVersion) parts.push("v" + root.selectedVersion);
                                                        parts.push(detailScroll.selInstalled ? "Installed" : "Not installed");
                                                        return parts.join(" • ");
                                                    }
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.sizeSm
                                                    color: ThemeService.fgMuted
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.maximumWidth: Fonts.scale(520)
                                                    Layout.alignment: Qt.AlignHCenter
                                                    horizontalAlignment: Text.AlignHCenter
                                                    wrapMode: Text.WordWrap
                                                    text: {
                                                        if (root.selectedMeta && root.selectedMeta.description) {
                                                            return root.selectedMeta.description;
                                                        }
                                                        return root.loadingInfo ? "Loading package information..." : "No description provided.";
                                                    }
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.sizeDefault
                                                    color: (root.selectedMeta && root.selectedMeta.description)
                                                        ? ThemeService.fg
                                                        : ThemeService.fgMuted
                                                }

                                                // Clean Centered Actions Row
                                                RowLayout {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    Layout.topMargin: 6
                                                    spacing: 10

                                                    PkgButton {
                                                        iconName: detailScroll.selRunning
                                                            ? "close"
                                                            : (detailScroll.selInstalled ? "refresh" : "package")
                                                        text: {
                                                            if (detailScroll.selRunning) {
                                                                return PackageService.isRemoving ? "Cancel Removal" : "Cancel Installation";
                                                            }
                                                            if (PackageService.isBusy) {
                                                                return "Busy (" + PackageService.activePackage + ")";
                                                            }
                                                            return detailScroll.selInstalled ? "Reinstall" : "Install Package";
                                                        }
                                                        variant: detailScroll.selRunning
                                                            ? "danger"
                                                            : (detailScroll.selInstalled ? "neutral" : "accent")
                                                        interactive: !PackageService.isBusy || detailScroll.selRunning
                                                        onClicked: {
                                                            if (detailScroll.selRunning) {
                                                                PackageService.cancelInstall();
                                                            } else {
                                                                root.confirmRemovePkg = "";
                                                                PackageService.installPackage(root.selectedName);
                                                            }
                                                        }
                                                    }

                                                    PkgButton {
                                                        visible: detailScroll.selInstalled && !detailScroll.selRunning
                                                        iconName: "trash"
                                                        text: root.confirmRemovePkg === root.selectedName ? "Confirm Remove" : "Remove"
                                                        variant: "danger"
                                                        interactive: !PackageService.isBusy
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

                                        // Package Metadata Section (Matches SettingsSection + SettingsRow)
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.bottomMargin: 24
                                            spacing: 8

                                            Text {
                                                Layout.leftMargin: 6
                                                text: "Package Details"
                                                font.family: Fonts.uiFont
                                                font.pixelSize: Fonts.sizeSm
                                                font.weight: Fonts.weightMedium
                                                color: ThemeService.fgMuted
                                            }

                                            Rectangle {
                                                id: detailMetaCard
                                                Layout.fillWidth: true
                                                implicitHeight: metaRowsCol.implicitHeight
                                                radius: 15
                                                color: ThemeService.bg
                                                clip: true

                                                readonly property var metaRows: {
                                                    const m = root.selectedMeta || {};
                                                    const rows = [];
                                                    rows.push({
                                                        label: "Repository",
                                                        value: detailScroll.selAur ? "Arch User Repository (AUR)" : (m.repo || root.selectedRepo || "official"),
                                                        isLink: false
                                                    });
                                                    if (m.url) rows.push({ label: "Homepage", value: m.url, isLink: true });
                                                    if (m.licenses && m.licenses.length > 0) rows.push({ label: "License", value: m.licenses.join(", "), isLink: false });
                                                    if (m.size) rows.push({ label: "Installed Size", value: m.size, isLink: false });
                                                    if (m.maintainer) rows.push({ label: detailScroll.selAur ? "Maintainer" : "Packager", value: m.maintainer, isLink: false });
                                                    if (detailScroll.selAur && m.votes > 0) rows.push({ label: "AUR Votes", value: String(m.votes), isLink: false });
                                                    if (m.depends && m.depends.length > 0) {
                                                        let shown = m.depends.slice(0, 12).join(", ");
                                                        if (m.depends.length > 12) shown += " (+" + (m.depends.length - 12) + " more)";
                                                        rows.push({ label: "Dependencies", value: shown, isLink: false });
                                                    }
                                                    return rows;
                                                }

                                                Column {
                                                    id: metaRowsCol
                                                    width: parent.width

                                                    Repeater {
                                                        model: detailMetaCard.metaRows

                                                        delegate: Item {
                                                            id: metaItem
                                                            required property var modelData
                                                            required property int index

                                                            width: metaRowsCol.width
                                                            implicitHeight: Math.max(Fonts.scale(48), metaRowInner.implicitHeight + 22)

                                                            RowLayout {
                                                                id: metaRowInner
                                                                anchors.left: parent.left
                                                                anchors.right: parent.right
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                anchors.leftMargin: 16
                                                                anchors.rightMargin: 16
                                                                spacing: 14

                                                                Text {
                                                                    Layout.preferredWidth: Fonts.scale(116)
                                                                    text: metaItem.modelData.label
                                                                    font.family: Fonts.uiFont
                                                                    font.pixelSize: Fonts.sizeBase
                                                                    font.weight: Fonts.weightMedium
                                                                    color: ThemeService.fgMuted
                                                                }

                                                                Text {
                                                                    Layout.fillWidth: true
                                                                    text: metaItem.modelData.value
                                                                    font.family: metaItem.modelData.isLink ? Fonts.monoFont : Fonts.uiFont
                                                                    font.pixelSize: Fonts.sizeDefault
                                                                    color: metaItem.modelData.isLink ? ThemeService.accent : ThemeService.fgBright
                                                                    font.underline: metaItem.modelData.isLink && urlMouse.containsMouse
                                                                    wrapMode: Text.WrapAnywhere

                                                                    MouseArea {
                                                                        id: urlMouse
                                                                        anchors.fill: parent
                                                                        enabled: metaItem.modelData.isLink
                                                                        hoverEnabled: metaItem.modelData.isLink
                                                                        cursorShape: metaItem.modelData.isLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                                        onClicked: {
                                                                            if (metaItem.modelData.isLink) {
                                                                                Qt.openUrlExternally(metaItem.modelData.value);
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }

                                                            Rectangle {
                                                                visible: metaItem.index > 0
                                                                anchors.top: parent.top
                                                                anchors.left: parent.left
                                                                anchors.right: parent.right
                                                                anchors.leftMargin: 16
                                                                anchors.rightMargin: 16
                                                                height: 1
                                                                color: ThemeService.withAlpha(ThemeService.border, 0.28)
                                                            }
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: detailMetaCard.radius
                                                    color: "transparent"
                                                    border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
                                                    border.width: 1
                                                    z: 10
                                                }
                                            }
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // VIEW 3: Operation Console / Logs View
                                // ---------------------------------------------
                                ColumnLayout {
                                    visible: root.activeView === "logs"
                                    anchors.fill: parent
                                    anchors.leftMargin: 22
                                    anchors.rightMargin: 22
                                    anchors.bottomMargin: 22
                                    spacing: 12

                                    // Log Header Summary Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: logHeadRow.implicitHeight + 24
                                        radius: 15
                                        color: ThemeService.bg
                                        border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
                                        border.width: 1

                                        RowLayout {
                                            id: logHeadRow
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 16
                                            anchors.rightMargin: 16
                                            spacing: 12

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                Text {
                                                    text: {
                                                        if (PackageService.isBusy) {
                                                            return (PackageService.isRemoving ? "Removing " : "Installing ") + PackageService.activePackage + "...";
                                                        }
                                                        if (PackageService.installSuccess) {
                                                            return (PackageService.activeAction === "remove" ? "Removed " : "Installed ") + PackageService.activePackage + " successfully";
                                                        }
                                                        if (PackageService.installFailed) {
                                                            return "Operation failed for " + PackageService.activePackage + " (exit code " + PackageService.activeExitCode + ")";
                                                        }
                                                        return "Package Manager Output";
                                                    }
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.sizeBase
                                                    font.weight: Fonts.weightSemiBold
                                                    color: ThemeService.fgBright
                                                }

                                                Text {
                                                    text: PackageService.logModel.count + " log line(s)"
                                                    font.family: Fonts.uiFont
                                                    font.pixelSize: Fonts.sizeSm
                                                    color: ThemeService.fgMuted
                                                }
                                            }

                                            PkgButton {
                                                visible: PackageService.logModel.count > 0
                                                iconName: "clipboard"
                                                text: root.copiedLogsToast ? "Copied" : "Copy Logs"
                                                compact: true
                                                onClicked: root.copyAllLogs()
                                            }

                                            PkgButton {
                                                iconName: PackageService.isBusy ? "close" : "trash"
                                                text: PackageService.isBusy ? "Cancel" : "Clear"
                                                variant: PackageService.isBusy ? "danger" : "neutral"
                                                compact: true
                                                interactive: PackageService.isBusy || PackageService.logModel.count > 0
                                                onClicked: {
                                                    if (PackageService.isBusy) {
                                                        PackageService.cancelInstall();
                                                    } else {
                                                        PackageService.dismiss();
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Scrollable Log Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 15
                                        color: ThemeService.bg
                                        border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
                                        border.width: 1
                                        clip: true

                                        ListView {
                                            id: logListView
                                            anchors.fill: parent
                                            anchors.margins: 14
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
                                                width: logListView.width - 8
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
                                            text: "No package operations recorded in this session."
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeDefault
                                            color: ThemeService.fgMuted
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
