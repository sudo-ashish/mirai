import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../../theme"
import "../../../services"
import "../../../components"

PanelWindow {
    id: root

    required property Item anchorItem
    property var anchorWindow: null

    property bool open: false
    property int contentWidth: Appearance.mediaCardWidth
    property int contentHeight: Appearance.mediaCardHeight
    property double lastClearedTime: 0

    // High-resolution App icon mapping for active audio player
    readonly property string appIconSource: {
        var p = MediaService.activePlayer
        if (!p) return ""
        var entry = (p.desktopEntry || "").toLowerCase()
        var ident = (p.identity || "").toLowerCase()
        var dbus = (p.dbusName || "").toLowerCase()
        var all = entry + " " + ident + " " + dbus

        if (p.desktopEntry) {
            const de = DesktopEntries.byId(p.desktopEntry)
            if (de && de.icon) {
                const p1 = IconService.resolveApp(de.icon, p.desktopEntry)
                if (p1 && p1 !== "") return p1
            }
        }
        const deGuess = DesktopEntries.heuristicLookup(p.desktopEntry || p.identity || "")
        if (deGuess && deGuess.icon) {
            const p2 = IconService.resolveApp(deGuess.icon, p.desktopEntry || p.identity || "")
            if (p2 && p2 !== "") return p2
        }

        var candidates = []
        if (all.indexOf("spotify") !== -1) candidates = ["spotify-launcher", "spotify", "spotify-client"]
        else if (all.indexOf("brave") !== -1) candidates = ["brave-origin", "brave-browser", "brave", "brave-bin"]
        else if (all.indexOf("zen") !== -1) candidates = ["zen-browser", "zen"]
        else if (all.indexOf("firefox") !== -1) candidates = ["firefox", "firefox-developer-edition", "firefox-nightly"]
        else if (all.indexOf("chromium") !== -1) candidates = ["chromium", "chromium-browser"]
        else if (all.indexOf("chrome") !== -1) candidates = ["google-chrome", "google-chrome-stable", "chrome"]
        else if (all.indexOf("vlc") !== -1) candidates = ["vlc"]
        else if (all.indexOf("mpv") !== -1) candidates = ["mpv"]
        else if (all.indexOf("cider") !== -1) candidates = ["cider"]
        else if (all.indexOf("amberol") !== -1) candidates = ["io.bassi.Amberol", "amberol"]
        else if (all.indexOf("youtube") !== -1) candidates = ["com.github.th_ch.youtube_music", "youtube-music", "youtubemusic"]
        else if (all.indexOf("discord") !== -1) candidates = ["discord"]
        else if (all.indexOf("audacious") !== -1) candidates = ["audacious"]
        else if (all.indexOf("rhythmbox") !== -1) candidates = ["rhythmbox"]
        else if (all.indexOf("elisa") !== -1) candidates = ["elisa"]
        else if (p.desktopEntry) candidates = [p.desktopEntry]

        for (let i = 0; i < candidates.length; i++) {
            const path = IconService.resolve(candidates[i])
            if (path && path !== "") return path
        }
        return ""
    }

    readonly property color appGlyphColor: {
        var p = MediaService.activePlayer
        if (!p) return ThemeService.fg
        var s = ((p.identity || "") + " " + (p.desktopEntry || "") + " " + (p.dbusName || "")).toLowerCase()
        if (s.indexOf("spotify") !== -1) return ThemeService.success
        if (s.indexOf("brave") !== -1) return ThemeService.warning
        if (s.indexOf("firefox") !== -1) return ThemeService.warning
        if (s.indexOf("chrome") !== -1 || s.indexOf("chromium") !== -1) return ThemeService.info
        if (s.indexOf("youtube") !== -1) return ThemeService.danger
        if (s.indexOf("vlc") !== -1) return ThemeService.warning
        return ThemeService.fg
    }

    readonly property color appBadgeBg: ThemeService.bgDark

    // Interactive scrubbing state
    property bool isDraggingSeek: false
    property real dragProgress: 0.0

    // M3 Motion transition
    property real animProgress: 0.0

    NumberAnimation {
        id: openAnim
        target: root
        property: "animProgress"
        from: root.animProgress
        to: 1.0
        duration: Motion.enterYDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedDecelerateCurve
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "animProgress"
        from: root.animProgress
        to: 0.0
        duration: Motion.exitYDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.emphasizedAccelerateCurve
    }

    onOpenChanged: {
        if (root.open) {
            closeAnim.stop()
            openAnim.restart()
        } else {
            openAnim.stop()
            closeAnim.restart()
        }
    }

    function toggle() {
        if (Date.now() - root.lastClearedTime < 250) {
            root.open = false
            return
        }
        root.open = !root.open
    }

    visible: open || animProgress > 0.001
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    screen: (root.anchorItem && root.anchorItem.QsWindow && root.anchorItem.QsWindow.window) ? root.anchorItem.QsWindow.window.screen : null

    WlrLayershell.namespace: "mirai-surface"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    // Dismiss when clicking outside the card
    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.lastClearedTime = Date.now()
            root.open = false
        }
    }

    Shortcut {
        enabled: root.open
        sequence: "Escape"
        onActivated: {
            root.lastClearedTime = Date.now()
            root.open = false
        }
    }

    readonly property real cardX: {
        var _ = root.open
        if (!root.anchorItem) return 10

        var win = (root.anchorItem.QsWindow && root.anchorItem.QsWindow.window) ? root.anchorItem.QsWindow.window : null
        var screenW = (win && win.screen) ? win.screen.width : root.width

        var barScreenX = 0
        if (win) {
            if (win.anchors && win.anchors.left) {
                barScreenX = (win.margins && win.margins.left) ? win.margins.left : 0
            } else {
                barScreenX = Math.round((screenW - win.width) / 2)
            }
        }

        var pt = root.anchorItem.mapToItem(null, 0, 0)
        var margin = 10
        var itemScreenX = barScreenX + pt.x
        return Math.max(margin, Math.min(itemScreenX, screenW - root.contentWidth - margin))
    }

    readonly property real cardY: {
        var _ = root.open
        if (!root.anchorItem) return Appearance.barHeight + 6

        var win = (root.anchorItem.QsWindow && root.anchorItem.QsWindow.window) ? root.anchorItem.QsWindow.window : null
        var barScreenY = 0
        if (win && win.margins && win.margins.top) {
            barScreenY = win.margins.top
        }

        var pt = root.anchorItem.mapToItem(null, 0, 0)
        return Math.max(Appearance.barHeight + 6, barScreenY + pt.y + root.anchorItem.height + 6)
    }

    // Outer Frosted Media Card
    Rectangle {
        id: cardRect
        x: Math.round(root.cardX)
        y: Math.round(root.cardY)
        width: root.contentWidth
        height: root.contentHeight
        radius: Appearance.mediaCardRadius
        color: ThemeService.withAlpha(ThemeService.bgDark, ThemeService.baseOpacity)
        border.color: "transparent"
        border.width: 0

        MouseArea {
            anchors.fill: parent
            propagateComposedEvents: true
            onClicked: function(mouse) { mouse.accepted = false }
        }

        transformOrigin: Item.TopLeft
        scale: 0.32 + 0.68 * root.animProgress
        opacity: Math.min(1.0, root.animProgress * 1.8)

        // Main Horizontal Layout: Left = Album Art Thumbnail, Right = Media Column
        Row {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14
            opacity: Math.max(0.0, Math.min(1.0, (root.animProgress - 0.15) * 1.8))

            // 1. Album Artwork Thumbnail (Strictly Rounded Corners using MultiEffect Mask)
            Item {
                id: albumCoverBox
                width: 82
                height: 82
                anchors.top: parent.top

                Rectangle {
                    id: albumCoverMask
                    anchors.fill: parent
                    radius: Appearance.radiusMedium
                    color: "black"
                    layer.enabled: true
                    visible: false
                }

                // Underlying fallback when no artwork is available
                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.radiusMedium
                    color: ThemeService.bgDark
                    border.color: "transparent"
                    border.width: 0
                    visible: !coverImg.visible

                    MiraiIcon {
                        anchors.centerIn: parent
                        name: "music"
                        size: Fonts.scale(32)
                        color: ThemeService.fgMuted
                    }
                }

                // Album Artwork with anti-aliased rounded corner mask
                Image {
                    id: coverImg
                    anchors.fill: parent
                    source: MediaService.artUrl
                    sourceSize: Qt.size(164, 164)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    visible: status === Image.Ready

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: albumCoverMask
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.radiusMedium
                    color: "transparent"
                    border.color: "transparent"
                    border.width: 0
                    z: 10
                }
            }

            // 2. Right Side Column: Title/Artist + App Icon, Progress groove, Playback Controls
            Column {
                id: rightMediaCol
                width: parent.width - albumCoverBox.width - parent.spacing
                anchors.top: parent.top
                spacing: 8

                // --- TOP ROW: Track Info + App Icon ---
                Row {
                    width: parent.width
                    spacing: 8

                    Column {
                        width: parent.width - appIconBox.width - parent.spacing
                        spacing: 2
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            width: parent.width
                            text: MediaService.title || "No Media"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeMedium
                            font.weight: Fonts.weightBold
                            color: ThemeService.fg
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Text {
                            width: parent.width
                            text: MediaService.artist || "Unknown Artist"
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeSmall
                            color: ThemeService.fgMuted
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    // App Icon in which audio is playing (Top Right)
                    Item {
                        id: appIconBox
                        width: 30
                        height: 30
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            id: appIconBg
                            anchors.fill: parent
                            radius: 6
                            clip: true
                            color: root.appBadgeBg
                            border.color: "transparent"
                            border.width: 0

                            Image {
                                id: appIconImg
                                anchors.fill: parent
                                anchors.margins: 4
                                source: root.appIconSource
                                fillMode: Image.PreserveAspectFit
                                sourceSize.width: 64
                                sourceSize.height: 64
                                mipmap: true
                                smooth: true
                                asynchronous: true
                                visible: root.appIconSource !== "" && status === Image.Ready
                            }

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "music"
                                size: Fonts.scale(18)
                                color: root.appGlyphColor
                                visible: !appIconImg.visible
                            }
                        }
                    }
                }

                // --- MIDDLE ROW: Progress Groove Line & Timestamps ---
                Column {
                    width: parent.width
                    spacing: 3

                    Item {
                        id: progressGrooveArea
                        width: parent.width
                        height: 12

                        readonly property real curProgress: root.isDraggingSeek ? root.dragProgress : MediaService.progress

                        // Groove line background
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 3.5
                            radius: 1.75
                            color: ThemeService.selection
                        }

                        // Played active progress
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            width: Math.max(0, Math.min(parent.width, parent.width * progressGrooveArea.curProgress))
                            height: 3.5
                            radius: 1.75
                            color: ThemeService.accent
                        }

                        // Playback Pill Head
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, parent.width * progressGrooveArea.curProgress - width / 2))
                            width: 14
                            height: 6
                            radius: 3
                            color: ThemeService.fgBright
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            function updateFromMouse(mouseX) {
                                var pct = Math.max(0.0, Math.min(1.0, mouseX / width))
                                root.dragProgress = pct
                            }

                            onPressed: function(mouse) {
                                root.isDraggingSeek = true
                                updateFromMouse(mouse.x)
                            }

                            onPositionChanged: function(mouse) {
                                if (root.isDraggingSeek) {
                                    updateFromMouse(mouse.x)
                                }
                            }

                            onReleased: function(mouse) {
                                if (root.isDraggingSeek) {
                                    updateFromMouse(mouse.x)
                                    if (MediaService.length > 0) {
                                        MediaService.seek(root.dragProgress * MediaService.length)
                                    }
                                    root.isDraggingSeek = false
                                }
                            }
                        }
                    }

                    // Elapsed & Total Timestamps
                    Item {
                        width: parent.width
                        height: 12

                        Text {
                            anchors.left: parent.left
                            text: MediaService.formatTime(root.isDraggingSeek ? (root.dragProgress * MediaService.length) : MediaService.position)
                            font.family: Fonts.monoFont
                            font.pixelSize: Fonts.scale(10)
                            color: ThemeService.fgMuted
                        }

                        Text {
                            anchors.right: parent.right
                            text: MediaService.formatTime(MediaService.length)
                            font.family: Fonts.monoFont
                            font.pixelSize: Fonts.scale(10)
                            color: ThemeService.fgMuted
                        }
                    }
                }

                // --- BOTTOM ROW: Previous | Play/Pause | Next ---
                Item {
                    width: parent.width
                    height: 30

                    Row {
                        anchors.centerIn: parent
                        spacing: 48

                        // 1. Previous Button
                        Item {
                            width: 28
                            height: 30
                            anchors.verticalCenter: parent.verticalCenter

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "mediaPrevious"
                                size: Fonts.scale(32)
                                color: MediaService.canGoPrevious ? (prevMouse.containsMouse ? ThemeService.fgBright : ThemeService.fg) : ThemeService.fgMuted
                                scale: prevMouse.pressed ? 0.90 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: prevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.previous()
                            }
                        }

                        // 2. Central Play / Pause Toggle
                        Item {
                            width: 32
                            height: 30
                            anchors.verticalCenter: parent.verticalCenter

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: MediaService.isPlaying ? "mediaPause" : "mediaPlay"
                                size: Fonts.scale(34)
                                color: playMouse.containsMouse ? ThemeService.fgBright : ThemeService.fg
                                scale: playMouse.pressed ? 0.88 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                            }

                            MouseArea {
                                id: playMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.playPause()
                            }
                        }

                        // 3. Next Button
                        Item {
                            width: 28
                            height: 30
                            anchors.verticalCenter: parent.verticalCenter

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "mediaNext"
                                size: Fonts.scale(32)
                                color: MediaService.canGoNext ? (nextMouse.containsMouse ? ThemeService.fgBright : ThemeService.fg) : ThemeService.fgMuted
                                scale: nextMouse.pressed ? 0.90 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: nextMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.next()
                            }
                        }
                    }
                }
            }
        }
    }
}
