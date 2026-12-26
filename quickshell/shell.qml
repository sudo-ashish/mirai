//@ pragma IconTheme Yaru-blue
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import "theme"
import "services"
import "components"
import "modules/bar"
import "modules/launcher"
import "modules/pkg"
import "modules/osd"
import "modules/polkit"
import "modules/notifications"
import "modules/settings"
import "modules/switcher"

ShellRoot {
    id: root

    // Suppress reload popups
    readonly property var _noReloadPopup: (typeof Quickshell.inhibitReloadPopup === "function")
        ? Quickshell.inhibitReloadPopup()
        : null

    // Ensure all background services are instantiated at shell startup
    readonly property var _services: [
        ConfigService,
        ThemeService,
        IconService,
        WallpaperService,
        HyprlandService,
        AudioService,
        BluetoothService,
        NetworkService,
        PowerService,
        BrightnessService,
        MediaService,
        OsdService,
        NotificationService,
        PackageService,
        ClipboardService,
        ShelfService,
        SysmonService,
        ShortcutsService
    ]

    Component.onCompleted: {
        if (typeof Quickshell.inhibitReloadPopup === "function") {
            Quickshell.inhibitReloadPopup();
        }
    }

    Connections {
        target: Quickshell
        function onReloadCompleted() {
            if (typeof Quickshell.inhibitReloadPopup === "function") {
                Quickshell.inhibitReloadPopup();
            }
        }
        function onReloadFailed(errorString) {
            if (typeof Quickshell.inhibitReloadPopup === "function") {
                Quickshell.inhibitReloadPopup();
            }
        }
    }

    // =========================================================================
    // Multi-Monitor Screen Scope Pill Bar
    // =========================================================================
    Variants {
        model: Quickshell.screens

        PillBar {
            required property var modelData
            screen: modelData
        }
    }

    // =========================================================================
    // Root Overlays
    // =========================================================================
    AppLauncher {
        id: launcher
    }

    PowerConfirmDialog {
        id: powerConfirm
    }

    Polkit {
        id: polkit
    }

    Osd {
        id: osd
    }

    Notifications {
        id: notifications
    }

    Variants {
        model: Quickshell.screens

        PkgOverlay {
            required property var modelData
            screen: modelData
        }
    }

    // Settings Window
    SettingsWindow {
        id: settingsWin
    }

    // Windows-style Alt+Tab Active Workspace Preview Switcher
    WorkspaceSwitcher {
        id: workspaceSwitcher
    }

    // =========================================================================
    // Bar IPC Handler
    // =========================================================================
    IpcHandler {
        target: "bar"

        function toggle(): string {
            var next = !ConfigService.bar.visible;
            ConfigService.setBarVisible(next);
            return next ? "visible" : "hidden";
        }

        function hide(): string {
            ConfigService.setBarVisible(false);
            return "hidden";
        }

        function show(): string {
            ConfigService.setBarVisible(true);
            return "visible";
        }

        function isVisible(): bool {
            return ConfigService.bar.visible;
        }

        function ping(): string {
            return "pong";
        }
    }

    // =========================================================================
    // Core Root Shell IPC Target
    // =========================================================================
    IpcHandler {
        target: "shell"

        function ping(): string {
            return "pong";
        }

        function reload(): string {
            Quickshell.reload();
            return "reloading";
        }

        function quit(): string {
            Quickshell.quit();
            return "quitting";
        }
    }
}
