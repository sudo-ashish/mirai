import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

PanelWindow {
    id: root

    property bool isOpen: false
    property bool openedByAltTab: false
    property var workspacesSnapshot: []
    property int selectedIndex: 0
    property int openedFromWorkspaceId: -1
    property real animProgress: 0.0

    readonly property int count: root.workspacesSnapshot ? root.workspacesSnapshot.length : 0

    screen: {
        if (!Quickshell.screens || Quickshell.screens.length === 0) return null;
        var foc = Hyprland.focusedMonitor;
        if (foc && foc.name) {
            for (var i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === foc.name) {
                    return Quickshell.screens[i];
                }
            }
        }
        return Quickshell.screens[0];
    }

    readonly property real screenW: (root.screen && root.screen.width > 0) ? root.screen.width : 1920
    readonly property real screenH: (root.screen && root.screen.height > 0) ? root.screen.height : 1080
    readonly property int cardSpacing: Appearance.spacingLarge
    readonly property int menuPadding: Appearance.paddingLarge + 2
    readonly property int framePadding: Appearance.spacingSmall
    readonly property int maxColsPerRow: Math.max(1, Math.min(4, Math.floor((root.screenW * 0.88 - root.menuPadding * 2 + root.cardSpacing) / (348 + root.cardSpacing))))
    readonly property int cols: Math.max(1, Math.min(Math.max(1, root.count), root.maxColsPerRow))
    readonly property int rowsCount: Math.max(1, Math.ceil(Math.max(1, root.count) / root.cols))
    readonly property real rowScale: Math.min(1.0, (root.screenH * 0.80 - root.menuPadding * 2 - Math.max(0, root.rowsCount - 1) * root.cardSpacing) / Math.max(1, root.rowsCount * 206))
    readonly property int cardHeight: Math.max(110, Math.round(196 * root.rowScale))

    readonly property var rowChunks: {
        var chunks = [];
        var list = root.workspacesSnapshot || [];
        var c = Math.max(1, root.cols);
        for (var i = 0; i < list.length; i += c) {
            var rowItems = [];
            for (var j = 0; j < c && (i + j) < list.length; j++) {
                rowItems.push({
                    globalIndex: i + j,
                    workspace: list[i + j]
                });
            }
            chunks.push(rowItems);
        }
        return chunks;
    }

    function resolveAppIcon(appClass) {
        if (!appClass || typeof appClass !== "string") return "";
        const cls = appClass.trim();
        if (cls.length === 0) return "";
        const entry = DesktopEntries.heuristicLookup(cls) || DesktopEntries.byId(cls);
        if (entry && entry.icon && entry.icon.length > 0) {
            const resolved = IconService.resolveApp(entry.icon, cls);
            if (resolved.length > 0) return resolved;
        }
        return IconService.resolveApp(cls, cls);
    }

    function _syncSnapshotWindows() {
        if (!root.isOpen || !root.workspacesSnapshot || root.workspacesSnapshot.length === 0) return;
        var fresh = HyprlandService.activeWorkspacesWithApps();
        if (!fresh || fresh.length === 0) return;

        var byId = {};
        for (var i = 0; i < fresh.length; i++) {
            byId[fresh[i].id] = fresh[i];
        }

        var updated = [];
        for (var j = 0; j < root.workspacesSnapshot.length; j++) {
            var cur = root.workspacesSnapshot[j];
            if (byId[cur.id]) {
                updated.push(byId[cur.id]);
            } else {
                updated.push(cur);
            }
        }
        root.workspacesSnapshot = updated;
    }

    Timer {
        id: postOpenSyncTimer
        interval: 60
        repeat: false
        onTriggered: root._syncSnapshotWindows()
    }

    function open(direction, viaAltTab) {
        var dir = (direction === undefined) ? 1 : direction;
        var list = HyprlandService.activeWorkspacesWithApps();
        if (!list || list.length === 0) {
            root.isOpen = false;
            root.openedByAltTab = false;
            root.workspacesSnapshot = [];
            HyprlandService.exitSubmap();
            return false;
        }

        if (closeAnim.running) {
            closeAnim.stop();
        }

        var focWs = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) ? Hyprland.focusedWorkspace.id : -1;
        root.openedFromWorkspaceId = focWs;
        root.workspacesSnapshot = list;
        root.openedByAltTab = Boolean(viaAltTab);

        if (list.length === 1) {
            root.selectedIndex = 0;
        } else if (list[0].id === focWs) {
            root.selectedIndex = (dir >= 0) ? 1 : (list.length - 1);
        } else {
            root.selectedIndex = (dir >= 0) ? 0 : (list.length - 1);
        }

        root.isOpen = true;
        openAnim.restart();
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
        postOpenSyncTimer.restart();
        Qt.callLater(function() {
            keyHandler.forceActiveFocus();
        });
        return true;
    }

    function step(delta, viaAltTab) {
        var d = (delta === undefined) ? 1 : delta;
        if (!root.isOpen) {
            return root.open(d >= 0 ? 1 : -1, viaAltTab);
        }
        var n = root.workspacesSnapshot ? root.workspacesSnapshot.length : 0;
        if (n <= 0) {
            root.cancel();
            return false;
        }
        root.selectedIndex = ((root.selectedIndex + d) % n + n) % n;
        return true;
    }

    function commitWorkspace(wsId) {
        if (!root.isOpen) {
            HyprlandService.exitSubmap();
            return;
        }
        var curId = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0) ? Hyprland.focusedWorkspace.id : root.openedFromWorkspaceId;
        root.isOpen = false;
        root.openedByAltTab = false;
        postOpenSyncTimer.stop();
        openAnim.stop();
        closeAnim.restart();
        HyprlandService.exitSubmap();
        if (wsId && wsId > 0 && wsId !== curId) {
            HyprlandService.switchToWorkspace(wsId);
        }
    }

    function commit() {
        if (!root.isOpen) {
            HyprlandService.exitSubmap();
            return;
        }
        var list = root.workspacesSnapshot || [];
        var item = (root.selectedIndex >= 0 && root.selectedIndex < list.length) ? list[root.selectedIndex] : null;
        root.commitWorkspace(item ? item.id : -1);
    }

    function cancel() {
        if (!root.isOpen) {
            HyprlandService.exitSubmap();
            return;
        }
        root.isOpen = false;
        root.openedByAltTab = false;
        postOpenSyncTimer.stop();
        openAnim.stop();
        closeAnim.restart();
        HyprlandService.exitSubmap();
    }

    function toggle() {
        if (root.isOpen) {
            root.cancel();
        } else {
            root.open(1, false);
        }
    }

    visible: root.isOpen || closeAnim.running
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    WlrLayershell.namespace: "mirai-workspace-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    NumberAnimation {
        id: openAnim
        target: root
        property: "animProgress"
        to: 1.0
        duration: Motion.short3
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedDecelerateCurve
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "animProgress"
        to: 0.0
        duration: Motion.short2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedAccelerateCurve
        onFinished: {
            if (!root.isOpen) {
                root.animProgress = 0.0;
                root.workspacesSnapshot = [];
            }
        }
    }

    GlobalShortcut {
        appid: "mirai"
        name: "workspace-switcher-next"
        description: "Open or cycle forward through active workspace previews"
        onPressed: root.step(1, true)
    }

    GlobalShortcut {
        appid: "mirai"
        name: "workspace-switcher-prev"
        description: "Open or cycle backward through active workspace previews"
        onPressed: root.step(-1, true)
    }

    GlobalShortcut {
        appid: "mirai"
        name: "workspace-switcher-commit"
        description: "Switch to the selected workspace preview and close"
        onPressed: root.commit()
    }

    GlobalShortcut {
        appid: "mirai"
        name: "workspace-switcher-cancel"
        description: "Close the workspace switcher without switching"
        onPressed: root.cancel()
    }

    IpcHandler {
        target: "workspaceswitcher"

        function open(): string {
            return root.open(1, false) ? "ok" : "empty";
        }

        function close(): string {
            root.cancel();
            return "ok";
        }

        function toggle(): string {
            root.toggle();
            return root.isOpen ? "open" : "closed";
        }

        function next(): string {
            return root.step(1, false) ? String(root.selectedIndex) : "empty";
        }

        function prev(): string {
            return root.step(-1, false) ? String(root.selectedIndex) : "empty";
        }

        function commit(): string {
            root.commit();
            return "ok";
        }

        function cancel(): string {
            root.cancel();
            return "ok";
        }

        function getState(): string {
            var list = root.workspacesSnapshot || [];
            var sel = (root.selectedIndex >= 0 && root.selectedIndex < list.length) ? list[root.selectedIndex] : null;
            return JSON.stringify({
                isOpen: root.isOpen,
                selectedIndex: root.selectedIndex,
                selectedWorkspaceId: sel ? sel.id : null,
                count: list.length,
                workspaces: list.map(function(ws) {
                    return {
                        id: ws.id,
                        monW: ws.monW,
                        monH: ws.monH,
                        windows: (ws.windows || []).map(function(w) {
                            var ipc = (w.toplevel && w.toplevel.lastIpcObject) ? w.toplevel.lastIpcObject : ({});
                            return {
                                address: w.address,
                                appClass: w.appClass,
                                snapAt: [w.x, w.y],
                                snapSize: [w.w, w.h],
                                liveAt: ipc.at || null,
                                liveSize: ipc.size || null
                            };
                        })
                    };
                })
            });
        }

        function ping(): string {
            return "pong";
        }
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: root.isOpen

        Keys.onPressed: function(event) {
            if (!root.isOpen) return;
            if (event.key === Qt.Key_Tab) {
                root.step(1, root.openedByAltTab);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab) {
                root.step(-1, root.openedByAltTab);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                root.step(1, root.openedByAltTab);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                root.step(-1, root.openedByAltTab);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.commit();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                root.cancel();
                event.accepted = true;
            }
        }

        Keys.onReleased: function(event) {
            if (!root.isOpen || !root.openedByAltTab) return;
            if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) {
                if (!(event.modifiers & Qt.AltModifier)) {
                    root.commit();
                    event.accepted = true;
                }
            }
        }
    }

    // Backdrop scrim: clicking outside the menu cancels without switching
    Rectangle {
        anchors.fill: parent
        color: ThemeService.withAlpha(ThemeService.bgDarker, ThemeService.scrimOpacity * 0.55)
        opacity: root.animProgress

        MouseArea {
            anchors.fill: parent
            enabled: root.isOpen
            onClicked: root.cancel()
        }
    }

    // Centered floating menu card (no text, workspace previews only)
    Rectangle {
        id: menuCard
        anchors.centerIn: parent
        width: rowsColumn.implicitWidth + (root.menuPadding * 2)
        height: rowsColumn.implicitHeight + (root.menuPadding * 2)
        radius: Appearance.launcherRadius
        color: ThemeService.withAlpha(ThemeService.bg, ThemeService.baseOpacity)
        border.width: Appearance.borderWidthThin
        border.color: ThemeService.withAlpha(ThemeService.border, 0.55)

        opacity: root.animProgress
        scale: Motion.enterZScaleStart + (1.0 - Motion.enterZScaleStart) * root.animProgress
        transformOrigin: Item.Center

        MouseArea {
            anchors.fill: parent
            onClicked: function(mouse) { mouse.accepted = true; }
        }

        Column {
            id: rowsColumn
            anchors.centerIn: parent
            spacing: root.cardSpacing

            Repeater {
                model: root.rowChunks

                delegate: Row {
                    id: rowContainer
                    required property var modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.cardSpacing

                    Repeater {
                        model: rowContainer.modelData

                        delegate: Rectangle {
                            id: wsFrame
                            required property var modelData
                            readonly property int itemIndex: modelData.globalIndex
                            readonly property var wsData: modelData.workspace
                            readonly property bool isSelected: root.selectedIndex === wsFrame.itemIndex
                            readonly property real aspect: Math.max(1.1, Math.min(2.4, (wsData.fullMonW || wsData.monW) / Math.max(1, wsData.fullMonH || wsData.monH)))
                            readonly property int previewH: root.cardHeight
                            readonly property int previewW: Math.round(previewH * aspect)

                            width: previewW + (root.framePadding * 2)
                            height: previewH + (root.framePadding * 2)
                            radius: Appearance.cardRadius + 4
                            color: wsFrame.isSelected
                                ? ThemeService.withAlpha(ThemeService.accent, 0.16)
                                : (cardMouse.containsMouse ? ThemeService.withAlpha(ThemeService.surface, 0.35) : "transparent")
                            border.width: wsFrame.isSelected ? Appearance.borderWidthThick : Appearance.borderWidthThin
                            border.color: wsFrame.isSelected
                                ? ThemeService.accent
                                : (cardMouse.containsMouse ? ThemeService.withAlpha(ThemeService.fgMuted, 0.55) : ThemeService.withAlpha(ThemeService.border, 0.35))

                            scale: wsFrame.isSelected ? 1.03 : (cardMouse.containsMouse ? 1.01 : 1.0)
                            transformOrigin: Item.Center

                            Behavior on scale {
                                NumberAnimation {
                                    duration: Motion.short3
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: Motion.short2 }
                            }
                            Behavior on color {
                                ColorAnimation { duration: Motion.short2 }
                            }

                            Item {
                                id: previewCanvas
                                anchors.centerIn: parent
                                width: wsFrame.previewW
                                height: wsFrame.previewH

                                // Clean single-pass rounded corner mask (avoids nested ShaderEffectSource artifacts)
                                Rectangle {
                                    id: previewMask
                                    anchors.fill: parent
                                    radius: Appearance.cardRadius
                                    color: "black"
                                    layer.enabled: true
                                    visible: false
                                }

                                Item {
                                    id: previewStage
                                    anchors.fill: parent
                                    layer.enabled: true
                                    layer.smooth: true
                                    layer.mipmap: true
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: previewMask
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1.0
                                    }

                                    // Fallback subtle desktop surface gradient
                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: ThemeService.bgDark }
                                            GradientStop { position: 1.0; color: ThemeService.surface }
                                        }
                                    }

                                    // Active wallpaper layer
                                    Image {
                                        id: wallpaperImg
                                        anchors.fill: parent
                                        source: WallpaperService.activeWallpaper ? ("file://" + WallpaperService.activeWallpaper) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        smooth: true
                                        mipmap: true
                                        sourceSize: Qt.size(wsFrame.previewW * 2, wsFrame.previewH * 2)
                                        visible: status === Image.Ready
                                    }

                                    // Scaled live window previews positioned within workspace bounds
                                    Repeater {
                                        model: wsFrame.wsData.windows

                                        delegate: Item {
                                            id: winItem
                                            required property var modelData
                                            readonly property var toplevel: winItem.modelData.toplevel
                                            readonly property var liveIpc: (winItem.toplevel && winItem.toplevel.lastIpcObject) ? winItem.toplevel.lastIpcObject : ({})
                                            readonly property real winX: (liveIpc.at && liveIpc.at.length >= 2) ? liveIpc.at[0] : winItem.modelData.x
                                            readonly property real winY: (liveIpc.at && liveIpc.at.length >= 2) ? liveIpc.at[1] : winItem.modelData.y
                                            readonly property real winW: (liveIpc.size && liveIpc.size.length >= 2 && liveIpc.size[0] > 0) ? liveIpc.size[0] : winItem.modelData.w
                                            readonly property real winH: (liveIpc.size && liveIpc.size.length >= 2 && liveIpc.size[1] > 0) ? liveIpc.size[1] : winItem.modelData.h
                                            readonly property bool isFullscreen: Boolean(liveIpc.fullscreen) || winItem.modelData.fullscreen
                                            readonly property int winHist: (typeof liveIpc.focusHistoryID === "number") ? liveIpc.focusHistoryID : 9999
                                            readonly property real scaleX: previewStage.width / Math.max(1, wsFrame.wsData.monW)
                                            readonly property real scaleY: previewStage.height / Math.max(1, wsFrame.wsData.monH)
                                            readonly property string liveClass: liveIpc["class"] || liveIpc.initialClass || winItem.modelData.appClass
                                            readonly property string appIconSource: root.resolveAppIcon(liveClass)

                                            // Snap small outer Hyprland gaps (<8px) cleanly to the preview edge while preserving multi-window split gaps
                                            readonly property real rawX: (winX - wsFrame.wsData.monX) * scaleX
                                            readonly property real rawY: (winY - wsFrame.wsData.monY) * scaleY
                                            readonly property real rawRight: ((winX + winW) - wsFrame.wsData.monX) * scaleX
                                            readonly property real rawBottom: ((winY + winH) - wsFrame.wsData.monY) * scaleY
                                            readonly property int snapLeft: (rawX <= 1.2) ? 0 : Math.round(rawX)
                                            readonly property int snapTop: (rawY <= 1.2) ? 0 : Math.round(rawY)
                                            readonly property int snapRight: (previewStage.width - rawRight <= 1.2) ? previewStage.width : Math.round(rawRight)
                                            readonly property int snapBottom: (previewStage.height - rawBottom <= 1.2) ? previewStage.height : Math.round(rawBottom)

                                            x: isFullscreen ? 0 : Math.max(0, snapLeft)
                                            y: isFullscreen ? 0 : Math.max(0, snapTop)
                                            width: isFullscreen ? previewStage.width : Math.max(14, Math.min(previewStage.width - x, snapRight - x))
                                            height: isFullscreen ? previewStage.height : Math.max(12, Math.min(previewStage.height - y, snapBottom - y))
                                            z: (isFullscreen ? 20000 : (liveIpc.floating ? 10000 : 0)) + Math.max(0, 9999 - winHist)
                                            clip: true

                                            ScreencopyView {
                                                id: scView
                                                anchors.fill: parent
                                                captureSource: (winItem.toplevel && (root.isOpen || closeAnim.running)) ? winItem.toplevel.wayland : null
                                                live: root.isOpen
                                                paintCursor: false
                                                visible: hasContent
                                                smooth: true
                                                layer.enabled: hasContent
                                                layer.smooth: true
                                                layer.mipmap: true
                                                layer.textureSize: Qt.size(
                                                    Math.max(1, Math.min(sourceSize.width > 0 ? sourceSize.width : 1920, Math.round(width * 3))),
                                                    Math.max(1, Math.min(sourceSize.height > 0 ? sourceSize.height : 1080, Math.round(height * 3)))
                                                )
                                            }

                                            // Fallback app icon card if screencopy frame is not yet ready
                                            Rectangle {
                                                anchors.fill: parent
                                                visible: !scView.hasContent
                                                color: ThemeService.withAlpha(ThemeService.surface, 0.94)

                                                Image {
                                                    id: fallbackAppIcon
                                                    anchors.centerIn: parent
                                                    width: Math.max(14, Math.min(36, Math.round(Math.min(parent.width, parent.height) * 0.42)))
                                                    height: width
                                                    source: winItem.appIconSource
                                                    sourceSize: Qt.size(width * 2, height * 2)
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                    smooth: true
                                                    mipmap: true
                                                    visible: winItem.appIconSource.length > 0 && status === Image.Ready
                                                }

                                                MiraiIcon {
                                                    anchors.centerIn: parent
                                                    visible: !fallbackAppIcon.visible
                                                    name: "window"
                                                    size: Math.max(12, Math.min(28, Math.round(Math.min(parent.width, parent.height) * 0.36)))
                                                    color: ThemeService.fgMuted
                                                }
                                            }

                                            // Subtle separator hairline only when multiple windows share the workspace (no active-app accent border)
                                            Rectangle {
                                                anchors.fill: parent
                                                visible: wsFrame.wsData.windows.length > 1
                                                color: "transparent"
                                                border.width: Appearance.borderWidthThin
                                                border.color: ThemeService.withAlpha(ThemeService.bgDarker, 0.65)
                                            }
                                        }
                                    }

                                    // Subtle dimming over unselected cards so selection stands out cleanly
                                    Rectangle {
                                        anchors.fill: parent
                                        color: ThemeService.bgDarker
                                        opacity: wsFrame.isSelected ? 0.0 : (cardMouse.containsMouse ? 0.06 : 0.18)

                                        Behavior on opacity {
                                            NumberAnimation { duration: Motion.short2 }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.commitWorkspace(wsFrame.wsData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
