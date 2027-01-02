pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool ready: false
    readonly property string configPath: MiraiPaths.data + "/mirai/.config.json"

    // =========================================================================
    // Native FileView + JsonAdapter Configuration Store
    // =========================================================================
    property FileView configFile: FileView {
        id: view
        path: root.configPath
        watchChanges: true
        atomicWrites: true
        preload: true
        blockWrites: true
        onLoaded: root.ready = true
        onSaveFailed: error => console.warn("Could not save Mirai settings", FileViewError.toString(error))

        JsonAdapter {
            id: jsonAdapter
            property int schemaVersion: 1

            // Empty preferences leave the OS in control until an explicit user change.
            property JsonObject session: JsonObject {
                property string powerProfile: ""
                property string wifi: ""
                property string bluetooth: ""
                property string touchpadName: ""
                property bool touchpadEnabled: true
                property string backlight: ""
                property int brightness: -1
                property string outputName: ""
                property int outputVolume: -1
                property bool outputMuted: false
            }

            property JsonObject bar: JsonObject {
                property bool visible: true
                property string pillStyle: "compact"
                property bool showBorder: false
                property string batteryStyle: "icon"
            }

            property JsonObject appearance: JsonObject {
                property string theme: "gruvbox"
                property string wallpaper: ""
                property bool blurEnabled: true
                property string iconPack: "material"
                property string textFont: "JetBrainsMono Nerd Font"
                property string monoFont: "JetBrainsMono Nerd Font"
                property int textSize: 12
            }

            property JsonObject updates: JsonObject {
                property bool automatic: true
                property bool notify: true
            }

            property JsonObject notifications: JsonObject {
                property bool dnd: false
            }

            property JsonObject network: JsonObject {
                property string dnsProvider: "DHCP"
            }

            property JsonObject bluetooth: JsonObject {
                property bool autoConnect: true
                property string lastDeviceAddress: ""
                property string lastDeviceName: ""
            }

            property JsonObject audio: JsonObject {
                property int maxVolume: 100
            }

            property JsonObject borders: JsonObject {
                property bool polkitInput: false
            }
        }

        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root.ready = true;
                view.writeAdapter();
            }
            else console.warn("Could not load Mirai settings", FileViewError.toString(error));
        }
    }

    // Public Section Aliases
    readonly property alias session: jsonAdapter.session
    readonly property alias bar: jsonAdapter.bar
    readonly property alias appearance: jsonAdapter.appearance
    readonly property alias updates: jsonAdapter.updates
    readonly property alias notifications: jsonAdapter.notifications
    readonly property alias network: jsonAdapter.network
    readonly property alias bluetooth: jsonAdapter.bluetooth
    readonly property alias audio: jsonAdapter.audio
    readonly property alias borders: jsonAdapter.borders

    function save() {
        if (!root.ready) return;
        if (jsonAdapter.schemaVersion > 1) {
            console.warn("Settings were written by a newer Mirai version. Skipping save.");
            return;
        }
        view.writeAdapter();
    }

    // =========================================================================
    // Validated Mutators
    // =========================================================================
    function setBarVisible(vis) {
        jsonAdapter.bar.visible = Boolean(vis);
        save();
    }

    function setBatteryStyle(style) {
        var s = String(style).toLowerCase();
        if (s === "icon" || s === "percentage") {
            jsonAdapter.bar.batteryStyle = s;
            save();
            return true;
        }
        return false;
    }

    function setBarShowBorder(val) {
        jsonAdapter.bar.showBorder = Boolean(val);
        save();
    }

    function setPillStyle(style) {
        var s = String(style).toLowerCase();
        if (s === "compact" || s === "clock") {
            jsonAdapter.bar.pillStyle = s;
            save();
            return true;
        }
        return false;
    }

    function setTheme(themeId) {
        if (themeId && typeof themeId === "string") {
            jsonAdapter.appearance.theme = themeId.trim();
            save();
        }
    }

    function setWallpaper(wp) {
        jsonAdapter.appearance.wallpaper = wp ? String(wp).trim() : "";
        save();
    }

    function setBlurEnabled(enabled) {
        jsonAdapter.appearance.blurEnabled = Boolean(enabled);
        save();
    }

    function setIconPack(pack) {
        var p = String(pack).toLowerCase().trim();
        if (p === "material" || p === "nerd") {
            jsonAdapter.appearance.iconPack = p;
            save();
            return true;
        }
        return false;
    }

    function setTextFont(font) {
        if (font && typeof font === "string") {
            jsonAdapter.appearance.textFont = font.trim();
            save();
        }
    }

    function setMonoFont(font) {
        if (font && typeof font === "string") {
            jsonAdapter.appearance.monoFont = font.trim();
            save();
        }
    }

    function setTextSize(size) {
        var sz = parseInt(size, 10);
        if (!isNaN(sz) && sz >= 8 && sz <= 32) {
            if (jsonAdapter.appearance.textSize === sz) return true;
            jsonAdapter.appearance.textSize = sz;
            save();
            return true;
        }
        return false;
    }

    function setDnd(enabled) {
        jsonAdapter.notifications.dnd = Boolean(enabled);
        save();
    }

    function setDnsProvider(provider) {
        if (provider && typeof provider === "string") {
            jsonAdapter.network.dnsProvider = provider.trim();
            save();
        }
    }

    function setBluetoothAutoConnect(enabled) {
        var next = Boolean(enabled);
        if (jsonAdapter.bluetooth.autoConnect !== next) {
            jsonAdapter.bluetooth.autoConnect = next;
            save();
        }
    }

    function setLastBluetoothDevice(address, name) {
        var addr = address ? String(address).trim().toUpperCase() : "";
        if (!addr) return;
        var devName = name ? String(name).trim() : "";
        var changed = (jsonAdapter.bluetooth.lastDeviceAddress !== addr) ||
                      (devName !== "" && jsonAdapter.bluetooth.lastDeviceName !== devName);
        if (changed) {
            jsonAdapter.bluetooth.lastDeviceAddress = addr;
            if (devName !== "") {
                jsonAdapter.bluetooth.lastDeviceName = devName;
            }
            save();
        }
    }

    function clearLastBluetoothDevice() {
        if (jsonAdapter.bluetooth.lastDeviceAddress !== "" || jsonAdapter.bluetooth.lastDeviceName !== "") {
            jsonAdapter.bluetooth.lastDeviceAddress = "";
            jsonAdapter.bluetooth.lastDeviceName = "";
            save();
        }
    }

    function setMaxVolume(val) {
        var v = parseInt(val, 10);
        if (isNaN(v)) return false;
        v = Math.max(100, Math.min(150, v));
        if (jsonAdapter.audio.maxVolume !== v) {
            jsonAdapter.audio.maxVolume = v;
            save();
        }
        return true;
    }

    function setBorder(key, val) {
        if (jsonAdapter.borders[key] !== undefined) {
            jsonAdapter.borders[key] = Boolean(val);
            save();
        }
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "config"

        function get(): string {
            return JSON.stringify({
                session: {
                    powerProfile: root.session.powerProfile,
                    wifi: root.session.wifi,
                    bluetooth: root.session.bluetooth,
                    touchpadName: root.session.touchpadName,
                    touchpadEnabled: root.session.touchpadEnabled,
                    backlight: root.session.backlight,
                    brightness: root.session.brightness,
                    outputName: root.session.outputName,
                    outputVolume: root.session.outputVolume,
                    outputMuted: root.session.outputMuted
                },
                bar: {
                    visible: root.bar.visible,
                    pillStyle: root.bar.pillStyle,
                    showBorder: root.bar.showBorder,
                    batteryStyle: root.bar.batteryStyle
                },
                appearance: {
                    theme: root.appearance.theme,
                    wallpaper: root.appearance.wallpaper,
                    blurEnabled: root.appearance.blurEnabled,
                    iconPack: root.appearance.iconPack,
                    textFont: root.appearance.textFont,
                    monoFont: root.appearance.monoFont,
                    textSize: root.appearance.textSize
                },
                notifications: {
                    dnd: root.notifications.dnd
                },
                network: {
                    dnsProvider: root.network.dnsProvider
                },
                bluetooth: {
                    autoConnect: root.bluetooth.autoConnect,
                    lastDeviceAddress: root.bluetooth.lastDeviceAddress,
                    lastDeviceName: root.bluetooth.lastDeviceName
                },
                audio: {
                    maxVolume: root.audio.maxVolume
                },
                borders: {
                    polkitInput: root.borders.polkitInput
                }
            }, null, 2);
        }

        function setPillStyle(style: string): string {
            return root.setPillStyle(style) ? "ok" : "error";
        }

        function setBatteryStyle(style: string): string {
            return root.setBatteryStyle(style) ? "ok" : "error";
        }

        function setIconPack(pack: string): string {
            return root.setIconPack(pack) ? "ok" : "error";
        }

        function setTextSize(size: int): string {
            return root.setTextSize(size) ? "ok" : "error";
        }

        function setTextFont(font: string): string {
            root.setTextFont(font);
            return "ok";
        }

        function setTheme(theme: string): string {
            root.setTheme(theme);
            return "ok";
        }

        function setBlurEnabled(val: bool): string {
            root.setBlurEnabled(val);
            return "ok";
        }

        function setDnd(val: bool): string {
            root.setDnd(val);
            return "ok";
        }

        function setBluetoothAutoConnect(val: bool): string {
            root.setBluetoothAutoConnect(val);
            return "ok";
        }

        function setMaxVolume(val: int): string {
            return root.setMaxVolume(val) ? "ok" : "error";
        }

        function ping(): string {
            return "pong";
        }
    }
}
