pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Scope {
    id: root

    readonly property string storagePath: Quickshell.env("HOME") + "/.local/state/mirai/shelf-items.json"

    signal openRequested()
    property bool isOpen: false
    property ListModel items: ListModel { id: shelfModel }
    readonly property int count: items.count
    property int selectedCount: 0
    property int lastSelectedIndex: -1

    onIsOpenChanged: {
        if (!root.isOpen) {
            root.clearSelection();
        }
    }

    function updateSelectedCount() {
        var c = 0;
        for (var i = 0; i < items.count; i++) {
            if (items.get(i).selected) c++;
        }
        root.selectedCount = c;
    }

    // =========================================================================
    // URI Normalization & Semantic Category Resolution
    // =========================================================================
    function normalizeUrl(rawUrl) {
        if (!rawUrl) return "";
        var str = String(rawUrl).trim();
        if (!str) return "";

        var home = Quickshell.env("HOME") || "";
        var pwd = Quickshell.env("PWD") || home;

        // Strip enclosing quotes
        str = str.replace(/^['"]+|['"]+$/g, "").trim();

        // Expand ~
        if (str.startsWith("~")) {
            str = home + str.slice(1);
        }

        if (str.startsWith("file://")) {
            if (!str.startsWith("file:///")) {
                str = "file:///" + str.slice(7).replace(/^\/+/, "");
            }
        } else if (str.startsWith("/")) {
            str = "file://" + str;
        } else {
            // Relative path
            str = "file://" + pwd + "/" + str;
        }
        return str.replace(/[\r\n]+$/, "");
    }

    function isImageFile(filename) {
        return /\.(png|jpe?g|webp|gif|svg|avif|bmp|ico)$/i.test(filename);
    }

    function resolveFileCategory(cleanPath, filename) {
        var ext = "";
        var dotIdx = filename.lastIndexOf(".");
        if (dotIdx !== -1) {
            ext = filename.slice(dotIdx + 1).toLowerCase();
        }
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "avif", "bmp"].indexOf(ext) !== -1) return "image";
        if (["mp4", "mkv", "webm", "avi", "mov", "flv"].indexOf(ext) !== -1) return "video";
        if (["mp3", "flac", "wav", "ogg", "m4a", "opus", "aac"].indexOf(ext) !== -1) return "audio";
        if (["zip", "tar", "gz", "bz2", "xz", "7z", "rar", "zst"].indexOf(ext) !== -1) return "archive";
        if (["pdf"].indexOf(ext) !== -1) return "pdf";
        if (["sh", "bash", "zsh", "py", "js", "ts", "qml", "json", "toml", "c", "cpp", "rs", "html", "css", "lua"].indexOf(ext) !== -1) return "code";
        if (["txt", "md", "doc", "docx", "odt", "rtf", "conf", "log"].indexOf(ext) !== -1) return "document";
        if (cleanPath && (cleanPath.indexOf("/bin/") !== -1 || ["makefile", "dockerfile", "gemfile", "vagrantfile"].indexOf(filename.toLowerCase()) !== -1)) return "code";
        return "folder";
    }

    function resolveFastXdgIcon(cleanPath, filename, isImg) {
        if (isImg) return "image-x-generic";
        var lower = (filename || "").toLowerCase();
        var dotIdx = lower.lastIndexOf(".");
        var ext = (dotIdx !== -1) ? lower.slice(dotIdx + 1) : "";

        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "avif", "bmp", "ico", "tiff"].indexOf(ext) !== -1) return "image-x-generic";
        if (["mp4", "mkv", "webm", "avi", "mov", "flv", "wmv", "m4v"].indexOf(ext) !== -1) return "video-x-generic";
        if (["mp3", "flac", "wav", "ogg", "m4a", "opus", "aac", "wma"].indexOf(ext) !== -1) return "audio-x-generic";
        if (["zip", "tar", "gz", "bz2", "xz", "7z", "rar", "zst", "tgz", "tbz2"].indexOf(ext) !== -1) return "package-x-generic";
        if (ext === "pdf") return "application-pdf";
        if (["md", "markdown"].indexOf(ext) !== -1) return "text-markdown";
        if (["doc", "docx", "odt", "rtf", "pages"].indexOf(ext) !== -1) return "x-office-document";
        if (["xls", "xlsx", "ods", "csv"].indexOf(ext) !== -1) return "x-office-spreadsheet";
        if (["ppt", "pptx", "odp", "key"].indexOf(ext) !== -1) return "x-office-presentation";
        if (["sh", "bash", "zsh", "fish"].indexOf(ext) !== -1) return "text-x-script";
        if (["html", "htm"].indexOf(ext) !== -1) return "text-html";
        if (["py", "js", "ts", "jsx", "tsx", "qml", "json", "toml", "yaml", "yml", "c", "cpp", "h", "hpp", "rs", "go", "java", "lua", "php", "css", "scss"].indexOf(ext) !== -1) return "text-x-script";
        if (["txt", "conf", "config", "ini", "log"].indexOf(ext) !== -1) return "text-x-generic";
        if (["iso", "img", "bin", "deb", "rpm", "pkg"].indexOf(ext) !== -1) return "package-x-generic";
        if (["makefile", "dockerfile", "gemfile", "vagrantfile"].indexOf(lower) !== -1) return "text-x-script";
        if (!ext || (cleanPath && cleanPath.endsWith("/"))) return "folder";
        return "text-x-generic";
    }

    function resolveFileIcon(cleanPath, filename) {
        var ext = "";
        var dotIdx = filename.lastIndexOf(".");
        if (dotIdx !== -1) {
            ext = filename.slice(dotIdx + 1).toLowerCase();
        }
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "avif", "bmp"].indexOf(ext) !== -1) return "wallpaper";
        if (["mp4", "mkv", "webm", "avi", "mov", "flv"].indexOf(ext) !== -1) return "movie";
        if (["mp3", "flac", "wav", "ogg", "m4a", "opus", "aac"].indexOf(ext) !== -1) return "music";
        if (["zip", "tar", "gz", "bz2", "xz", "7z", "rar", "zst"].indexOf(ext) !== -1) return "archive";
        if (["pdf"].indexOf(ext) !== -1) return "document";
        if (["sh", "bash", "zsh", "py", "js", "ts", "qml", "json", "toml", "c", "cpp", "rs", "html", "css", "lua"].indexOf(ext) !== -1) return "terminal";
        if (["txt", "md", "doc", "docx", "odt", "rtf", "conf", "log"].indexOf(ext) !== -1) return "document";
        if (cleanPath && (cleanPath.indexOf("/bin/") !== -1 || ["makefile", "dockerfile", "gemfile", "vagrantfile"].indexOf(filename.toLowerCase()) !== -1)) return "terminal";
        return "folder";
    }

    // =========================================================================
    // Async GIO process for querying native XDG MIME icons matching Nautilus
    // =========================================================================
    property var pendingGioQueue: []

    property Process gioProc: Process {
        id: gioProc
        stdout: SplitParser {
            splitMarker: ""
            onRead: text => {
                var raw = text.trim();
                if (raw) {
                    var blocks = raw.split("uri: ");
                    for (var b = 0; b < blocks.length; b++) {
                        var blk = blocks[b].trim();
                        if (!blk) continue;
                        var firstLine = blk.split("\n")[0].trim();
                        var m = blk.match(/standard::icon:\s*([^\n]+)/);
                        if (m && m[1]) {
                            var cands = m[1].split(",");
                            var chosen = "";
                            for (var c = 0; c < cands.length; c++) {
                                var cand = cands[c].trim();
                                if (cand.indexOf("-symbolic") === -1 && cand.length > 0) {
                                    chosen = cand;
                                    break;
                                }
                            }
                            if (!chosen && cands.length > 0) {
                                chosen = cands[0].trim().replace(/-symbolic$/, "");
                            }
                            if (chosen === "inode-directory") chosen = "folder";
                            if (chosen) {
                                for (var i = 0; i < shelfModel.count; i++) {
                                    var it = shelfModel.get(i);
                                    if (it.filePath === firstLine || it.filePath === ("file://" + firstLine)) {
                                        shelfModel.setProperty(i, "iconName", chosen);
                                        break;
                                    }
                                }
                            }
                        }
                    }
                }

                if (root.pendingGioQueue.length > 0) {
                    var nextBatch = root.pendingGioQueue.slice();
                    root.pendingGioQueue = [];
                    root.executeGioQuery(nextBatch);
                }
            }
        }
    }

    function queueGioQuery(uris) {
        if (!uris || uris.length === 0) return;
        if (gioProc.running) {
            for (var i = 0; i < uris.length; i++) {
                if (root.pendingGioQueue.indexOf(uris[i]) === -1) {
                    root.pendingGioQueue.push(uris[i]);
                }
            }
        } else {
            root.executeGioQuery(uris);
        }
    }

    function executeGioQuery(uris) {
        if (!uris || uris.length === 0) return;
        var paths = [];
        for (var i = 0; i < uris.length; i++) {
            var p = decodeURIComponent(uris[i].replace(/^file:\/\//, ""));
            if (p && paths.indexOf(p) === -1) {
                paths.push(p);
            }
        }
        if (paths.length === 0) return;
        gioProc.command = ["gio", "info", "-a", "standard::icon"].concat(paths);
        gioProc.running = true;
    }

    // =========================================================================
    // Native FileView Persistence Store
    // =========================================================================
    property FileView storageFile: FileView {
        id: view
        path: root.storagePath
        watchChanges: false
        atomicWrites: true

        onLoaded: {
            try {
                var text = view.text();
                if (text && text.trim().length > 0) {
                    var parsed = JSON.parse(text);
                    if (Array.isArray(parsed)) {
                        shelfModel.clear();
                        var uris = [];
                        for (var i = 0; i < parsed.length; i++) {
                            var p = parsed[i];
                            var fp = p.filePath || p.url || (p.cleanPath ? ("file://" + p.cleanPath) : "");
                            var fn = p.fileName || p.filename || "";
                            var isImg = (p.isImage !== undefined) ? Boolean(p.isImage) : root.isImageFile(fn);
                            var icon = p.iconName || p.xdgIcon || root.resolveFastXdgIcon(fp, fn, isImg);
                            var cat = p.fileCategory || p.category || root.resolveFileCategory(fp, fn);

                            shelfModel.append({
                                filePath: fp,
                                fileName: fn,
                                isImage: isImg,
                                iconName: icon,
                                fileCategory: cat,
                                selected: false
                            });
                            if (fp) uris.push(fp);
                        }
                        root.updateSelectedCount();
                        if (uris.length > 0) root.queueGioQuery(uris);
                    }
                }
            } catch (e) { }
        }
        onLoadFailed: {
            view.setText("[]");
        }
    }

    function saveShelf() {
        var arr = [];
        for (var i = 0; i < shelfModel.count; i++) {
            var it = shelfModel.get(i);
            arr.push({
                filePath: it.filePath,
                fileName: it.fileName,
                isImage: Boolean(it.isImage),
                iconName: it.iconName,
                fileCategory: it.fileCategory
            });
        }
        view.setText(JSON.stringify(arr, null, 2));
    }

    property Timer saveTimer: Timer {
        interval: 300
        repeat: false
        onTriggered: root.saveShelf()
    }

    function hasUrl(cleanUrl) {
        for (var i = 0; i < items.count; i++) {
            if (items.get(i).filePath === cleanUrl) return true;
        }
        return false;
    }

    // =========================================================================
    // Item Actions & Parity Methods
    // =========================================================================
    function addUrl(rawUrl) {
        var cleanUrl = root.normalizeUrl(rawUrl);
        if (!cleanUrl) return false;
        if (root.hasUrl(cleanUrl)) return false;

        var unquoted = decodeURIComponent(cleanUrl.replace(/^file:\/\//, ""));
        var name = unquoted.split("/").pop() || unquoted;
        var isImg = root.isImageFile(name);
        var iconName = root.resolveFastXdgIcon(cleanUrl, name, isImg);
        var category = root.resolveFileCategory(cleanUrl, name);

        items.insert(0, {
            filePath: cleanUrl,
            fileName: name,
            isImage: isImg,
            iconName: iconName,
            fileCategory: category,
            selected: false
        });
        root.updateSelectedCount();
        root.queueGioQuery([cleanUrl]);
        saveTimer.restart();
        return true;
    }

    function addUrls(urlList) {
        if (!urlList) return false;
        var addedAny = false;
        var addedUris = [];
        for (var i = 0; i < urlList.length; i++) {
            var item = urlList[i];
            var urlStr = (item && item.toString) ? item.toString() : String(item || "");
            if (urlStr.trim().length > 0) {
                var cleanUrl = root.normalizeUrl(urlStr);
                if (cleanUrl && !root.hasUrl(cleanUrl)) {
                    var unquoted = decodeURIComponent(cleanUrl.replace(/^file:\/\//, ""));
                    var name = unquoted.split("/").pop() || unquoted;
                    var isImg = root.isImageFile(name);
                    var iconName = root.resolveFastXdgIcon(cleanUrl, name, isImg);
                    var category = root.resolveFileCategory(cleanUrl, name);

                    items.insert(i, {
                        filePath: cleanUrl,
                        fileName: name,
                        isImage: isImg,
                        iconName: iconName,
                        fileCategory: category,
                        selected: false
                    });
                    addedUris.push(cleanUrl);
                    addedAny = true;
                }
            }
        }
        if (addedAny) {
            root.updateSelectedCount();
            root.queueGioQuery(addedUris);
            saveTimer.restart();
        }
        return addedAny;
    }

    function add(rawPath) {
        return addUrl(rawPath);
    }

    function removeAt(index) {
        if (index >= 0 && index < items.count) {
            items.remove(index);
            if (root.lastSelectedIndex >= items.count) {
                root.lastSelectedIndex = items.count - 1;
            }
            root.updateSelectedCount();
            saveTimer.restart();
        }
    }

    function clear() {
        items.clear();
        root.lastSelectedIndex = -1;
        root.selectedCount = 0;
        saveTimer.restart();
    }

    function setSelected(index, val) {
        if (index >= 0 && index < items.count) {
            items.setProperty(index, "selected", !!val);
            root.updateSelectedCount();
        }
    }

    function selectAll() {
        for (var i = 0; i < items.count; i++) {
            items.setProperty(i, "selected", true);
        }
        root.updateSelectedCount();
    }

    function clearSelection() {
        for (var i = 0; i < items.count; i++) {
            items.setProperty(i, "selected", false);
        }
        root.lastSelectedIndex = -1;
        root.updateSelectedCount();
    }

    function toggleItem(index) {
        if (index < 0 || index >= items.count) return;
        var cur = !!items.get(index).selected;
        items.setProperty(index, "selected", !cur);
        root.lastSelectedIndex = index;
        root.updateSelectedCount();
    }

    function toggleSelection(index, modifiers) {
        if (index < 0 || index >= items.count) return;
        var isShift = !!(modifiers & Qt.ShiftModifier);
        var isCtrl = !!(modifiers & Qt.ControlModifier);

        if (isShift && root.lastSelectedIndex >= 0 && root.lastSelectedIndex < items.count) {
            var start = Math.min(root.lastSelectedIndex, index);
            var end = Math.max(root.lastSelectedIndex, index);
            if (!isCtrl) {
                for (var i = 0; i < items.count; i++) {
                    items.setProperty(i, "selected", i >= start && i <= end);
                }
            } else {
                for (var j = start; j <= end; j++) {
                    items.setProperty(j, "selected", true);
                }
            }
        } else if (isCtrl) {
            var cur = !!items.get(index).selected;
            items.setProperty(index, "selected", !cur);
            root.lastSelectedIndex = index;
        } else {
            if (root.selectedCount > 0) {
                var curState = !!items.get(index).selected;
                items.setProperty(index, "selected", !curState);
            } else {
                for (var k = 0; k < items.count; k++) {
                    items.setProperty(k, "selected", k === index);
                }
            }
            root.lastSelectedIndex = index;
        }
        root.updateSelectedCount();
    }

    function removeSelected() {
        for (var i = items.count - 1; i >= 0; i--) {
            if (items.get(i).selected) {
                items.remove(i);
            }
        }
        root.lastSelectedIndex = -1;
        root.updateSelectedCount();
        saveTimer.restart();
    }

    function getSelectedUris() {
        var uris = [];
        for (var i = 0; i < items.count; i++) {
            var it = items.get(i);
            if (it.selected) {
                uris.push(it.filePath);
            }
        }
        return uris;
    }

    function getSelectedItems() {
        var list = [];
        for (var i = 0; i < items.count; i++) {
            var it = items.get(i);
            if (it.selected) {
                list.push({
                    index: i,
                    filePath: it.filePath,
                    fileName: it.fileName,
                    isImage: it.isImage,
                    iconName: it.iconName || root.resolveFastXdgIcon(it.filePath, it.fileName, it.isImage),
                    fileCategory: it.fileCategory || "folder"
                });
            }
        }
        return list;
    }

    function openFile(cleanPath) {
        if (!cleanPath) return;
        Quickshell.execDetached(["xdg-open", cleanPath]);
    }

    function copyToClipboard(cleanPath) {
        if (!cleanPath) return;
        Quickshell.execDetached(["wl-copy", cleanPath]);
    }

    function open() {
        if (!root.isOpen) {
            root.isOpen = true;
        } else {
            root.openRequested();
        }
    }

    function close() {
        root.isOpen = false;
    }

    function toggle() {
        root.isOpen = !root.isOpen;
        if (root.isOpen) root.openRequested();
    }

    // =========================================================================
    // IPC Targets (both 'shelf' and 'qshelf' for complete compatibility)
    // =========================================================================
    IpcHandler {
        target: "shelf"

        function toggle(): string {
            root.toggle();
            return root.isOpen ? "open" : "closed";
        }

        function open(): string {
            root.open();
            return "open";
        }

        function close(): string {
            root.close();
            return "closed";
        }

        function add(path: string): string {
            return root.addUrl(path) ? "added" : "exists";
        }

        function remove(index: string): string {
            var idx = parseInt(index);
            if (!isNaN(idx)) root.removeAt(idx);
            return "ok";
        }

        function clear(): string {
            root.clear();
            return "cleared";
        }

        function count(): string {
            return String(root.items.count);
        }

        function list(): string {
            var arr = [];
            for (var i = 0; i < root.items.count; i++) {
                arr.push(root.items.get(i));
            }
            return JSON.stringify(arr);
        }

        function selectAll(): string {
            root.selectAll();
            return "ok";
        }

        function clearSelection(): string {
            root.clearSelection();
            return "ok";
        }

        function toggleItem(indexStr: string): string {
            var idx = parseInt(indexStr);
            if (!isNaN(idx)) root.toggleItem(idx);
            return "ok";
        }

        function removeSelected(): string {
            root.removeSelected();
            return "ok";
        }

        function selectedCount(): string {
            return String(root.selectedCount);
        }

        function selectedUris(): string {
            return JSON.stringify(root.getSelectedUris());
        }

        function ping(): string {
            return "pong";
        }
    }

    IpcHandler {
        target: "qshelf"

        function toggle(): string { root.toggle(); return root.isOpen ? "open" : "closed"; }
        function open(): string { root.open(); return "open"; }
        function close(): string { root.close(); return "closed"; }
        function clear(): string { root.clear(); return "cleared"; }
        function count(): string { return String(root.items.count); }
        function list(): string { return JSON.stringify(root.getSelectedItems()); }
        function remove(indexStr: string): string { var idx = parseInt(indexStr); if (!isNaN(idx)) root.removeAt(idx); return "ok"; }
        function removeSelected(): string { root.removeSelected(); return "ok"; }
        function selectAll(): string { root.selectAll(); return "ok"; }
        function toggleItem(indexStr: string): string { var idx = parseInt(indexStr); if (!isNaN(idx)) root.toggleItem(idx); return "ok"; }
        function clearSelection(): string { root.clearSelection(); return "ok"; }
        function selectedCount(): string { return String(root.selectedCount); }
        function selectedUris(): string { return JSON.stringify(root.getSelectedUris()); }
        function add(path: string): string { return root.addUrl(path) ? "added" : "exists"; }
    }
}
