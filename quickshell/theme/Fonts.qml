pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

QtObject {
    id: root

    // =========================================================================
    // Reactive Font Family Properties Bound to ConfigService
    // =========================================================================
    readonly property string uiFont: ConfigService.appearance.textFont || "JetBrainsMono Nerd Font"
    readonly property string monoFont: ConfigService.appearance.monoFont || "JetBrainsMono Nerd Font"
    readonly property int baseTextSize: ConfigService.appearance.textSize || 12

    // =========================================================================
    // Responsive Scalar Sizing Engine
    // =========================================================================
    function scale(px) {
        return Math.max(6, Math.round(px * (baseTextSize / 12.0)));
    }

    // Semantic Size Tokens Scaled Proportionally
    readonly property int sizeXs: scale(9)
    readonly property int sizeSm: scale(10)
    readonly property int sizeSmall: sizeSm
    readonly property int sizeDefault: scale(11)
    readonly property int sizeRegular: sizeDefault
    readonly property int sizeBase: scale(12)
    readonly property int sizeMd: scale(13)
    readonly property int sizeMedium: sizeMd
    readonly property int sizeLg: scale(15)
    readonly property int sizeLarge: sizeLg
    readonly property int sizeXl: scale(18)
    readonly property int sizeTitle: sizeXl
    readonly property int size2xl: scale(22)
    readonly property int sizeDisplay: size2xl
    readonly property int size3xl: scale(28)
    readonly property int sizeHero: size3xl
    readonly property int sizeGiant: scale(36)

    // Font Weights
    readonly property int weightNormal: Font.Normal
    readonly property int weightMedium: Font.Medium
    readonly property int weightSemiBold: Font.DemiBold
    readonly property int weightBold: Font.Bold

    // =========================================================================
    // Installed System Font Families Enumeration
    // =========================================================================
    property var availableFonts: []
    property bool _fontsLoaded: false

    property var _tempFontList: []
    property var _seenFonts: ({})

    property Process _fontListProc: Process {
        id: proc
        command: [
            "sh", "-c",
            "fc-list : family | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$' | sort -u"
        ]
        stdout: SplitParser {
            onRead: line => {
                var f = line.trim();
                if (f.length > 0 && !root._seenFonts[f]) {
                    root._seenFonts[f] = true;
                    root._tempFontList.push(f);
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode === 0 && root._tempFontList.length > 0) {
                root.availableFonts = root._tempFontList;
                root._fontsLoaded = true;
            }
        }
    }

    function refreshFonts() {
        root._tempFontList = [];
        root._seenFonts = ({});
        _fontListProc.running = true;
    }

    function ensureFontsLoaded() {
        if (root._fontsLoaded || _fontListProc.running) return;
        refreshFonts();
    }
}
