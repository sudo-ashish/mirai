pragma Singleton
import QtQuick
import Quickshell
import "../services"

QtObject {
    id: root

    // =========================================================================
    // Bar Dimensions & Layout Reactively Bound to ConfigService
    // =========================================================================
    readonly property bool barVisible: ConfigService.bar.visible
    readonly property string pillStyle: ConfigService.bar.pillStyle
    readonly property bool showBarBorder: ConfigService.bar.showBorder
    readonly property string batteryStyle: ConfigService.bar.batteryStyle

    readonly property int animDurationNormal: Motion.short3

    // Pill bar dimensions
    property int barHeight: Math.max(26, Math.round(Fonts.baseTextSize * 2.5))
    property int pillHeight: 32
    property int barRadius: 16
    property int barMarginHorizontal: 12
    property int barSpacing: 4
    property int barSectionSpacing: 8
    property int barButtonHeight: barHeight - 4

    // Border Toggles Bound directly to ConfigService.borders
    readonly property bool borderPolkitInput: ConfigService.borders.polkitInput
    readonly property bool borderPowerSwitch: ConfigService.borders.powerSwitch
    readonly property bool borderThemeCard: ConfigService.borders.themeCard
    readonly property bool borderWallpaperCard: ConfigService.borders.wallpaperCard

    // Backwards-compatible aliases
    readonly property alias barBorder: root.showBarBorder
    readonly property alias polkitInputBorder: root.borderPolkitInput
    readonly property alias polkitBorder: root.borderPolkitInput
    readonly property alias powerMenuSwitchBorder: root.borderPowerSwitch
    readonly property alias powerSwitchBorder: root.borderPowerSwitch
    readonly property alias themeSwitcherCardBorder: root.borderThemeCard
    readonly property alias themeCardBorder: root.borderThemeCard
    readonly property alias wallpaperSwitcherCardBorder: root.borderWallpaperCard
    readonly property alias wallpaperCardBorder: root.borderWallpaperCard

    // Widget icon sizes (px)
    property int barIconSize: Fonts.scale(16)
    property int batteryIconSize: Math.max(18, Math.round(Fonts.baseTextSize * (23 / 12.0)))
    property int audioIconSize: root.barIconSize
    property int bluetoothIconSize: root.barIconSize
    property int networkIconSize: root.barIconSize

    // Hyprland Workspaces Indicator Controls - adaptively scaled with global text size
    property int workspacesPaddingHorizontal: Math.max(2, Math.round(Fonts.baseTextSize * (4 / 12.0)))
    property int workspacesPaddingVertical: Math.max(2, Math.round(Fonts.baseTextSize * (3 / 12.0)))
    property int workspacesMargin: 0
    property int workspacesSpacing: Math.max(2, Math.round(Fonts.baseTextSize * (4 / 12.0)))
    property int workspacesDotSize: Math.max(4, Math.round(Fonts.baseTextSize * (7 / 12.0)))
    property int workspacesStarSize: Math.max(8, Math.round(Fonts.baseTextSize * (14 / 12.0)))
    property int workspacesIconSize: root.workspacesStarSize
    property int workspacesInactiveIconSize: Math.max(6, Math.round(Fonts.baseTextSize * (11 / 12.0)))
    property int workspacesIconOffsetX: 0
    property int workspacesIconOffsetY: 0
    property int workspacesCapsuleWidth: Math.max(16, Math.round(Fonts.baseTextSize * (24 / 12.0)))
    property int workspacesActiveCapsuleWidth: Math.max(30, Math.round(Fonts.baseTextSize * (39 / 12.0)))

    // =========================================================================
    // Corner Radii
    // =========================================================================
    property int radiusXs: 2
    property int radiusSmall: 4
    property int radiusMedium: 8
    property int radiusLarge: 12
    property int radiusXl: 14
    property int radiusPill: 24
    property int radiusFull: 9999

    // Semantic Component Radii
    property int buttonRadius: root.radiusSmall
    property int popupRadius: root.radiusMedium
    property int cardRadius: root.radiusLarge
    property int dialogRadius: root.radiusXl
    property int surfaceRadius: 10

    // =========================================================================
    // Borders & Outlines
    // =========================================================================
    property int borderWidthNone: 0
    property int borderWidthThin: 1
    property int borderWidthMedium: 2
    property int borderWidthThick: 3
    property int defaultBorderWidth: root.borderWidthThin

    // =========================================================================
    // Padding & Spacing
    // =========================================================================
    property int spacingXs: 2
    property int spacingSmall: 4
    property int spacingMedium: 8
    property int spacingLarge: 12
    property int spacingXl: 16

    property int paddingSmall: 6
    property int paddingMedium: 10
    property int paddingLarge: 14
    property int paddingXl: 20

    // Popup card geometry
    property int popupPadding: 12
    property int popupMargin: 8
    property int popupHeaderHeight: 38

    // Button & Control Dimensions
    property int buttonHeight: 32
    property int buttonPadding: 8

    // =========================================================================
    // Sliders
    // =========================================================================
    property int sliderWidth: 260
    property int sliderHeight: 34
    property int sliderTrackHeight: 8
    property int sliderTrackRadius: 4
    property int sliderKnobSize: 16
    property int sliderKnobRadius: 8
    property int sliderKnobBorderWidth: 2
    property int sliderSpacing: 10

    // Compact audio mixer slider
    property int audioSliderHeight: 22
    property int audioSliderTrackHeight: 4
    property int audioSliderTrackRadius: 2

    // =========================================================================
    // Toggle Switches (Corrected M3 Dimensions)
    // =========================================================================
    property int toggleTrackWidth: 40
    property int toggleTrackHeight: 22
    property int toggleTrackRadius: 2
    property int toggleThumbSize: 16
    property int toggleThumbRadius: 2
    property int toggleBorderWidth: 1

    // =========================================================================
    // On-Screen Display (OSD)
    // =========================================================================
    property int osdHeight: 48
    property int osdRadius: 24
    property int osdBottomMargin: 64
    property int osdSpacing: 14
    property int osdTrackWidth: 140
    property int osdTrackHeight: 6
    property int osdTrackRadius: 3

    // =========================================================================
    // Notifications
    // =========================================================================
    property int notificationWidth: 380
    property int notificationRadius: root.radiusLarge
    property int notificationRightMargin: 16
    property int notificationTopMargin: (root.barVisible ? root.barHeight : 0) + 12
    property int notificationSpacing: 8
    property int notificationUrgencyStripWidth: 4

    // =========================================================================
    // Application Launcher (580x540 Deck Card)
    // =========================================================================
    property int launcherWidth: 580
    property int launcherHeight: 540
    property int launcherModalWidth: 600
    property int launcherModalHeight: 560
    property int launcherRadius: 20
    property int launcherPadding: 14
    property int launcherItemHeight: 52
    property int launcherItemRadius: 10
    property int launcherIconSize: 32

    // =========================================================================
    // Power & Unified Menu
    // =========================================================================
    property int powerMenuRadiusActive: 14
    property int powerMenuRadiusInactive: 32
    property int powerMenuWidthPower: 380
    property int powerMenuHeightPower: 136
    property int powerMenuHeightTheme: 252
    property int powerMenuHeightWallpaper: 196

    // =========================================================================
    // Media Controls & Pills
    // =========================================================================
    property int mediaPillHeight: Fonts.scale(28)
    property int mediaPillRadius: root.radiusMedium
    property int mediaPopupWidth: 350
    property int mediaPopupHeight: 195
    property int mediaCardWidth: 340
    property int mediaCardHeight: 140
    property int mediaCardRadius: 22

    // =========================================================================
    // Opacity & Transparency Tokens Bound to ThemeService
    // =========================================================================
    readonly property bool blurEnabled: ThemeService.blurEnabled
    readonly property real baseOpacity: ThemeService.baseOpacity
    readonly property real elevatedOpacity: ThemeService.elevatedOpacity
    readonly property real layerOpacity: ThemeService.layerOpacity
    readonly property real scrimOpacity: ThemeService.scrimOpacity
    readonly property real subtleOpacity: 0.60
    readonly property real disabledOpacity: 0.38
}
