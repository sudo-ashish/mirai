pragma Singleton
import QtQuick
import "../services"

QtObject {
    id: root

    // =========================================================================
    // Reactive Icon Pack State & Font Family
    // =========================================================================
    readonly property bool useMaterial: ConfigService.appearance.iconPack !== "nerd"
    readonly property string symbolFont: (materialSymbolsLoader.status === FontLoader.Ready && materialSymbolsLoader.name && materialSymbolsLoader.name.length > 0)
        ? materialSymbolsLoader.name
        : "Material Symbols Rounded"
    readonly property string nerdFont: "JetBrainsMono Nerd Font Propo"
    readonly property string fontFamily: useMaterial ? symbolFont : nerdFont

    // Measure a symmetric glyph once at high resolution to avoid integer
    // rounding at small sizes and preserve the pivot of asymmetric icons.
    readonly property TextMetrics nerdReference: TextMetrics {
        font.family: root.nerdFont
        font.pixelSize: 256
        font.hintingPreference: Font.PreferNoHinting
        text: "\uF111"
    }
    readonly property real nerdCenterToBaseline: {
        const ink = nerdReference.tightBoundingRect
        return -(ink.y + ink.height / 2) / nerdReference.font.pixelSize
    }

    // Semantic Icon Sizes
    readonly property int sizeXs: Fonts.sizeXs
    readonly property int sizeSmall: Fonts.sizeSmall
    readonly property int sizeNormal: Fonts.sizeLarge
    readonly property int sizeMedium: Fonts.sizeTitle
    readonly property int sizeLarge: Fonts.sizeDisplay
    readonly property int sizeDisplay: Fonts.sizeHero
    readonly property int sizeHero: Fonts.sizeGiant
    readonly property int barIconSize: Fonts.scale(16)

    // Route ASCII Material ligature names to Material Symbols Rounded, and
    // all PUA glyphs (Nerd Font BMP/SMP codepoints >= 0xE000) to Nerd Font.
    function effectiveFont(iconVal) {
        if (!iconVal || typeof iconVal !== "string") {
            return fontFamily;
        }
        var cp = iconVal.codePointAt(0);
        if (cp >= 0xE000) {
            return nerdFont;
        }
        if ((cp >= 97 && cp <= 122) || (cp >= 48 && cp <= 57) || cp === 95) {
            return symbolFont;
        }
        return fontFamily;
    }

    // Local font loader for Google Material Symbols Rounded
    property FontLoader materialSymbolsLoader: FontLoader {
        source: "file://" + MiraiPaths.data + "/fonts/MaterialSymbolsRounded.ttf"
    }

    // =========================================================================
    // Master Semantic Icon Dictionary (Material Symbols ligatures <-> Nerd Font)
    // ASCII ligatures avoid BMP PUA collisions with Nerd Font glyphs like U+F51B.
    // =========================================================================
    readonly property var _dict: ({
        // Actions
        search: { material: "search", nerd: "\uF002" },
        close: { material: "close", nerd: "󰅖" },
        maximize: { material: "crop_square", nerd: "󰖯" },
        restore: { material: "filter_none", nerd: "󰖰" },
        check: { material: "check", nerd: "󰄬" },
        cancel: { material: "cancel", nerd: "󰅖" },
        settings: { material: "settings", nerd: "󰒓" },
        refresh: { material: "refresh", nerd: "󰑐" },
        spinner: { material: "progress_activity", nerd: "󰝲" },
        clipboard: { material: "content_paste", nerd: "󰅍" },
        copy: { material: "content_copy", nerd: "󰆏" },
        pin: { material: "push_pin", nerd: "󰐃" },
        unpin: { material: "keep_off", nerd: "󰐄" },
        trash: { material: "delete", nerd: "󰆴" },
        link: { material: "link", nerd: "󰌹" },
        code: { material: "code", nerd: "󰅩" },
        arrowLeft: { material: "arrow_back", nerd: "󰁍" },
        arrowRight: { material: "arrow_forward", nerd: "󰁔" },
        chevronLeft: { material: "chevron_left", nerd: "󰅁" },
        chevronRight: { material: "chevron_right", nerd: "󰅂" },
        chevronDown: { material: "expand_more", nerd: "󰅀" },
        chevronUp: { material: "expand_less", nerd: "󰅃" },
        qrCode: { material: "qr_code_2", nerd: "󰐲" },
        disconnect: { material: "link_off", nerd: "󰌺" },

        // Power & Session
        power: { material: "power_settings_new", nerd: "󰐥" },
        powerPlug: { material: "power", nerd: "󰚥" },
        reboot: { material: "restart_alt", nerd: "󰜉" },
        suspend: { material: "bedtime", nerd: "󰤄" },
        lock: { material: "lock", nerd: "󰌾" },
        unlock: { material: "lock_open", nerd: "󰌿" },
        logout: { material: "logout", nerd: "󰍃" },

        // Media & Audio Controls
        music: { material: "music_note", nerd: "󰝚" },
        play: { material: "play_arrow", nerd: "󰐊" },
        pause: { material: "pause", nerd: "󰏤" },
        prev: { material: "skip_previous", nerd: "󰒮" },
        next: { material: "skip_next", nerd: "󰒭" },
        mediaPlay: { material: "play_arrow", nerd: "󰐊" },
        mediaPause: { material: "pause", nerd: "󰏤" },
        mediaPrevious: { material: "skip_previous", nerd: "󰒮" },
        mediaNext: { material: "skip_next", nerd: "󰒭" },
        shuffle: { material: "shuffle", nerd: "󰒝" },
        repeat: { material: "repeat", nerd: "󰑖" },
        volumeHigh: { material: "volume_up", nerd: "󰕾" },
        volumeMedium: { material: "volume_down", nerd: "󰖀" },
        volumeLow: { material: "volume_mute", nerd: "󰕿" },
        volumeMute: { material: "volume_off", nerd: "󰝟" },
        speaker: { material: "volume_up", nerd: "󰕾" },
        headphones: { material: "headphones", nerd: "󰋋" },
        mic: { material: "mic", nerd: "󰍬" },
        micOff: { material: "mic_off", nerd: "󰍭" },
        camera: { material: "photo_camera", nerd: "󰄀" },
        spotify: { material: "music_note", nerd: "󰓇" },
        browser: { material: "language", nerd: "󰖟" },
        video: { material: "videocam", nerd: "󰕧" },

        // Hardware & Status
        brightness: { material: "light_mode", nerd: "󰃠" },
        brightnessHigh: { material: "light_mode", nerd: "󰃠" },
        brightnessMedium: { material: "light_mode", nerd: "󰃟" },
        brightnessLow: { material: "light_mode", nerd: "󰃞" },
        display: { material: "monitor", nerd: "󰍹" },
        batteryFull: { material: "battery_android_full", nerd: "󰁹" },
        batteryCharging: { material: "battery_android_bolt", nerd: "󰂄" },
        batteryLow: { material: "battery_android_alert", nerd: "󰂃" },
        bluetooth: { material: "bluetooth", nerd: "󰂯" },
        bluetoothConnected: { material: "bluetooth_connected", nerd: "󰂱" },
        bluetoothOff: { material: "bluetooth_disabled", nerd: "󰂲" },
        bluetoothDisconnected: { material: "bluetooth_disabled", nerd: "󰂲" },
        wifi: { material: "wifi", nerd: "󰤨" },
        wifi2: { material: "wifi_2_bar", nerd: "󰤥" },
        wifi1: { material: "wifi_1_bar", nerd: "󰤢" },
        wifiOff: { material: "wifi_off", nerd: "󰤭" },
        ethernet: { material: "lan", nerd: "󰈀" },
        bell: { material: "notifications", nerd: "󰂚" },
        bellOff: { material: "notifications_off", nerd: "󰂛" },
        calendar: { material: "calendar_month", nerd: "󰃭" },
        clock: { material: "schedule", nerd: "󰥔" },
        keyboard: { material: "keyboard", nerd: "󰌌" },
        numlock: { material: "pin", nerd: "󰎠" },
        trackpad: { material: "touchpad_mouse", nerd: "󰟸" },
        trackpadOff: { material: "touchpad_mouse_off", nerd: "󰤳" },

        // Power Profiles
        powerSaver: { material: "eco", nerd: "󰌪" },
        balanced: { material: "balance", nerd: "󰾆" },
        performance: { material: "bolt", nerd: "󰓅" },
        bolt: { material: "bolt", nerd: "󰉁" },

        // Sysmon
        cpu: { material: "developer_board", nerd: "󰘚" },
        ram: { material: "memory", nerd: "󰍛" },
        disk: { material: "hard_drive", nerd: "󰋊" },
        netTraffic: { material: "swap_vert", nerd: "󰓢" },

        // Applications & UI
        apps: { material: "apps", nerd: "󰀻" },
        window: { material: "window", nerd: "󰖲" },
        folder: { material: "folder", nerd: "󰉋" },
        terminal: { material: "terminal", nerd: "󰆍" },
        palette: { material: "palette", nerd: "󰏘" },
        wallpaper: { material: "wallpaper", nerd: "󰋩" },
        tune: { material: "tune", nerd: "󰘮" },
        phone: { material: "mobile", nerd: "󰄜" },
        screenshot: { material: "screenshot_monitor", nerd: "󰹑" },
        archive: { material: "inventory_2", nerd: "󰛫" },
        document: { material: "description", nerd: "󰈙" },
        movie: { material: "movie", nerd: "󰿎" },
        package: { material: "inventory_2", nerd: "󰏖" },
        pkg: { material: "inventory_2", nerd: "󰏖" },
        workspace: { material: "\uF51B", nerd: "\uF51B" },
        workspaceActive: { material: "\uF51B", nerd: "\uF51B" },
        workspaceOccupied: { material: "circle", nerd: "\uF111" },
        workspaceEmpty: { material: "radio_button_unchecked", nerd: "\uF10C" },
        file: { material: "description", nerd: "󰈔" },

        // Status Feedback
        info: { material: "info", nerd: "󰋽" },
        warning: { material: "warning", nerd: "󰀪" },
        danger: { material: "error", nerd: "󰅚" },
        error: { material: "error", nerd: "󰅚" },
        success: { material: "check_circle", nerd: "󰄬" }
    })

    // Resolve glyph dynamically from semantic key
    function glyph(key) {
        if (!key) return ""
        var item = _dict[key]
        if (item) {
            return useMaterial ? item.material : item.nerd
        }
        return key
    }

    function fallbackGlyph(key, ligature) {
        if (_dict[key]) return _dict[key].nerd
        for (const id in _dict) {
            if (_dict[id].material === ligature) return _dict[id].nerd
        }
        if (ligature.startsWith("battery_android_")) {
            const level = Number(ligature.split("_").pop())
            return ["󰁺", "󰁻", "󰁼", "󰁾", "󰁿", "󰂁", "󰂂"][level] || _dict.batteryLow.nerd
        }
        return _dict.info.nerd
    }

    // Alias for get
    function get(name, fallback) {
        var g = glyph(name)
        if (g && g !== name) return g
        if (_dict[name]) return useMaterial ? _dict[name].material : _dict[name].nerd
        return fallback !== undefined ? fallback : g
    }

    // =========================================================================
    // Semantic Icon Properties
    // =========================================================================
    readonly property string search: glyph("search")
    readonly property string close: glyph("close")
    readonly property string maximize: glyph("maximize")
    readonly property string restore: glyph("restore")
    readonly property string check: glyph("check")
    readonly property string cancel: glyph("cancel")
    readonly property string settings: glyph("settings")
    readonly property string refresh: glyph("refresh")
    readonly property string spinner: glyph("spinner")
    readonly property string clipboard: glyph("clipboard")
    readonly property string copy: glyph("copy")
    readonly property string pin: glyph("pin")
    readonly property string unpin: glyph("unpin")
    readonly property string trash: glyph("trash")
    readonly property string link: glyph("link")
    readonly property string code: glyph("code")
    readonly property string arrowLeft: glyph("arrowLeft")
    readonly property string arrowRight: glyph("arrowRight")
    readonly property string chevronLeft: glyph("chevronLeft")
    readonly property string chevronRight: glyph("chevronRight")
    readonly property string chevronDown: glyph("chevronDown")
    readonly property string chevronUp: glyph("chevronUp")
    readonly property string qrCode: glyph("qrCode")
    readonly property string disconnect: glyph("disconnect")

    readonly property string power: glyph("power")
    readonly property string powerPlug: glyph("powerPlug")
    readonly property string reboot: glyph("reboot")
    readonly property string suspend: glyph("suspend")
    readonly property string lock: glyph("lock")
    readonly property string unlock: glyph("unlock")
    readonly property string logout: glyph("logout")

    readonly property string music: glyph("music")
    readonly property string play: glyph("play")
    readonly property string pause: glyph("pause")
    readonly property string prev: glyph("prev")
    readonly property string next: glyph("next")
    readonly property string shuffle: glyph("shuffle")
    readonly property string repeat: glyph("repeat")
    readonly property string volumeHigh: glyph("volumeHigh")
    readonly property string volumeMedium: glyph("volumeMedium")
    readonly property string volumeLow: glyph("volumeLow")
    readonly property string volumeMute: glyph("volumeMute")
    readonly property string speaker: glyph("speaker")
    readonly property string headphones: glyph("headphones")
    readonly property string mic: glyph("mic")
    readonly property string micOff: glyph("micOff")
    readonly property string camera: glyph("camera")
    readonly property string spotify: glyph("spotify")
    readonly property string browser: glyph("browser")
    readonly property string video: glyph("video")

    readonly property string brightnessHigh: glyph("brightnessHigh")
    readonly property string brightnessMedium: glyph("brightnessMedium")
    readonly property string brightnessLow: glyph("brightnessLow")
    readonly property string brightness: glyph("brightness")
    readonly property string display: glyph("display")
    readonly property string batteryFull: glyph("batteryFull")
    readonly property string batteryCharging: glyph("batteryCharging")
    readonly property string batteryLow: glyph("batteryLow")
    readonly property string bluetooth: glyph("bluetooth")
    readonly property string bluetoothConnected: glyph("bluetoothConnected")
    readonly property string bluetoothOff: glyph("bluetoothOff")
    readonly property string bluetoothDisconnected: glyph("bluetoothDisconnected")
    readonly property string wifi: glyph("wifi")
    readonly property string wifi2: glyph("wifi2")
    readonly property string wifi1: glyph("wifi1")
    readonly property string wifiOff: glyph("wifiOff")
    readonly property string ethernet: glyph("ethernet")
    readonly property string bell: glyph("bell")
    readonly property string bellOff: glyph("bellOff")
    readonly property string calendar: glyph("calendar")
    readonly property string clock: glyph("clock")
    readonly property string keyboard: glyph("keyboard")
    readonly property string numlock: glyph("numlock")
    readonly property string trackpad: glyph("trackpad")
    readonly property string trackpadOff: glyph("trackpadOff")

    readonly property string powerSaver: glyph("powerSaver")
    readonly property string balanced: glyph("balanced")
    readonly property string performance: glyph("performance")
    readonly property string bolt: glyph("bolt")

    readonly property string cpu: glyph("cpu")
    readonly property string ram: glyph("ram")
    readonly property string disk: glyph("disk")
    readonly property string netTraffic: glyph("netTraffic")

    readonly property string apps: glyph("apps")
    readonly property string window: glyph("window")
    readonly property string folder: glyph("folder")
    readonly property string terminal: glyph("terminal")
    readonly property string palette: glyph("palette")
    readonly property string wallpaper: glyph("wallpaper")
    readonly property string tune: glyph("tune")
    readonly property string phone: glyph("phone")
    readonly property string screenshot: glyph("screenshot")
    readonly property string archive: glyph("archive")
    readonly property string document: glyph("document")
    readonly property string movie: glyph("movie")
    readonly property string pkg: glyph("package")
    readonly property string workspace: glyph("workspace")
    readonly property string workspaceActive: glyph("workspaceActive")
    readonly property string workspaceOccupied: glyph("workspaceOccupied")
    readonly property string workspaceEmpty: glyph("workspaceEmpty")
    readonly property string file: glyph("file")

    readonly property string info: glyph("info")
    readonly property string warning: glyph("warning")
    readonly property string danger: glyph("danger")
    readonly property string error: glyph("error")
    readonly property string success: glyph("success")

    // =========================================================================
    // Dynamic Resolvers
    // =========================================================================
    function battery(capacity, isCharging) {
        if (useMaterial) {
            if (isCharging) return glyph("batteryCharging")
            if (capacity >= 95) return glyph("batteryFull")
            if (capacity >= 85) return "battery_android_6"
            if (capacity >= 70) return "battery_android_5"
            if (capacity >= 55) return "battery_android_4"
            if (capacity >= 40) return "battery_android_3"
            if (capacity >= 25) return "battery_android_2"
            if (capacity >= 15) return "battery_android_1"
            if (capacity >= 5)  return "battery_android_0"
            return glyph("batteryLow")
        } else {
            if (isCharging) return glyph("batteryCharging")
            if (capacity >= 95) return glyph("batteryFull")
            if (capacity >= 85) return "󰂂"
            if (capacity >= 75) return "󰂁"
            if (capacity >= 65) return "󰂀"
            if (capacity >= 55) return "󰁿"
            if (capacity >= 45) return "󰁾"
            if (capacity >= 35) return "󰁽"
            if (capacity >= 25) return "󰁼"
            if (capacity >= 15) return "󰁻"
            if (capacity >= 5)  return "󰁺"
            return glyph("batteryLow")
        }
    }

    function wifiSignal(signal) {
        var sig = parseInt(signal, 10) || 0
        if (useMaterial) {
            if (sig >= 66) return glyph("wifi")
            if (sig >= 33) return glyph("wifi2")
            if (sig > 0) return glyph("wifi1")
            return glyph("wifiOff")
        } else {
            if (sig >= 75) return glyph("wifi")
            if (sig >= 50) return glyph("wifi2")
            if (sig >= 25) return glyph("wifi1")
            return glyph("wifiOff")
        }
    }

    function network(connectionType, wifiEnabled, currentSsid, signalStrength) {
        if (!wifiEnabled) return glyph("wifiOff")
        if (connectionType === "ethernet") return glyph("ethernet")
        if (!currentSsid) return glyph("wifiOff")
        return wifiSignal(signalStrength)
    }
}
