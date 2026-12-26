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

    function countMatchesForCategory(catId, query) {
        var list = ShortcutsService.shortcuts || [];
        var n = 0;
        for (var i = 0; i < list.length; i++) {
            var it = list[i];
            if ((catId === "all" || it.category === catId) && matchesShortcut(it, query)) {
                n++;
            }
        }
        return n;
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

    readonly property var categoryTabs: {
        var q = root.effectiveQuery;
        var tabs = [{
            id: "all",
            label: "All",
            icon: "keyboard",
            count: countMatchesForCategory("all", q)
        }];
        var cats = ShortcutsService.categories || [];
        for (var i = 0; i < cats.length; i++) {
            var c = cats[i];
            tabs.push({
                id: c.id,
                label: c.label,
                icon: c.icon || "keyboard",
                count: countMatchesForCategory(c.id, q)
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
                        title: cat.label + " (" + items.length + ")",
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
                    title: activeLabel + " (" + rootItems.length + ")",
                    items: rootItems,
                    showSubmapBadge: false
                });
            }
            for (var s = 0; s < submapOrder.length; s++) {
                var smName = submapOrder[s];
                var smItems = bySubmap[smName];
                sections.push({
                    title: "Submap: " + smName + " (" + smItems.length + ")",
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
        subtitle: ShortcutsService.loading && ShortcutsService.totalCount === 0
            ? "Parsing Hyprland keybind modules..."
            : ShortcutsService.totalCount + " shortcuts across " + (ShortcutsService.categories ? ShortcutsService.categories.length : 0) + " categories • " + (ShortcutsService.keybindsDir || "hypr/keybinds")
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
                            size: Fonts.scale(14)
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
                                text: "Filter by key, description, or action..."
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
                                size: Fonts.scale(12)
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

                        width: tabRow.implicitWidth + 20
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
                            spacing: 6

                            MiraiIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: tabBtn.modelData.icon || "keyboard"
                                size: Fonts.scale(13)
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

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(Fonts.scale(20), countTxt.implicitWidth + 10)
                                height: Fonts.scale(18)
                                radius: height / 2
                                color: tabBtn.isActive
                                    ? ThemeService.accent
                                    : ThemeService.withAlpha(ThemeService.fgMuted, 0.16)

                                Text {
                                    id: countTxt
                                    anchors.centerIn: parent
                                    text: String(tabBtn.modelData.count)
                                    font.family: Fonts.monoFont
                                    font.pixelSize: Fonts.sizeXs
                                    font.weight: Fonts.weightSemiBold
                                    color: tabBtn.isActive ? ThemeService.onAccent : ThemeService.fgMuted
                                }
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
                size: Fonts.scale(16)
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
                    implicitHeight: Math.max(Fonts.scale(52), rowLayout.implicitHeight + 20)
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
                        spacing: 14

                        // Description + Action + Badges
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: shortcutRow.modelData.description || shortcutRow.modelData.action
                                font.family: Fonts.uiFont
                                font.pixelSize: Fonts.sizeBase
                                font.weight: Fonts.weightMedium
                                color: ThemeService.fgBright
                                wrapMode: Text.WordWrap
                            }

                            Flow {
                                id: actionFlow
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    visible: (shortcutRow.modelData.action || "").length > 0
                                        && shortcutRow.modelData.action !== shortcutRow.modelData.description
                                    text: shortcutRow.modelData.action || ""
                                    font.family: Fonts.monoFont
                                    font.pixelSize: Fonts.sizeXs
                                    color: ThemeService.fgMuted
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, Math.max(Fonts.scale(120), actionFlow.width))
                                }

                                // Submap pill when viewing "All"
                                Rectangle {
                                    visible: sectionCard.modelData.showSubmapBadge
                                        && (shortcutRow.modelData.submap || "").length > 0
                                    width: submapTxt.implicitWidth + 12
                                    height: Fonts.scale(17)
                                    radius: 5
                                    color: ThemeService.withAlpha(ThemeService.accent, 0.14)
                                    border.color: ThemeService.withAlpha(ThemeService.accent, 0.35)
                                    border.width: 1

                                    Text {
                                        id: submapTxt
                                        anchors.centerIn: parent
                                        text: "submap: " + (shortcutRow.modelData.submap || "")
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
                                        width: flagTxt.implicitWidth + 10
                                        height: Fonts.scale(17)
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
                size: Fonts.scale(26)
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
