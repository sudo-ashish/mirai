pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Scope {
    id: root

    // =========================================================================
    // Native UPower Battery State
    // =========================================================================
    readonly property UPowerDevice displayDevice: UPower.displayDevice

    readonly property bool hasBattery: displayDevice !== null && displayDevice.isPresent
    readonly property int percentage: displayDevice ? Math.round(displayDevice.percentage * 100) : 100
    readonly property bool isCharging: displayDevice !== null && displayDevice.state === UPowerDeviceState.Charging
    readonly property bool isPluggedIn: !UPower.onBattery
    readonly property int state: displayDevice ? displayDevice.state : UPowerDeviceState.Unknown
    readonly property string statusIconKey: {
        if (!hasBattery) return "";
        switch (state) {
            case UPowerDeviceState.Charging:
                return "bolt";
            case UPowerDeviceState.FullyCharged:
            case UPowerDeviceState.PendingCharge:
                return "powerPlug";
            case UPowerDeviceState.Empty:
                return "warning";
            case UPowerDeviceState.Discharging:
            case UPowerDeviceState.PendingDischarge:
                return percentage <= 20 ? "warning" : "";
            default:
                return "";
        }
    }
    readonly property real timeToFull: displayDevice ? displayDevice.timeToFull : 0
    readonly property real timeToEmpty: displayDevice ? displayDevice.timeToEmpty : 0
    readonly property real changeRate: displayDevice ? displayDevice.changeRate : 0

    property string batterySizeWh: "45Wh"
    property string cycleCount: "-"
    property string chargingRate: "-"
    readonly property string timeLabel: isCharging ? "Time to full" : "Time to empty"
    readonly property string timeEstimate: {
        var sec = isCharging ? timeToFull : timeToEmpty;
        if (!sec || sec <= 0) return "-";
        var m = Math.floor(sec / 60);
        var h = Math.floor(m / 60);
        m = m % 60;
        if (h > 0) return h + "h " + m + "m";
        return m + "m";
    }

    function refreshBatteryMetrics() {
        if (!root.batMetricsProc.running) {
            root.batMetricsProc.running = true;
        }
    }

    property Process batMetricsProc: Process {
        command: [
            "sh", "-c",
            "b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1)\n" +
            "if [ -n \"$b\" ]; then\n" +
            "  ef=$(cat \"$b/energy_full\" 2>/dev/null || cat \"$b/charge_full\" 2>/dev/null || echo 0)\n" +
            "  cycles=$(cat \"$b/cycle_count\" 2>/dev/null || echo \"-\")\n" +
            "  pn=$(cat \"$b/power_now\" 2>/dev/null || cat \"$b/current_now\" 2>/dev/null || echo 0)\n" +
            "  size=\"-\"\n" +
            "  if [ \"$ef\" -gt 0 ]; then size=\"$(( ef / 1000000 ))Wh\"; fi\n" +
            "  rate=\"-\"\n" +
            "  if [ \"$pn\" -gt 0 ]; then rate=\"$(( pn / 1000000 ))W\"; fi\n" +
            "  echo \"$size\t$cycles\t$rate\"\n" +
            "fi\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                var parts = line.trim().split("\t");
                if (parts.length >= 3) {
                    if (parts[0] && parts[0] !== "-") root.batterySizeWh = parts[0];
                    if (parts[1]) root.cycleCount = parts[1];
                    if (parts[2]) root.chargingRate = parts[2];
                }
            }
        }
    }

    property Timer batPollTimer: Timer {
        interval: 5000
        repeat: true
        running: root.hasBattery
        triggeredOnStart: true
        onTriggered: root.refreshBatteryMetrics()
    }

    readonly property string iconKey: {
        if (!hasBattery) return "power";
        if (isCharging) return "batteryCharging";
        if (percentage <= 15) return "batteryLow";
        return "batteryFull";
    }

    // =========================================================================
    // Native PowerProfiles Integration
    // =========================================================================
    readonly property int activeProfile: PowerProfiles.profile

    readonly property string profileId: {
        switch (activeProfile) {
            case PowerProfile.PowerSaver: return "power-saver";
            case PowerProfile.Balanced: return "balanced";
            case PowerProfile.Performance: return "performance";
            default: return "balanced";
        }
    }

    readonly property string profileName: {
        switch (activeProfile) {
            case PowerProfile.PowerSaver: return "Power Saver";
            case PowerProfile.Balanced: return "Balanced";
            case PowerProfile.Performance: return "Performance";
            default: return "Balanced";
        }
    }

    readonly property string profileIconKey: {
        switch (activeProfile) {
            case PowerProfile.PowerSaver: return "powerSaver";
            case PowerProfile.Balanced: return "balanced";
            case PowerProfile.Performance: return "performance";
            default: return "balanced";
        }
    }

    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile
    SessionPreference {
        id: profilePreference
        key: "powerProfile"
        actual: root.profileId
        available: true
        choices: root.hasPerformance ? ["power-saver", "balanced", "performance"] : ["power-saver", "balanced"]
        onApply: value => {
            PowerProfiles.profile = value === "performance" ? PowerProfile.Performance
                : value === "power-saver" ? PowerProfile.PowerSaver : PowerProfile.Balanced;
        }
    }

    function setProfile(profile) {
        if (profile === PowerProfile.PowerSaver) profile = "power-saver";
        if (profile === PowerProfile.Balanced) profile = "balanced";
        if (profile === PowerProfile.Performance) profile = "performance";
        const value = String(profile).toLowerCase().trim().replace(/ /g, "-");
        return profilePreference.request(value === "saver" ? "power-saver" : value);
    }

    function cycleProfile() {
        const options = profilePreference.choices;
        const index = options.indexOf(profilePreference.pending || root.profileId);
        return root.setProfile(options[(index + 1) % options.length]);
    }

    // =========================================================================
    // Session Actions & Confirmation State
    // =========================================================================
    property bool powerMenuOpen: false
    property bool confirmOpen: false
    property string confirmAction: ""
    property string confirmTitle: ""
    property string confirmMessage: ""
    property string confirmIconKey: "power"
    property var targetScreen: null

    function requestShutdown(screen) {
        root.targetScreen = screen || null;
        root.confirmAction = "shutdown";
        root.confirmTitle = "Power Off System";
        root.confirmMessage = "Are you sure you want to turn off your computer?";
        root.confirmIconKey = "power";
        root.confirmOpen = true;
    }

    function requestReboot(screen) {
        root.targetScreen = screen || null;
        root.confirmAction = "reboot";
        root.confirmTitle = "Restart System";
        root.confirmMessage = "Are you sure you want to restart your computer?";
        root.confirmIconKey = "reboot";
        root.confirmOpen = true;
    }

    function cancelConfirm() {
        root.confirmOpen = false;
        root.confirmAction = "";
    }

    function executeConfirmed() {
        var act = root.confirmAction;
        root.cancelConfirm();
        if (act === "shutdown") {
            root.shutdown();
        } else if (act === "reboot") {
            root.reboot();
        }
    }

    function lock() {
        Quickshell.execDetached(["sh", "-c", "loginctl lock-session 2>/dev/null || hyprlock || true"]);
    }

    function suspend() {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function logout() {
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch exit 2>/dev/null || loginctl terminate-user $USER || true"]);
    }

    function reboot() {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function shutdown() {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "power"

        function lock(): string {
            root.lock();
            return "ok";
        }

        function suspend(): string {
            root.suspend();
            return "ok";
        }

        function logout(): string {
            root.logout();
            return "ok";
        }

        function reboot(): string {
            root.reboot();
            return "ok";
        }

        function shutdown(): string {
            root.shutdown();
            return "ok";
        }

        function setProfile(profile: string): string {
            return root.setProfile(profile) ? root.profileName : "error";
        }

        function cycleProfile(): string {
            root.cycleProfile();
            return root.profileName;
        }

        function ping(): string {
            return "pong";
        }
    }
}
