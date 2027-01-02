#!/usr/bin/env bash
# Exercise real Settings, using a private desktop session and a fake update endpoint.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp -r quickshell/{components,modules,services,theme} "$work"
cat >"$work/services/NetworkService.qml" <<'QML'
pragma Singleton
import QtQuick
QtObject { property bool isWiredConnected: false; property bool isWifiConnected: false }
QML
mkdir -p "$work/data/mirai" "$work/run" "$work/bin"
chmod 700 "$work/run"
cat >"$work/bin/mirai" <<'SH'
#!/bin/sh
case "$2" in
    status) echo '{"installed":"123abcd","message":"Ready"}' ;;
    check) echo '{"installed":"123abcd","available":true,"latest":"456def","message":"Update available","changes":"Test release"}' ;;
    info) echo '{"Kernel":"Test kernel"}' ;;
    *) exit 2 ;;
esac
SH
chmod +x "$work/bin/mirai"
cat >"$work/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "modules/settings"
import "services"
ShellRoot {
    SettingsWindow { id: settings }
    Component.onCompleted: settings.openPage("about")
    Timer {
        interval: 700
        running: true
        onTriggered: {
            if (UpdateService.report.installed !== "123abcd") return
            settings.searchQuery = "refresh"
            if (settings.results[0].id !== "displays") return
            settings.searchQuery = ""
            UpdateService.check(false)
        }
    }
    Timer {
        interval: 1800
        running: true
        onTriggered: {
            if (!UpdateService.available || settings.activeRoute !== "about") return
            console.log("SETTINGS_TEST_PASSED")
            Qt.quit()
        }
    }
}
QML
env -i HOME="$work" XDG_DATA_HOME="$work/data" XDG_RUNTIME_DIR="$work/run" PATH="$work/bin:/usr/bin" LANG=C.UTF-8 \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/unavailable" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    timeout 8 dbus-run-session -- qs -p "$work/shell.qml" 2>&1 | tee "$work/log"
grep -q SETTINGS_TEST_PASSED "$work/log"
if grep -E 'ERROR|unavailable|Non-existent|ReferenceError|TypeError|is not a type|Cannot assign|Binding loop' "$work/log"; then exit 1; fi
