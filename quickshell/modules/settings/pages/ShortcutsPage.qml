import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"
import "../../../components"
import "../components"

ColumnLayout {
    id: root

    property string searchQuery: ""
    property string activeCategory: "all"
    property string localQuery: ""
    signal navigateRequested(string route)

    spacing: 20
    width: parent ? parent.width : 600

    readonly property string effectiveQuery: {
        var lq = root.localQuery.trim().toLowerCase();
        if (lq.length > 0) return lq;
        var sq = root.searchQuery.trim().toLowerCase();
        if (sq.length === 0 || "shortcuts keybinds hotkeys".indexOf(sq) !== -1) return "";
        return sq;
    }

    function matchesShortcut(item, query) {
        if (!query || query.length === 0) return true;
        var haystack = [
            item.description || "",
            item.keys || "",
            item.displayKeys || "",
            item.action || "",
            item.categoryLabel || "",
            item.submap || "",
            (item.flags || []).join(" ")
        ].join(" ").toLowerCase();
        return haystack.indexOf(query) !== -1;
    }

    function formatFlagLabel(flag) {
        switch (flag) {
            case "locked": return "Locked";
            case "repeating": return "Repeat";
            case "release": return "Release";
            case "mouse": return "Mouse";
            case "ignore_mods": return "Ignore Mods";
            case "non_consuming": return "Pass-through";
            case "transparent": return "Transparent";
            default: return flag;
        }
    }

    function shortcutIcon(item) {
        var act = String(item.action || "").toLowerCase();
        var desc = String(item.description || "").toLowerCase();
        var cat = String(item.category || "").toLowerCase();
        var keys = String(item.keys || "").toLowerCase();

        if (act.indexOf("clipboard") !== -1) return "clipboard";
        if (act.indexOf("screenshot") !== -1) return "screenshot";
        if (act.indexOf("terminal") !== -1 || act.indexOf("btop") !== -1) return "terminal";
        if (act.indexOf("nautilus") !== -1 || act.indexOf("shelf") !== -1) return "folder";
        if (act.indexOf("mirai pkg") !== -1) return "package";
        if (act.indexOf("webapp") !== -1) return "browser";
        if (act.indexOf("calculator") !== -1) return "apps";
        if (act.indexOf("hyprlock") !== -1) return "lock";
        if (act.indexOf("powermenu") !== -1 || act.indexOf("hyprshutdown") !== -1 || act.indexOf("exit") !== -1) return "power";
        if (act.indexOf("launcher") !== -1) return "apps";
        if (act.indexOf("settings") !== -1) return "settings";
        if (act.indexOf("wallpaper") !== -1) return "wallpaper";
        if (act.indexOf("theme") !== -1) return "palette";
        if (act.indexOf("sysmon") !== -1) return "cpu";
        if (act.indexOf("mirai bar") !== -1 || act.indexOf("mirai blur") !== -1) return "tune";
        if (act.indexOf("volume") !== -1) {
            return act.indexOf("mute") !== -1 ? "volumeMute" : "volumeHigh";
        }
        if (act.indexOf("osd mic") !== -1) return "micOff";
        if (act.indexOf("brightness") !== -1) return "brightness";
        if (act.indexOf("media next") !== -1) return "next";
        if (act.indexOf("media prev") !== -1) return "prev";
        if (act.indexOf("media toggle") !== -1) return "play";
        if (act.indexOf("touchpad") !== -1) {
            return act.indexOf("off") !== -1 ? "trackpadOff" : "trackpad";
        }
        if (act.indexOf("refreshrate") !== -1) return "display";
        if (act.indexOf("window.close") !== -1) return "close";
        if (act.indexOf("window.fullscreen") !== -1) return "maximize";
        if (act.indexOf("window.float") !== -1) return "restore";
        if (act.indexOf("workspace-switcher") !== -1 || act.indexOf("workspace") !== -1) return "window";
        if (keys.indexOf("mouse") !== -1 || act.indexOf("window.drag") !== -1 || act.indexOf("window.resize") !== -1) return "window";
        if (cat === "tiling") return "window";
        if (cat === "multimedia") return "volumeHigh";
        if (cat === "utility") return "apps";
        if (cat === "mirai") return "palette";
        if (cat === "clipboard") return "clipboard";
        return "keyboard";
    }

    readonly property var categoryTabs: {
        var tabs = [{
            id: "all",
            label: "All",
            icon: "keyboard"
        }];
        var cats = ShortcutsService.categories || [];
        for (var i = 0; i < cats.length; i++) {
            var c = cats[i];
            tabs.push({
                id: c.id,
                label: c.label,
                icon: c.icon || "keyboard"
            });
        }
        return tabs;
    }

    readonly property var visibleSections: {
        var q = root.effectiveQuery;
        var list = ShortcutsService.shortcuts || [];
        var cats = ShortcutsService.categories || [];
        var sections = [];

        if (root.activeCategory === "all") {
            var byCat = {};
            for (var i = 0; i < list.length; i++) {
                var item = list[i];
                if (!matchesShortcut(item, q)) continue;
                var cid = item.category || "other";
                if (!byCat[cid]) byCat[cid] = [];
                byCat[cid].push(item);
            }
            for (var j = 0; j < cats.length; j++) {
                var cat = cats[j];
                var items = byCat[cat.id];
                if (items && items.length > 0) {
                    sections.push({
                        title: cat.label,
                        items: items,
                        showSubmapBadge: true
                    });
                }
            }
        } else {
            var rootItems = [];
            var submapOrder = [];
            var bySubmap = {};
            var activeLabel = root.activeCategory;
            for (var c = 0; c < cats.length; c++) {
                if (cats[c].id === root.activeCategory) {
                    activeLabel = cats[c].label;
                    break;
                }
            }
            for (var k = 0; k < list.length; k++) {
                var entry = list[k];
                if (entry.category !== root.activeCategory || !matchesShortcut(entry, q)) continue;
                var sm = entry.submap || "";
                if (sm === "") {
                    rootItems.push(entry);
                } else {
                    if (!bySubmap[sm]) {
                        bySubmap[sm] = [];
                        submapOrder.push(sm);
                    }
                    bySubmap[sm].push(entry);
                }
            }
            if (rootItems.length > 0) {
                sections.push({
                    title: activeLabel,
                    items: rootItems,
                    showSubmapBadge: false
                });
            }
            for (var s = 0; s < submapOrder.length; s++) {
                var smName = submapOrder[s];
                var smItems = bySubmap[smName];
                sections.push({
                    title: "Submap: " + smName,
                    items: smItems,
                    showSubmapBadge: false
                });
            }
        }
        return sections;
    }

    Connections {
        target: ShortcutsService
        function onCategoriesChanged() {
            if (root.activeCategory === "all") return;
            var cats = ShortcutsService.categories || [];
            for (var i = 0; i < cats.length; i++) {
                if (cats[i].id === root.activeCategory) return;
            }
            root.activeCategory = "all";
        }
    }

    Component.onCompleted: {
        ShortcutsService.refresh();
    }

    // =========================================================================
    // Hero Banner
    // =========================================================================
    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: "keyboard"
        title: "Shortcuts"
        subtitle: "Hyprland keybindings, window management, media, and shell controls."
    }

    // =========================================================================
    // Filter & Category Tabs Card
    // =========================================================================
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: controlsCol.implicitHeight + 28
        radius: 15
        color: ThemeService.bg
        border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
        border.width: 1

        ColumnLayout {
            id: controlsCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            // Search Input + Reload
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Fonts.scale(36)
                    radius: 10
                    color: ThemeService.bgDarker
                    border.color: shortcutSearchInput.activeFocus
                        ? ThemeService.accent
                        : ThemeService.withAlpha(ThemeService.border, 0.45)
                    border.width: 1

                    Behavior on border.color {
                        ColorAnimation { duration: Motion.short3 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        MiraiIcon {
                            name: "search"
                            size: Fonts.scale(16)
                            color: shortcutSearchInput.activeFocus ? ThemeService.accent : ThemeService.fgMuted
                        }

                        TextInput {
                            id: shortcutSearchInput
                            Layout.fillWidth: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Fonts.uiFont
                            font.pixelSize: Fonts.sizeDefault
                            color: ThemeService.fgBright
                            clip: true
                            text: root.localQuery
                            onTextChanged: root.localQuery = text

                            Connections {
                                target: root
                                function onLocalQueryChanged() {
                                    if (shortcutSearchInput.text !== root.localQuery) {
                                        shortcutSearchInput.text = root.localQuery;
                                    }
                                }
                            }

                            Keys.onEscapePressed: event => {
                                if (text.length > 0) {
                                    text = "";
                                    event.accepted = true;
                                }
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Filter by key, description, or command..."
                                font.family: Fonts.uiFont
                                font.pixelSize: Fonts.sizeDefault
                                color: ThemeService.fgMuted
                                visible: shortcutSearchInput.text.length === 0
                            }
                        }

                        Rectangle {
                            visible: shortcutSearchInput.text.length > 0
                            Layout.preferredWidth: Fonts.scale(20)
                            Layout.preferredHeight: Fonts.scale(20)
                            radius: width / 2
                            color: clearMouse.containsMouse ? ThemeService.surface : "transparent"

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Fonts.scale(13)
                                color: ThemeService.fgMuted
                            }

                            MouseArea {
                                id: clearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shortcutSearchInput.text = ""
                            }
                        }
                    }
                }

                SettingsActionButton {
                    iconName: "refresh"
                    text: ShortcutsService.loading ? "Loading..." : "Reload"
                    compact: true
                    interactive: !ShortcutsService.loading
                    onClicked: ShortcutsService.refresh()
                }
            }

            // Inset Divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: ThemeService.withAlpha(ThemeService.border, 0.28)
            }

            // Category Tabs
            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: root.categoryTabs

                    delegate: Rectangle {
                        id: tabBtn
                        required property var modelData

                        readonly property bool isActive: root.activeCategory === modelData.id

                        width: tabRow.implicitWidth + 22
                        height: Fonts.scale(32)
                        radius: 9
                        color: {
                            if (isActive) return ThemeService.withAlpha(ThemeService.accent, 0.16);
                            if (tabMouse.containsMouse) return ThemeService.surface;
                            return ThemeService.bgDarker;
                        }
                        border.color: isActive
                            ? ThemeService.withAlpha(ThemeService.accent, 0.55)
                            : ThemeService.withAlpha(ThemeService.border, 0.42)
                        border.width: 1

                        Behavior on color {
                            ColorAnimation { duration: Motion.short3 }
                        }

                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 7

                            MiraiIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: tabBtn.modelData.icon || "keyboard"
                                size: Fonts.scale(15)
                                color: tabBtn.isActive ? ThemeService.accent : ThemeService.fgMuted
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tabBtn.modelData.label
                                font.family: Fonts.uiFont
                                font.pixelSize: Fonts.sizeSmall
                                font.weight: tabBtn.isActive ? Fonts.weightSemiBold : Fonts.weightMedium
                                color: tabBtn.isActive ? ThemeService.accent : ThemeService.fg
                            }
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeCategory = tabBtn.modelData.id
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Parse Warning / Error Banner (if any)
    // =========================================================================
    Rectangle {
        visible: ShortcutsService.errorMessage.length > 0
        Layout.fillWidth: true
        implicitHeight: errRow.implicitHeight + 24
        radius: 14
        color: ThemeService.withAlpha(ThemeService.warning, 0.12)
        border.color: ThemeService.withAlpha(ThemeService.warning, 0.45)
        border.width: 1

        RowLayout {
            id: errRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10

            MiraiIcon {
                name: "warning"
                size: Fonts.scale(18)
                color: ThemeService.warning
            }

            Text {
                Layout.fillWidth: true
                text: ShortcutsService.errorMessage
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeSm
                color: ThemeService.fgBright
                wrapMode: Text.WordWrap
            }
        }
    }

    // =========================================================================
    // Shortcut Category Sections
    // =========================================================================
    Repeater {
        model: root.visibleSections

        delegate: SettingsSection {
            id: sectionCard
            required property var modelData

            Layout.fillWidth: true
            title: modelData.title

            Repeater {
                model: sectionCard.modelData.items

                delegate: Rectangle {
                    id: shortcutRow
                    required property var modelData
                    required property int index

                    width: parent ? parent.width : 600
                    implicitHeight: Math.max(Fonts.scale(56), rowLayout.implicitHeight + 22)
                    color: rowMouse.containsMouse
                        ? ThemeService.withAlpha(ThemeService.surface, 0.52)
                        : (root.effectiveQuery.length > 0 ? ThemeService.withAlpha(ThemeService.accent, 0.04) : "transparent")

                    Behavior on color {
                        ColorAnimation { duration: Motion.short3 }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    RowLayout {
                        id: rowLayout
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        // Leading Circular Semantic Icon Badge
                        Rectangle {
                            Layout.preferredWidth: Fonts.scale(34)
                            Layout.preferredHeight: Fonts.scale(34)
                            Layout.alignment: Qt.AlignVCenter
                            radius: width / 2
                            color: ThemeService.withAlpha(ThemeService.accent, 0.14)

                            MiraiIcon {
                                anchors.centerIn: parent
                                name: root.shortcutIcon(shortcutRow.modelData)
                                size: Fonts.scale(18)
                                color: ThemeService.accent
                            }
                        }

                        // Description + Executed Command + Badges
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 3

                            Text {
                                Layout.fillWidth: true
                                text: shortcutRow.modelData.description || shortcutRow.modelData.action
                                font.family: Fonts.uiFont
                                font.pixelSize: Fonts.sizeBase
                                font.weight: Fonts.weightMedium
                                color: ThemeService.fgBright
                                wrapMode: Text.WordWrap
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    visible: (shortcutRow.modelData.action || "").length > 0
                                    text: shortcutRow.modelData.action || ""
                                    font.family: Fonts.monoFont
                                    font.pixelSize: Fonts.sizeXs
                                    color: ThemeService.fgMuted
                                    elide: Text.ElideRight
                                }

                                // Submap pill when viewing "All"
                                Rectangle {
                                    visible: sectionCard.modelData.showSubmapBadge
                                        && (shortcutRow.modelData.submap || "").length > 0
                                    Layout.preferredWidth: submapTxt.implicitWidth + 12
                                    Layout.preferredHeight: Fonts.scale(17)
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 5
                                    color: ThemeService.withAlpha(ThemeService.accent, 0.14)
                                    border.color: ThemeService.withAlpha(ThemeService.accent, 0.35)
                                    border.width: 1

                                    Text {
                                        id: submapTxt
                                        anchors.centerIn: parent
                                        text: shortcutRow.modelData.submap || ""
                                        font.family: Fonts.monoFont
                                        font.pixelSize: Fonts.sizeXs
                                        color: ThemeService.accent
                                    }
                                }

                                // Option flag pills (Locked, Repeat, Release, Mouse)
                                Repeater {
                                    model: {
                                        var out = [];
                                        var flags = shortcutRow.modelData.flags || [];
                                        for (var i = 0; i < flags.length; i++) {
                                            var f = flags[i];
                                            if (f === "locked" || f === "repeating" || f === "release" || f === "mouse") {
                                                out.push(root.formatFlagLabel(f));
                                            }
                                        }
                                        return out;
                                    }

                                    delegate: Rectangle {
                                        id: flagChip
                                        required property var modelData
                                        Layout.preferredWidth: flagTxt.implicitWidth + 10
                                        Layout.preferredHeight: Fonts.scale(17)
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: 5
                                        color: ThemeService.withAlpha(ThemeService.fgMuted, 0.12)
                                        border.color: ThemeService.withAlpha(ThemeService.border, 0.4)
                                        border.width: 1

                                        Text {
                                            id: flagTxt
                                            anchors.centerIn: parent
                                            text: flagChip.modelData
                                            font.family: Fonts.uiFont
                                            font.pixelSize: Fonts.sizeXs
                                            color: ThemeService.fgMuted
                                        }
                                    }
                                }
                            }
                        }

                        // Keycap Chord Pills
                        Row {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            spacing: 4

                            Repeater {
                                model: shortcutRow.modelData.keyParts || []

                                delegate: Row {
                                    id: keyPartItem
                                    required property var modelData
                                    required property int index

                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Text {
                                        visible: keyPartItem.index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "+"
                                        font.family: Fonts.monoFont
                                        font.pixelSize: Fonts.sizeXs
                                        color: ThemeService.fgMuted
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(Fonts.scale(24), keyCapLbl.implicitWidth + 14)
                                        height: Fonts.scale(25)
                                        radius: 6
                                        color: keyPartItem.modelData.isMod
                                            ? ThemeService.withAlpha(ThemeService.accent, 0.14)
                                            : ThemeService.bgDarker
                                        border.color: keyPartItem.modelData.isMod
                                            ? ThemeService.withAlpha(ThemeService.accent, 0.45)
                                            : ThemeService.withAlpha(ThemeService.border, 0.65)
                                        border.width: 1

                                        Text {
                                            id: keyCapLbl
                                            anchors.centerIn: parent
                                            text: keyPartItem.modelData.label
                                            font.family: Fonts.monoFont
                                            font.pixelSize: Fonts.sizeSmall
                                            font.weight: Fonts.weightSemiBold
                                            color: keyPartItem.modelData.isMod
                                                ? ThemeService.accent
                                                : ThemeService.fgBright
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Subtle Inset Divider
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        height: 1
                        color: ThemeService.withAlpha(ThemeService.border, 0.28)
                        visible: shortcutRow.index < (sectionCard.modelData.items.length - 1)
                    }
                }
            }
        }
    }

    // =========================================================================
    // Empty Search / No Data State
    // =========================================================================
    Rectangle {
        visible: !ShortcutsService.loading && root.visibleSections.length === 0
        Layout.fillWidth: true
        implicitHeight: emptyCol.implicitHeight + 48
        radius: 15
        color: ThemeService.bg
        border.color: ThemeService.withAlpha(ThemeService.border, 0.42)
        border.width: 1

        ColumnLayout {
            id: emptyCol
            anchors.centerIn: parent
            spacing: 10

            MiraiIcon {
                Layout.alignment: Qt.AlignHCenter
                name: "keyboard"
                size: Fonts.scale(28)
                color: ThemeService.fgMuted
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: ShortcutsService.totalCount === 0
                    ? "No keybinds parsed"
                    : "No shortcuts match your filter"
                font.family: Fonts.uiFont
                font.pixelSize: Fonts.sizeBase
                font.weight: Fonts.weightSemiBold
                color: ThemeService.fgBright
            }

            SettingsActionButton {
                visible: root.localQuery.length > 0 || root.activeCategory !== "all"
                Layout.alignment: Qt.AlignHCenter
                text: "Reset filter"
                variant: "accent"
                compact: true
                onClicked: {
                    root.localQuery = "";
                    root.activeCategory = "all";
                }
            }
        }
    }
}
