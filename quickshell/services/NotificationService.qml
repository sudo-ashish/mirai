pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "NotificationLogic.js" as Logic

Scope {
    id: root

    // =========================================================================
    // DND State Bound Directly to ConfigService
    // =========================================================================
    readonly property bool doNotDisturb: ConfigService.notifications.dnd

    function toggleDnd() {
        ConfigService.setDnd(!root.doNotDisturb);
        return root.doNotDisturb;
    }

    function setDnd(val) {
        ConfigService.setDnd(val);
    }

    // =========================================================================
    // Models for Active Popups and Center History
    // =========================================================================
    property ListModel popupModel: ListModel { id: pModel }
    property ListModel historyModel: ListModel { id: hModel }

    readonly property int count: historyModel.count
    readonly property int popupCount: popupModel.count

    // =========================================================================
    // Clean 250ms Expiration Timer (Active only while popups exist)
    // =========================================================================
    property Timer _expiryTimer: Timer {
        interval: 250
        repeat: true
        running: pModel.count > 0
        onTriggered: {
            for (var i = pModel.count - 1; i >= 0; i--) {
                var item = pModel.get(i);
                if (item && !item.hovered && item.remainingMs > 0) {
                    var next = item.remainingMs - 250;
                    if (next <= 0) {
                        pModel.remove(i);
                    } else {
                        item.remainingMs = next;
                    }
                }
            }
        }
    }

    function setItemHovered(id, isHovered) {
        for (var i = 0; i < pModel.count; i++) {
            if (pModel.get(i).id === id) {
                pModel.setProperty(i, "hovered", Boolean(isHovered));
                break;
            }
        }
    }

    // =========================================================================
    // Native NotificationServer Receiver
    // =========================================================================
    property NotificationServer _server: NotificationServer {
        id: server
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        actionsSupported: true
        imageSupported: true
        extraHints: ["mirai-icon-key", "mirai-exec-argv", "mirai-category", "image-path"]

        onNotification: notif => {
            root.handleIncoming(notif);
        }
    }

    function handleIncoming(notif) {
        var snap = Logic.snapshotOf(notif);

        // Record in history
        hModel.insert(0, snap);
        if (hModel.count > 100) {
            hModel.remove(100, hModel.count - 100);
        }

        // Check DND
        var bypass = Logic.shouldBypassDnd(notif, NotificationUrgency.Critical);
        if (root.doNotDisturb && !bypass) {
            return;
        }

        // Add to popup model (cap at 5 simultaneous popups)
        pModel.insert(0, snap);
        if (pModel.count > 5) {
            pModel.remove(5, pModel.count - 5);
        }
    }

    // =========================================================================
    // Notification Actions
    // =========================================================================
    function dismissOne(id) {
        for (var i = 0; i < pModel.count; i++) {
            if (pModel.get(i).id === id) {
                pModel.remove(i);
                break;
            }
        }
        for (var j = 0; j < hModel.count; j++) {
            if (hModel.get(j).id === id) {
                hModel.remove(j);
                break;
            }
        }
    }

    function dismissPopup(id) {
        for (var i = 0; i < pModel.count; i++) {
            if (pModel.get(i).id === id) {
                pModel.remove(i);
                break;
            }
        }
    }

    function dismissAll() {
        pModel.clear();
        hModel.clear();
    }

    function invokeAction(id, actionId) {
        dismissOne(id);
        // Find notification in tracked notifications
        if (server.trackedNotifications && server.trackedNotifications.values) {
            var list = server.trackedNotifications.values;
            for (var i = 0; i < list.length; i++) {
                var n = list[i];
                if (n && n.id === id) {
                    if (n.actions) {
                        for (var j = 0; j < n.actions.length; j++) {
                            if (n.actions[j].identifier === actionId || (actionId === "default" && n.actions[j].identifier === "activate")) {
                                if (typeof n.actions[j].invoke === "function") {
                                    n.actions[j].invoke();
                                } else if (typeof n.actions[j].trigger === "function") {
                                    n.actions[j].trigger();
                                }
                                return;
                            }
                        }
                    }
                }
            }
        }
    }

    function invokeLast() {
        if (hModel.count > 0) {
            var first = hModel.get(0);
            invokeAction(first.id, "default");
        }
    }

    // =========================================================================
    // Test Notification Helper
    // =========================================================================
    function test(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Mirai", title || "Test Notification", body || "Testing notification system."]);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "notifications"

        function toggleDnd(): bool {
            return root.toggleDnd();
        }

        function setDnd(val: bool): string {
            root.setDnd(val);
            return "ok";
        }

        function dndState(): bool {
            return root.doNotDisturb;
        }

        function dismissAll(): string {
            root.dismissAll();
            return "ok";
        }

        function dismissOne(id: int): string {
            root.dismissOne(id);
            return "ok";
        }

        function invokeLast(): string {
            root.invokeLast();
            return "ok";
        }

        function count(): int {
            return root.count;
        }

        function show(): string {
            return "ok";
        }

        function test(title: string, body: string): string {
            root.test(title, body);
            return "sent";
        }

        function ping(): string {
            return "pong";
        }
    }
}
