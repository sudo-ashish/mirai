import QtQuick
import QtQuick.Layouts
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
    property string mode: "power" // "power", "theme", "wallpaper"
    property int selectedIndex: 0
    property real animProgress: 0.0

    readonly property var powerActions: [
        { id: "lock", label: "Lock", icon: "lock", urgent: false },
        { id: "suspend", label: "Suspend", icon: "suspend", urgent: false },
        { id: "logout", label: "Logout", icon: "logout", urgent: false },
        { id: "reboot", label: "Reboot", icon: "reboot", urgent: true },
        { id: "shutdown", label: "Power Off", icon: "power", urgent: true }
    ]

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

    visible: root.isOpen || closeAnim.running
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    WlrLayershell.namespace: "mirai-powermenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    function syncServiceFlags() {
        PowerService.powerMenuOpen = root.isOpen && root.mode === "power";
        ThemeService.isOpen = root.isOpen && root.mode === "theme";
        WallpaperService.isOpen = root.isOpen && root.mode === "wallpaper";
    }

    function resetSelectionForMode(targetMode) {
        if (targetMode === "power") {
            root.selectedIndex = 0;
        } else if (targetMode === "theme") {
            var themes = ThemeService.themes || [];
            root.selectedIndex = themes.length > 0 ? ThemeService.middleIndex : 0;
            Qt.callLater(function() {
                if (themeList.count > 0) {
                    themeList.positionViewAtIndex(root.selectedIndex, ListView.Center);
                }
            });
        } else if (targetMode === "wallpaper") {
            var wps = WallpaperService.wallpapers || [];
            root.selectedIndex = wps.length > 0 ? WallpaperService.middleIndex : 0;
            Qt.callLater(function() {
                if (wallpaperList.count > 0) {
                    wallpaperList.positionViewAtIndex(root.selectedIndex, ListView.Center);
                }
            });
        }
    }

    function openMode(targetMode) {
        var m = targetMode || "power";
        if (m === "theme") ThemeService.refreshThemes();
        if (m === "wallpaper") WallpaperService.refresh();

        closeAnim.stop();
        root.mode = m;
        root.isOpen = true;
        root.syncServiceFlags();
        root.resetSelectionForMode(m);
        openAnim.restart();
        Qt.callLater(function() {
            keyHandler.forceActiveFocus();
        });
    }

    function close() {
        if (!root.isOpen) return;
        root.isOpen = false;
        root.syncServiceFlags();
        openAnim.stop();
        closeAnim.restart();
    }

    function toggleMode(targetMode) {
        var m = targetMode || "power";
        if (root.isOpen && root.mode === m) {
            root.close();
        } else {
            root.openMode(m);
        }
    }

    function cycleMode() {
        if (root.mode === "power") root.openMode("theme");
        else if (root.mode === "theme") root.openMode("wallpaper");
        else root.openMode("power");
    }

    function itemCountForMode() {
        if (root.mode === "power") return root.powerActions.length;
        if (root.mode === "theme") return (ThemeService.themes || []).length;
        return (WallpaperService.wallpapers || []).length;
    }

    function moveSelection(delta) {
        var n = itemCountForMode();
        if (n <= 0) return;
        root.selectedIndex = ((root.selectedIndex + delta) % n + n) % n;
        if (root.mode === "theme") {
            themeList.positionViewAtIndex(root.selectedIndex, ListView.Center);
        } else if (root.mode === "wallpaper") {
            wallpaperList.positionViewAtIndex(root.selectedIndex, ListView.Center);
        }
    }

    function triggerPowerAction(actionId) {
        var scr = root.screen;
        root.close();
        if (actionId === "lock") PowerService.lock();
        else if (actionId === "suspend") PowerService.suspend();
        else if (actionId === "logout") PowerService.logout();
        else if (actionId === "reboot") PowerService.requestReboot(scr);
        else if (actionId === "shutdown") PowerService.requestShutdown(scr);
    }

    function activateSelected() {
        if (root.mode === "power") {
            var act = root.powerActions[root.selectedIndex];
            if (act) root.triggerPowerAction(act.id);
        } else if (root.mode === "theme") {
            var themes = ThemeService.themes || [];
            var t = themes[root.selectedIndex];
            if (t && t.id) {
                ThemeService.switchTheme(t.id);
                root.close();
            }
        } else if (root.mode === "wallpaper") {
            var wps = WallpaperService.wallpapers || [];
            var w = wps[root.selectedIndex];
            if (w && w.path) {
                WallpaperService.switchWallpaper(w.path);
                root.close();
            }
        }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "animProgress"
        to: 1.0
        duration: Motion.enterZDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.enterZEasing
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "animProgress"
        to: 0.0
        duration: Motion.exitZDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.exitZEasing
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: root.isOpen

        Keys.onPressed: function(event) {
            if (!root.isOpen) return;
            if (event.key === Qt.Key_Escape) {
                root.close();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                root.cycleMode();
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                root.moveSelection(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                root.moveSelection(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.activateSelected();
                event.accepted = true;
            }
        }
    }

    // Backdrop Scrim
    Rectangle {
        anchors.fill: parent
        color: ThemeService.withAlpha(ThemeService.bgDarker, ThemeService.scrimOpacity * 0.65)
        opacity: root.animProgress

        MouseArea {
            anchors.fill: parent
            enabled: root.isOpen
            onClicked: root.close()
        }
    }

    // Centered Unified Menu Card
    Rectangle {
        id: menuCard
        anchors.centerIn: parent
        width: {
            if (root.mode === "power") return Appearance.powerMenuWidthPower;
            return Math.min(760, root.screenW - 48);
        }
        height: {
            if (root.mode === "power") return Appearance.powerMenuHeightPower;
            if (root.mode === "theme") return Appearance.powerMenuHeightTheme;
            return Appearance.powerMenuHeightWallpaper;
        }
        radius: Appearance.dialogRadius + 4
        color: ThemeService.withAlpha(ThemeService.bg, ThemeService.baseOpacity)
        border.color: ThemeService.withAlpha(ThemeService.border, 0.45)
        border.width: Appearance.borderWidthThin
        clip: true

        opacity: root.animProgress
        scale: Motion.enterZScaleStart + (1.0 - Motion.enterZScaleStart) * root.animProgress
        transformOrigin: Item.Center

        Behavior on width {
            NumberAnimation { duration: Motion.medium1; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.emphasizedCurve }
        }
        Behavior on height {
            NumberAnimation { duration: Motion.medium1; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.emphasizedCurve }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: function(mouse) { mouse.accepted = true; }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Top Mode Tabs & Active Context Pill
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Row {
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "power", label: "Power", icon: "power" },
                            { id: "theme", label: "Themes", icon: "palette" },
                            { id: "wallpaper", label: "Wallpapers", icon: "wallpaper" }
                        ]

                        delegate: Rectangle {
                            id: modePill
                            required property var modelData
                            readonly property bool active: root.mode === modelData.id

                            width: modePillRow.implicitWidth + 16
                            height: 26
                            radius: 13
                            color: active
                                ? ThemeService.accentContainer
                                : (modeMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer)

                            Behavior on color { ColorAnimation { duration: Motion.short2 } }

                            Row {
                                id: modePillRow
                                anchors.centerIn: parent
                                spacing: 5

                                MiraiIcon {
                                    name: modePill.modelData.icon
                                    size: 13
                                    color: modePill.active ? ThemeService.accent : ThemeService.fgMuted
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: modePill.modelData.label
                                    font.family: Fonts.uiFont
                                    font.pixelSize: Fonts.sizeSmall
                                    font.weight: modePill.active ? Fonts.weightBold : Fonts.weightMedium
                                    color: modePill.active ? ThemeService.accent : ThemeService.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: modeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openMode(modePill.modelData.id)
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.mode === "power" && root.powerActions[root.selectedIndex] !== undefined
                    text: root.powerActions[root.selectedIndex] ? root.powerActions[root.selectedIndex].label : ""
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeSmall
                    font.bold: true
                    color: (root.powerActions[root.selectedIndex] && root.powerActions[root.selectedIndex].urgent) ? ThemeService.danger : ThemeService.accent
                }

                Text {
                    visible: root.mode === "theme"
                    text: ThemeService.currentThemeId.toUpperCase()
                    font.family: Fonts.uiFont
                    font.pixelSize: Fonts.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.8
                    color: ThemeService.fgMuted
                }
            }

            // =================================================================
            // MODE 1: POWER ACTIONS ROW
            // =================================================================
            Row {
                visible: root.mode === "power"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                readonly property real btnSize: (width - spacing * 4) / 5

                Repeater {
                    model: root.powerActions

                    delegate: Rectangle {
                        id: pwrBtn
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: root.selectedIndex === index
                        readonly property color activeTint: modelData.urgent ? ThemeService.danger : ThemeService.accent

                        width: parent.btnSize
                        height: Math.min(parent.height, 64)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: isSelected ? Appearance.powerMenuRadiusActive : Appearance.powerMenuRadiusInactive
                        color: isSelected
                            ? ThemeService.withAlpha(activeTint, 0.22)
                            : (pwrMouse.containsMouse ? ThemeService.surfaceContainerHigh : ThemeService.surfaceContainer)
                        border.width: (Appearance.powerSwitchBorder || isSelected) ? Appearance.borderWidthThin : 0
                        border.color: isSelected ? activeTint : ThemeService.selection
                        scale: pwrMouse.pressed ? 0.92 : (isSelected ? 1.04 : 1.0)

                        Behavior on radius { NumberAnimation { duration: Motion.short3; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Motion.short2 } }
                        Behavior on scale { NumberAnimation { duration: Motion.short3; easing.type: Easing.OutBack; easing.overshoot: Motion.springOvershoot } }

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: pwrBtn.modelData.icon
                            size: 22
                            color: pwrBtn.isSelected ? pwrBtn.activeTint : (pwrBtn.modelData.urgent ? ThemeService.fg : ThemeService.fgBright)
                        }

                        MouseArea {
                            id: pwrMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = pwrBtn.index
                            onClicked: root.triggerPowerAction(pwrBtn.modelData.id)
                        }
                    }
                }
            }

            // =================================================================
            // MODE 2: THEME CAROUSEL
            // =================================================================
            ListView {
                id: themeList
                visible: root.mode === "theme"
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: ListView.Horizontal
                spacing: 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: ThemeService.themes

                delegate: Rectangle {
                    id: themeCard
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: root.selectedIndex === index
                    readonly property bool isCurrent: Boolean(modelData.isCurrent)

                    width: 176
                    height: themeList.height
                    radius: isSelected ? Appearance.powerMenuRadiusActive : 18
                    color: modelData.background || ThemeService.surfaceContainer
                    border.width: (isSelected || isCurrent) ? Appearance.borderWidthMedium : (Appearance.themeCardBorder ? Appearance.borderWidthThin : 0)
                    border.color: isSelected
                        ? (modelData.accent || ThemeService.accent)
                        : (isCurrent ? ThemeService.accent : ThemeService.selection)
                    clip: true

                    scale: themeMouse.pressed ? 0.96 : (isSelected ? 1.02 : 0.98)
                    Behavior on scale { NumberAnimation { duration: Motion.short3; easing.type: Easing.OutCubic } }
                    Behavior on radius { NumberAnimation { duration: Motion.short3 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        // Mini Wallpaper Preview
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                id: themePreviewMask
                                anchors.fill: parent
                                radius: 10
                                color: "black"
                                layer.enabled: true
                                visible: false
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: themeCard.modelData.background || ThemeService.bgDark
                                visible: !themePreviewImg.visible
                            }

                            Image {
                                id: themePreviewImg
                                anchors.fill: parent
                                source: themeCard.modelData.previewWallpaper ? ("file://" + themeCard.modelData.previewWallpaper) : ""
                                sourceSize: Qt.size(320, 180)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                visible: status === Image.Ready
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: themePreviewMask
                                }
                            }

                            // Active checkmark badge
                            Rectangle {
                                visible: themeCard.isCurrent
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 6
                                width: 20
                                height: 20
                                radius: 10
                                color: themeCard.modelData.accent || ThemeService.accent

                                MiraiIcon {
                                    anchors.centerIn: parent
                                    name: "check"
                                    size: 12
                                    color: themeCard.modelData.background || ThemeService.bgDarker
                                }
                            }
                        }

                        // Color Palette Swatches
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 5

                            Repeater {
                                model: themeCard.modelData.palette || []
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 12
                                    height: 12
                                    radius: 6
                                    color: modelData
                                }
                            }
                        }

                        // Theme Name
                        Text {
                            Layout.fillWidth: true
                            text: themeCard.modelData.name || themeCard.modelData.id
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeRegular
                            font.weight: (themeCard.isCurrent || themeCard.isSelected) ? Fonts.weightBold : Fonts.weightMedium
                            color: themeCard.modelData.foreground || ThemeService.fgBright
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: themeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = themeCard.index
                        onClicked: {
                            ThemeService.switchTheme(themeCard.modelData.id);
                            root.close();
                        }
                    }
                }
            }

            // =================================================================
            // MODE 3: WALLPAPER CAROUSEL
            // =================================================================
            ListView {
                id: wallpaperList
                visible: root.mode === "wallpaper"
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: ListView.Horizontal
                spacing: 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: WallpaperService.wallpapers

                delegate: Rectangle {
                    id: wpCard
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: root.selectedIndex === index
                    readonly property bool isActive: Boolean(modelData.isActive) || modelData.path === WallpaperService.activeWallpaper

                    width: 224
                    height: wallpaperList.height
                    radius: isSelected ? Appearance.powerMenuRadiusActive : 16
                    color: ThemeService.surfaceContainer
                    border.width: (isSelected || isActive) ? Appearance.borderWidthMedium : (Appearance.wallpaperCardBorder ? Appearance.borderWidthThin : 0)
                    border.color: isSelected
                        ? ThemeService.accent
                        : (isActive ? ThemeService.accent : ThemeService.withAlpha(ThemeService.border, 0.55))
                    clip: true

                    scale: wpMouse.pressed ? 0.96 : (isSelected ? 1.02 : 0.98)
                    Behavior on scale { NumberAnimation { duration: Motion.short3; easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: wpMask
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: Math.max(8, wpCard.radius - 3)
                        color: "black"
                        layer.enabled: true
                        visible: false
                    }

                    Image {
                        id: wpImg
                        anchors.fill: parent
                        anchors.margins: 3
                        source: (wpCard.modelData.thumb && wpCard.modelData.thumb.length > 0)
                            ? ("file://" + wpCard.modelData.thumb)
                            : (wpCard.modelData.path ? ("file://" + wpCard.modelData.path) : "")
                        sourceSize: Qt.size(440, 260)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: wpMask
                        }
                    }

                    // Bottom gradient + name label
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 3
                        height: 36
                        bottomLeftRadius: Math.max(8, wpCard.radius - 3)
                        bottomRightRadius: Math.max(8, wpCard.radius - 3)
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: ThemeService.withAlpha(ThemeService.bgDarker, 0.85) }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.bottomMargin: 6
                            text: wpCard.modelData.name || wpCard.modelData.filename || "Wallpaper"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSmall
                            font.bold: wpCard.isActive || wpCard.isSelected
                            color: ThemeService.fgBright
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: wpCard.isActive
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 10
                        width: 22
                        height: 22
                        radius: 11
                        color: ThemeService.accent

                        MiraiIcon {
                            anchors.centerIn: parent
                            name: "check"
                            size: 13
                            color: ThemeService.bgDarker
                        }
                    }

                    MouseArea {
                        id: wpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = wpCard.index
                        onClicked: {
                            WallpaperService.switchWallpaper(wpCard.modelData.path);
                            root.close();
                        }
                    }
                }
            }
        }
    }

    // Empty hint when no themes/wallpapers found
    Text {
        visible: root.isOpen && ((root.mode === "theme" && (!ThemeService.themes || ThemeService.themes.length === 0))
            || (root.mode === "wallpaper" && (!WallpaperService.wallpapers || WallpaperService.wallpapers.length === 0)))
        anchors.centerIn: menuCard
        anchors.verticalCenterOffset: 16
        text: root.mode === "theme" ? "No themes found in ~/.config/themes" : "No wallpapers found for active theme"
        font.family: Fonts.uiFont
        font.pixelSize: Fonts.sizeRegular
        color: ThemeService.fgMuted
    }

    IpcHandler {
        target: "powermenu"
        function toggle(): string { root.toggleMode("power"); return root.isOpen ? "open" : "closed"; }
        function open(): string { root.openMode("power"); return "open"; }
        function close(): string { root.close(); return "closed"; }
        function ping(): string { return "pong"; }
    }

    IpcHandler {
        target: "themeswitcher"
        function toggle(): string { root.toggleMode("theme"); return root.isOpen ? "open" : "closed"; }
        function open(): string { root.openMode("theme"); return "open"; }
        function close(): string { root.close(); return "closed"; }
        function ping(): string { return "pong"; }
    }

    IpcHandler {
        target: "wallpaperswitcher"
        function toggle(): string { root.toggleMode("wallpaper"); return root.isOpen ? "open" : "closed"; }
        function open(): string { root.openMode("wallpaper"); return "open"; }
        function close(): string { root.close(); return "closed"; }
        function ping(): string { return "pong"; }
    }
}
