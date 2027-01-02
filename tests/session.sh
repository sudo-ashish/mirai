#!/usr/bin/env bash
# Two real Quickshell starts, private IPC and simulated hardware.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/services" "$work/data/mirai" "$work/run"
chmod 700 "$work/run"
cp quickshell/services/{SessionPreference,ConfigService,MiraiPaths}.qml "$work/services/"
grep -E 'SessionPreference|ConfigService|MiraiPaths' quickshell/services/qmldir >"$work/services/qmldir"
cat >"$work/data/mirai/.config.json" <<'EOF'
{"appearance":{"textSize":14,"theme":"personal","wallpaper":"/example.png"},"bar":{"visible":false}}
EOF
cat >"$work/shell.qml" <<'EOF'
import QtQuick
import Quickshell
import "services"
ShellRoot {
    id: test
    property bool first: Quickshell.env("PHASE") === "save"
    property string backend: "balanced"
    property string radio: "on"
    SessionPreference {
        id: power
        key: "powerProfile"
        available: true
        choices: ["power-saver", "balanced"]
        actual: test.backend
        onApply: value => test.backend = value
    }
    SessionPreference {
        id: wifi
        key: "wifi"
        available: true
        choices: ["on", "off"]
        actual: test.radio
        onApply: value => test.radio = value
    }
    SessionPreference {
        id: failed
        key: "bluetooth"
        available: true
        choices: ["on", "off"]
        actual: "on"
        onApply: value => {}
    }
    Timer {
        running: true
        interval: test.first ? 250 : 1200
        onTriggered: {
            if (!ConfigService.ready || ConfigService.bar.visible ||
                    ConfigService.appearance.theme !== "personal" || ConfigService.appearance.wallpaper !== "/example.png")
                return;
            if (test.first) {
                if (ConfigService.appearance.textSize !== 14 || power.request("performance")) return;
                ConfigService.setTextSize(16);
                ConfigService.setDnd(true);
                power.request("power-saver");
                wifi.request("off");
                failed.request("off");
            } else if (ConfigService.appearance.textSize !== 16 || !ConfigService.notifications.dnd ||
                       test.backend !== "power-saver" || test.radio !== "off" || ConfigService.session.bluetooth !== "") {
                return;
            }
            console.log("SESSION_TEST_PASSED");
            Qt.quit();
        }
    }
}
EOF
for phase in save restore; do
    env -i HOME="$work" XDG_DATA_HOME="$work/data" XDG_RUNTIME_DIR="$work/run" PATH="$PATH" LANG=C.UTF-8 \
        PHASE="$phase" QT_QPA_PLATFORM=offscreen timeout 6 dbus-run-session -- qs -p "$work/shell.qml" 2>&1 | tee "$work/log"
    grep -q SESSION_TEST_PASSED "$work/log"
done

# Load the real service graph against a fake display, without access to a system bus.
mkdir "$work/bin"
cp quickshell/services/{Audio,Bluetooth,Brightness,Hyprland,Power,Network}Service.qml "$work/services/"
cp quickshell/services/{AudioModel,BluetoothDevices}.js "$work/services/"
grep -E '(Audio|Bluetooth|Brightness|Hyprland|Power|Network)Service' quickshell/services/qmldir >>"$work/services/qmldir"
printf '{}\n' > "$work/data/mirai/.config.json"
for tool in mirai-bluetooth udevadm pactl brightnessctl; do
    ln -s /usr/bin/true "$work/bin/$tool"
done
cp bin/mirai-display "$work/bin/"
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
if [ "$1" = monitors ]; then
    echo '[{"name":"DP-1","width":1920,"height":1080,"refreshRate":59.94,"scale":1,"availableModes":["1920x1080@144Hz"]}]'
else
    echo '{}'
fi
EOF
chmod +x "$work/bin/hyprctl"
cat >"$work/shell.qml" <<'EOF'
import QtQuick
import Quickshell
import Quickshell.Networking
import "services"
ShellRoot {
    Component.onCompleted: console.log("Service defaults", AudioService.maxVolume, BluetoothService.enabled,
        BrightnessService.available, HyprlandService.selectedMonitorName, PowerService.profileId, NetworkService.wifiEnabled)
    Timer {
        running: true
        interval: 1500
        onTriggered: {
            if (HyprlandService.selectedMonitorName !== "DP-1" || HyprlandService.maxRefreshRate !== 144 ||
                !NetworkService.needsPassword({security: WifiSecurityType.Wpa2Psk}) ||
                NetworkService.needsPassword({security: WifiSecurityType.Open})) return;
            console.log("SERVICES_TEST_PASSED");
            Qt.quit();
        }
    }
}
EOF
env -i HOME="$work" XDG_DATA_HOME="$work/data" XDG_RUNTIME_DIR="$work/run" PATH="$work/bin:/usr/bin" LANG=C.UTF-8 \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/unavailable" QT_QPA_PLATFORM=offscreen \
    timeout 7 dbus-run-session -- qs -p "$work/shell.qml" 2>&1 | tee "$work/log"
grep -q SERVICES_TEST_PASSED "$work/log"
