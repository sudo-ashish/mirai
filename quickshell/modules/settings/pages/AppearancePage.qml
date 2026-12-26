import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"
import "../components"

ColumnLayout {
    id: root

    property string searchQuery: ""
    signal navigateRequested(string route)

    spacing: 20
    width: parent ? parent.width : 600

    function matchesQuery(text) {
        var q = root.searchQuery.trim().toLowerCase();
        if (q.length === 0 || "appearance".indexOf(q) !== -1) return false;
        return String(text || "").toLowerCase().indexOf(q) !== -1;
    }

    readonly property string activeWallpaperLabel: {
        var wp = WallpaperService.activeWallpaper || "";
        if (!wp) return "Choose...";
        var parts = wp.split("/");
        var file = parts[parts.length - 1] || "";
        var dot = file.lastIndexOf(".");
        return dot > 0 ? file.substring(0, dot) : (file.length > 0 ? file : "Choose...");
    }

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: "palette"
        title: "Appearance"
        subtitle: "Theme, wallpaper, typography, bar layout, and surface borders."
    }

    // =========================================================================
    // 1. Theme & Wallpaper Navigation Card
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true

        SettingsRow {
            title: "Theme"
            valueText: ThemeService.currentThemeId
            showArrow: true
            clickable: true
            showDivider: true
            highlighted: root.matchesQuery("theme palette color")
            onClicked: root.navigateRequested("appearance/theme")
        }

        SettingsRow {
            title: "Wallpaper"
            valueText: root.activeWallpaperLabel
            showArrow: true
            clickable: true
            showDivider: false
            highlighted: root.matchesQuery("wallpaper background image")
            onClicked: root.navigateRequested("appearance/wallpaper")
        }
    }

    // =========================================================================
    // 2. Visual Effects
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Effects"

        SettingsToggleRow {
            title: "Dual-alpha compositor blur"
            subtitle: "Synchronize blur and surface opacity across Mirai, active windows, and terminal"
            checked: ThemeService.blurEnabled
            showDivider: false
            highlighted: root.matchesQuery("blur opacity transparency compositor")
            onToggled: function(c) {
                ThemeService.setBlurEnabled(c);
            }
        }
    }

    // =========================================================================
    // 3. Typography & Icons
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Typography & Icons"

        SettingsSliderRow {
            title: "Font size"
            value: ConfigService.appearance.textSize
            valueLabel: ConfigService.appearance.textSize + " pt"
            stops: [9, 10, 11, 12, 14, 16, 20]
            from: 9
            to: 20
            showDivider: true
            highlighted: root.matchesQuery("font size text scale pt")
            onMoved: function(val) {
                ConfigService.setTextSize(Math.round(val));
            }
        }

        SettingsRow {
            title: "Body font"
            showDivider: true
            highlighted: root.matchesQuery("body text font ui family")

            SettingsDropdown {
                model: Fonts.availableFonts && Fonts.availableFonts.length > 0
                    ? Fonts.availableFonts
                    : [ConfigService.appearance.textFont]
                currentValue: ConfigService.appearance.textFont
                onSelected: function(f) {
                    if (f) ConfigService.setTextFont(f);
                }
            }
        }

        SettingsRow {
            title: "Monospace font"
            showDivider: true
            highlighted: root.matchesQuery("mono monospace code font")

            SettingsDropdown {
                model: Fonts.availableFonts && Fonts.availableFonts.length > 0
                    ? Fonts.availableFonts
                    : [ConfigService.appearance.monoFont]
                currentValue: ConfigService.appearance.monoFont
                onSelected: function(f) {
                    if (f) ConfigService.setMonoFont(f);
                }
            }
        }

        SettingsRow {
            title: "Icon pack"
            subtitle: "Material Symbols or Nerd Font glyphs rendered consistently shell-wide"
            showDivider: false
            highlighted: root.matchesQuery("icon pack material nerd glyph")

            ColumnLayout {
                spacing: 8
                Layout.alignment: Qt.AlignRight

                SettingsSegmentedControl {
                    model: [
                        { label: "Material Symbols", value: "material" },
                        { label: "Nerd Font", value: "nerd" }
                    ]
                    currentValue: ConfigService.appearance.iconPack
                    onSelected: function(idx, val) {
                        ConfigService.setIconPack(val);
                    }
                }

                // Live 5-Icon Preview Strip
                Row {
                    spacing: 12
                    Layout.alignment: Qt.AlignHCenter

                    MiraiIcon { name: "wifi"; size: Fonts.scale(17); color: ThemeService.accent }
                    MiraiIcon { name: "bluetooth"; size: Fonts.scale(17); color: ThemeService.accent }
                    MiraiIcon { name: "volumeHigh"; size: Fonts.scale(17); color: ThemeService.accent }
                    MiraiIcon { name: "batteryFull"; size: Fonts.scale(17); color: ThemeService.accent }
                    MiraiIcon { name: "palette"; size: Fonts.scale(17); color: ThemeService.accent }
                }
            }
        }
    }

    // =========================================================================
    // 4. Bar & Layout
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Bar & Layout"

        SettingsRow {
            title: "Pill layout style"
            subtitle: "Centered notch width expansion behavior"
            showDivider: true
            highlighted: root.matchesQuery("pill style compact clock")

            SettingsSegmentedControl {
                model: [
                    { label: "Compact", value: "compact" },
                    { label: "Clock Pill", value: "clock" }
                ]
                currentValue: ConfigService.bar.pillStyle
                onSelected: function(idx, val) {
                    ConfigService.setPillStyle(val);
                }
            }
        }

        SettingsToggleRow {
            title: "Show top bar"
            subtitle: "Toggle visibility of the top layer-shell bar"
            checked: ConfigService.bar.visible
            showDivider: true
            highlighted: root.matchesQuery("show hide top bar visible")
            onToggled: function(c) {
                ConfigService.setBarVisible(c);
            }
        }

        SettingsRow {
            title: "Battery indicator"
            subtitle: "Icon only, or percentage and battery status"
            showDivider: false
            highlighted: root.matchesQuery("battery indicator icon percentage")

            SettingsSegmentedControl {
                model: [
                    { label: "Icon Only", value: "icon" },
                    { label: "Percent & Status", value: "percentage" }
                ]
                currentValue: ConfigService.bar.batteryStyle
                onSelected: function(idx, val) {
                    ConfigService.setBatteryStyle(val);
                }
            }
        }
    }

    // =========================================================================
    // 5. Surface Borders
    // =========================================================================
    SettingsSection {
        Layout.fillWidth: true
        title: "Surface Borders"

        SettingsToggleRow {
            title: "Top bar border"
            subtitle: "Draw accent border around the top notch pill bar"
            checked: ConfigService.bar.showBorder
            showDivider: true
            highlighted: root.matchesQuery("border top bar")
            onToggled: function(c) {
                ConfigService.setBarShowBorder(c);
            }
        }

        SettingsToggleRow {
            title: "Polkit password input border"
            subtitle: "Outline the authentication password input field"
            checked: ConfigService.borders.polkitInput
            showDivider: true
            highlighted: root.matchesQuery("border polkit password")
            onToggled: function(c) {
                ConfigService.setBorder("polkitInput", c);
            }
        }

        SettingsToggleRow {
            title: "Power switch border"
            subtitle: "Outline the power dock switch cards"
            checked: ConfigService.borders.powerSwitch
            showDivider: true
            highlighted: root.matchesQuery("border power switch")
            onToggled: function(c) {
                ConfigService.setBorder("powerSwitch", c);
            }
        }

        SettingsToggleRow {
            title: "Theme card border"
            subtitle: "Outline cards in theme carousel"
            checked: ConfigService.borders.themeCard
            showDivider: true
            highlighted: root.matchesQuery("border theme card")
            onToggled: function(c) {
                ConfigService.setBorder("themeCard", c);
            }
        }

        SettingsToggleRow {
            title: "Wallpaper card border"
            subtitle: "Outline cards in wallpaper carousel"
            checked: ConfigService.borders.wallpaperCard
            showDivider: false
            highlighted: root.matchesQuery("border wallpaper card")
            onToggled: function(c) {
                ConfigService.setBorder("wallpaperCard", c);
            }
        }
    }
}
