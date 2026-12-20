pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // =========================================================================
    // OSD Toast Display State
    // =========================================================================
    property bool visible: false
    property string type: ""          // "volume", "mic", "brightness", "capslock", "numlock", "bluetooth", "refreshrate", "touchpad"
    property real value: 0.0          // 0.0 to 1.0 (or > 1.0 for volume boost)
    property string label: ""         // E.g. "80%", "Muted", "Caps Lock: ON"
    property string iconKey: ""       // Semantic key from Icons.qml

    property Timer _hideTimer: Timer {
        interval: 1800
        repeat: false
        onTriggered: {
            root.visible = false;
        }
    }

    function showToast(toastType, toastValue, toastLabel, toastIconKey) {
        root.type = toastType || "volume";
        root.value = Math.max(0.0, toastValue || 0.0);
        root.label = toastLabel || "";
        root.iconKey = toastIconKey || "speaker";
        root.visible = true;

        _hideTimer.restart();
    }

    function close() {
        _hideTimer.stop();
        root.visible = false;
    }

    // =========================================================================
    // Delegated Audio Actions
    // =========================================================================
    function showVolumeToast() {
        var vol = AudioService.volume;
        var muted = AudioService.muted;
        var label = muted ? "Muted" : Math.round(vol * 100) + "%";
        var icon = muted ? "volumeMute" : AudioService.sinkIconKey;
        showToast("volume", vol, label, icon);
    }

    function handleOutputVolume(action) {
        switch (action) {
            case "raise":
                AudioService.stepVolume(0.05);
                break;
            case "lower":
                AudioService.stepVolume(-0.05);
                break;
            case "raise-fine":
                AudioService.stepVolume(0.01);
                break;
            case "lower-fine":
                AudioService.stepVolume(-0.01);
                break;
            case "mute-toggle":
                AudioService.toggleMute();
                break;
        }
        showVolumeToast();
    }

    function handleInputVolume(action) {
        switch (action) {
            case "mute-toggle":
                AudioService.toggleInputMute();
                break;
            case "raise":
                AudioService.stepInputVolume(0.05);
                break;
            case "lower":
                AudioService.stepInputVolume(-0.05);
                break;
        }
        var muted = AudioService.inputMuted;
        var icon = muted ? "micOff" : AudioService.sourceIconKey;
        showToast("mic", AudioService.inputVolume, muted ? "Mic Muted" : Math.round(AudioService.inputVolume * 100) + "%", icon);
    }

    // =========================================================================
    // Delegated Brightness Actions
    // =========================================================================
    function showBrightnessToast() {
        showToast("brightness", BrightnessService.brightness, BrightnessService.brightnessLabel, BrightnessService.iconKey);
    }

    function handleBrightness(action) {
        switch (action) {
            case "raise":
                BrightnessService.stepBrightness(0.05);
                break;
            case "lower":
                BrightnessService.stepBrightness(-0.05);
                break;
            case "raise-fine":
                BrightnessService.stepBrightness(0.01);
                break;
            case "lower-fine":
                BrightnessService.stepBrightness(-0.01);
                break;
        }
        showBrightnessToast();
    }

    // =========================================================================
    // Zero-CPU Lockstate Monitor Daemon (CapsLock / NumLock)
    // =========================================================================
    property Process _lockstateProc: Process {
        id: lockProc
        command: ["mirai-lockstate-monitor"]
        stdout: SplitParser {
            onRead: line => {
                var l = line.trim();
                if (l === "CAPSLOCK:ON") {
                    root.showToast("capslock", 1.0, "Caps Lock: ON", "keyboard");
                } else if (l === "CAPSLOCK:OFF") {
                    root.showToast("capslock", 0.0, "Caps Lock: OFF", "keyboard");
                } else if (l === "NUMLOCK:ON") {
                    root.showToast("numlock", 1.0, "Num Lock: ON", "numlock");
                } else if (l === "NUMLOCK:OFF") {
                    root.showToast("numlock", 0.0, "Num Lock: OFF", "numlock");
                }
            }
        }
    }

    // =========================================================================
    // System Event Listeners (Bluetooth & Hyprland)
    // =========================================================================
    Connections {
        target: BluetoothService
        function onDeviceConnected(name) {
            root.showToast("bluetooth", 1.0, "Connected: " + name, "bluetoothConnected");
        }
        function onDeviceDisconnected(name) {
            root.showToast("bluetooth", 0.0, "Disconnected: " + name, "bluetoothOff");
        }
        function onPasskeyDisplay(address, code) {
            root.showToast("bluetooth", 1.0, "Pair Key: " + code, "bluetooth");
        }
    }

    Connections {
        target: HyprlandService
        function onRefreshRateChanged(hz, mode, mon) {
            root.showToast("refreshrate", hz / 240.0, "Display: " + hz + "Hz", "display");
        }
        function onTouchpadChanged(enabled) {
            root.showToast("touchpad", enabled ? 1.0 : 0.0, "Trackpad: " + (enabled ? "ON" : "OFF"), enabled ? "trackpad" : "trackpadOff");
        }
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "osd"

        function outputVolume(action: string): string {
            root.handleOutputVolume(action);
            return root.label;
        }

        function inputVolume(action: string): string {
            root.handleInputVolume(action);
            return root.label;
        }

        function brightness(action: string): string {
            root.handleBrightness(action);
            return root.label;
        }

        function refreshRate(): string {
            HyprlandService.toggleRefreshRate();
            return root.label;
        }

        function trigger(toastType: string, val: real, lbl: string, icon: string): string {
            root.showToast(toastType, val, lbl, icon);
            return "ok";
        }

        function close(): string {
            root.close();
            return "closed";
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        lockProc.running = true;
    }
}
