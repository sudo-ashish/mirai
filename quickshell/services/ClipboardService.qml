pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string storagePath: {
        var rt = Quickshell.env("XDG_RUNTIME_DIR");
        if (rt && rt.length > 0) return rt + "/mirai/clipboard-history.json";
        return Quickshell.env("HOME") + "/.local/state/mirai/clipboard-history.json";
    }

    property bool isOpen: false
    property ListModel items: ListModel { id: clipboardModel }
    readonly property int count: items.count

    signal openRequested()

    function open() {
        root.isOpen = true;
        root.openRequested();
    }

    function close() {
        root.isOpen = false;
    }

    function toggle() {
        root.isOpen = !root.isOpen;
        if (root.isOpen) root.openRequested();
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
                        clipboardModel.clear();
                        for (var i = 0; i < parsed.length; i++) {
                            clipboardModel.append(parsed[i]);
                        }
                    }
                }
            } catch (e) { }
        }
        onLoadFailed: {
            view.setText("[]");
        }
    }

    function saveHistory() {
        var arr = [];
        for (var i = 0; i < clipboardModel.count; i++) {
            var item = clipboardModel.get(i);
            arr.push({
                id: item.id,
                text: item.text,
                timestamp: item.timestamp,
                lines: item.lines,
                chars: item.chars,
                pinned: Boolean(item.pinned)
            });
        }
        view.setText(JSON.stringify(arr, null, 2));
    }

    property Timer saveTimer: Timer {
        interval: 300
        repeat: false
        onTriggered: root.saveHistory()
    }

    // =========================================================================
    // Items Manipulation & Deduplication
    // =========================================================================
    function hasItem(text) {
        for (var i = 0; i < items.count; i++) {
            if (items.get(i).text === text) return i;
        }
        return -1;
    }

    function addItem(text, timestamp, lines, chars) {
        if (!text || !text.trim()) return;
        var existingIdx = root.hasItem(text);
        var wasPinned = false;
        if (existingIdx !== -1) {
            wasPinned = Boolean(items.get(existingIdx).pinned);
            items.remove(existingIdx);
        }
        var now = timestamp || Math.floor(Date.now() / 1000);
        var l = lines || text.split("\n").length;
        var c = chars || text.length;

        // Pinned items stay at top
        var insertIdx = 0;
        if (!wasPinned) {
            for (var p = 0; p < items.count; p++) {
                if (!items.get(p).pinned) {
                    insertIdx = p;
                    break;
                }
                insertIdx = p + 1;
            }
        }

        items.insert(insertIdx, {
            id: String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
            text: text,
            timestamp: now,
            lines: l,
            chars: c,
            pinned: wasPinned
        });

        // Cap at 100 items (retaining pinned items)
        while (items.count > 100) {
            var removed = false;
            for (var k = items.count - 1; k >= 0; k--) {
                if (!items.get(k).pinned) {
                    items.remove(k);
                    removed = true;
                    break;
                }
            }
            if (!removed) break;
        }
        saveTimer.restart();
    }

    function togglePin(index) {
        if (index < 0 || index >= items.count) return false;
        var it = items.get(index);
        if (!it) return false;
        var newPinned = !it.pinned;

        var data = {
            id: it.id,
            text: it.text,
            timestamp: it.timestamp,
            lines: it.lines,
            chars: it.chars,
            pinned: newPinned
        };
        items.remove(index);

        var targetIdx = 0;
        if (!newPinned) {
            for (var p = 0; p < items.count; p++) {
                if (!items.get(p).pinned) {
                    targetIdx = p;
                    break;
                }
                targetIdx = p + 1;
            }
        }
        items.insert(targetIdx, data);
        saveTimer.restart();
        return true;
    }

    function copyItem(index) {
        if (index < 0 || index >= items.count) return false;
        var it = items.get(index);
        if (!it || !it.text) return false;

        copyToClipboard(it.text);

        var wasPinned = !!it.pinned;
        var txt = it.text;
        var ts = Math.floor(Date.now() / 1000);
        var lns = it.lines;
        var chs = it.chars;
        items.remove(index);

        var insertIdx = 0;
        if (!wasPinned) {
            for (var p = 0; p < items.count; p++) {
                if (!items.get(p).pinned) {
                    insertIdx = p;
                    break;
                }
                insertIdx = p + 1;
            }
        }

        items.insert(insertIdx, {
            id: String(Date.now()),
            text: txt,
            timestamp: ts,
            lines: lns,
            chars: chs,
            pinned: wasPinned
        });
        saveTimer.restart();
        return true;
    }

    function removeAt(index) {
        if (index >= 0 && index < items.count) {
            items.remove(index);
            saveTimer.restart();
        }
    }

    function removeItem(index) {
        removeAt(index);
    }

    function removeById(id) {
        for (var i = 0; i < items.count; i++) {
            if (items.get(i).id === id) {
                items.remove(i);
                saveTimer.restart();
                break;
            }
        }
    }

    function clear() {
        for (var i = items.count - 1; i >= 0; i--) {
            if (!items.get(i).pinned) {
                items.remove(i);
            }
        }
        saveTimer.restart();
    }

    function copyToClipboard(text) {
        if (!text) return;
        Quickshell.execDetached(["wl-copy", text]);
    }

    // =========================================================================
    // Real-Time Event-Driven Monitor Daemon Process
    // =========================================================================
    property Process _monitorProc: Process {
        id: monProc
        command: ["mirai-clipboard-monitor"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    var data = JSON.parse(line.trim());
                    if (data && data.text) {
                        root.addItem(data.text, data.timestamp, data.lines, data.chars);
                    }
                } catch (e) { }
            }
        }
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "clipboard"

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

        function list(): string {
            var arr = [];
            for (var i = 0; i < root.items.count; i++) {
                arr.push(root.items.get(i));
            }
            return JSON.stringify(arr);
        }

        function copy(text: string): string {
            root.copyToClipboard(text);
            return "copied";
        }

        function remove(id: string): string {
            root.removeById(id);
            return "ok";
        }

        function clear(): string {
            root.clear();
            return "cleared";
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        monProc.running = true;
    }
}
