pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // =========================================================================
    // Strictly Backlight State & Properties
    // =========================================================================
    property bool available: false
    property real brightness: 0.8
    property int maxBrightness: 100
    property string deviceName: ""

    readonly property string brightnessLabel: Math.round(brightness * 100) + "%"

    function calculateBrightnessName(pct) {
        var p = Math.round(pct);
        if (p >= 95) return "SUN BLAST";
        if (p >= 80) return "SOLAR FLARE";
        if (p >= 65) return "GOLDEN HOUR";
        if (p >= 45) return "EVEN DAY";
        if (p >= 30) return "SOFT GLOW";
        if (p >= 20) return "LAMP LIGHT";
        if (p >= 10) return "CANDLELIT";
        return "NIGHT OWL";
    }

    readonly property string brightnessName: calculateBrightnessName(brightness * 100)

    readonly property string iconKey: {
        var pct = brightness * 100;
        if (pct < 33) return "brightnessLow";
        if (pct < 66) return "brightnessMedium";
        return "brightnessHigh";
    }

    // =========================================================================
    // Initial Device Discovery & sysfs Read
    // =========================================================================
    property Process _discoverProc: Process {
        id: discProc
        command: [
            "sh", "-c",
            "for dev in /sys/class/backlight/*; do\n" +
            "  if [ -d \"$dev\" ]; then\n" +
            "    name=$(basename \"$dev\")\n" +
            "    cur=$(cat \"$dev/brightness\" 2>/dev/null || echo 0)\n" +
            "    max=$(cat \"$dev/max_brightness\" 2>/dev/null || echo 100)\n" +
            "    echo \"$name\t$cur\t$max\"\n" +
            "    exit 0\n" +
            "  fi\n" +
            "done\n"
        ]
        stdout: SplitParser {
            onRead: line => {
                var parts = line.trim().split("\t");
                if (parts.length >= 3) {
                    root.deviceName = parts[0];
                    var cur = parseFloat(parts[1]) || 0;
                    var max = parseFloat(parts[2]) || 1;
                    root.maxBrightness = max;
                    root.brightness = Math.max(0.0, Math.min(1.0, cur / max));
                    root.available = true;
                }
            }
        }
    }

    function refreshBrightness() {
        if (!discProc.running) {
            discProc.running = true;
        }
    }

    // =========================================================================
    // Live Kernel udev Backlight Event Stream
    // =========================================================================
    property Process _udevMonitor: Process {
        id: udevProc
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        stdout: SplitParser {
            onRead: line => {
                root.refreshBrightness();
            }
        }
    }

    // =========================================================================
    // Mutations via brightnessctl
    // =========================================================================
    function setBrightness(pct) {
        var v = parseFloat(pct);
        if (v > 1.0) v = v / 100.0;
        v = Math.max(0.01, Math.min(1.0, v));
        var targetPct = Math.round(v * 100);

        Quickshell.execDetached(["brightnessctl", "set", targetPct + "%"]);
        root.brightness = v;
        return true;
    }

    function stepBrightness(delta) {
        var cur = root.brightness;
        var next = Math.max(0.01, Math.min(1.0, cur + delta));
        return setBrightness(next);
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "brightness"

        function get(): string {
            return root.brightnessLabel;
        }

        function set(pct: real): string {
            root.setBrightness(pct);
            return root.brightnessLabel;
        }

        function step(delta: real): string {
            root.stepBrightness(delta);
            return root.brightnessLabel;
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        discProc.running = true;
        udevProc.running = true;
    }
}
