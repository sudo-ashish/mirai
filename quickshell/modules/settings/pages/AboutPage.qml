import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import "../components"

ColumnLayout {
    id: root
    property string searchQuery: ""
    readonly property var report: UpdateService.report
    property var systemInfo: ({})
    property string pending: ""
    property bool expanded: false
    property string logText: ""
    readonly property string project: "https://github.com/sudo-ashish/mirai"
    spacing: 20
    width: parent ? parent.width : 600

    Process {
        command: ["mirai", "updates", "info"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.systemInfo = JSON.parse(text) }
                catch (e) { root.systemInfo = {"System":"Information unavailable"} }
            }
        }
    }
    Process {
        id: logs
        command: ["mirai", "logs", "update"]
        stdout: StdioCollector {
            onStreamFinished: root.logText = text.trim().slice(-6000) || "No update log yet."
        }
    }

    SettingsHeroCard {
        Layout.fillWidth: true
        iconName: "info"
        title: "Mirai Desktop"
        subtitle: "Build " + (root.report.installed || "…") + "   ·   main"
    }
    SettingsSection {
        Layout.fillWidth: true
        title: "Software updates"
        SettingsRow {
            iconName: UpdateService.busy ? "spinner" : UpdateService.available ? "refresh" : "info"
            iconColor: root.report.error ? ThemeService.danger : ThemeService.accent
            title: root.report.message || "Reading installed build…"
            subtitle: root.report.checked ? "Last checked " + Qt.formatDateTime(new Date(root.report.checked * 1000), "d MMM yyyy, hh:mm") : ""
            highlighted: root.searchQuery.includes("update")
            showDivider: true
        }
        SettingsRow {
            visible: UpdateService.available
            title: "Build " + (root.report.latest || "").slice(0, 10)
            subtitle: root.expanded ? "Hide changes" : "View changes"
            clickable: true
            showArrow: true
            onClicked: root.expanded = !root.expanded
        }
        Text {
            width: parent.width
            padding: 16
            visible: UpdateService.available && root.expanded
            text: root.report.changes || "No commit summary available."
            textFormat: Text.PlainText
            font.family: Fonts.uiFont
            font.pixelSize: Fonts.sizeBase
            color: ThemeService.fg
            wrapMode: Text.Wrap
        }
        SettingsRow {
            visible: !!root.pending && UpdateService.available
            title: "Install " + root.pending.slice(0, 10) + " and restart Mirai?"
            subtitle: "The shell and Settings will close briefly. Your applications will stay open."
        }
        Flow {
            width: parent.width
            padding: 14
            spacing: 10
            SettingsActionButton {
                text: root.pending ? "Cancel" : "Check for updates"
                iconName: root.pending ? "" : "refresh"
                interactive: !UpdateService.busy
                onClicked: {
                    if (root.pending) root.pending = ""
                    else UpdateService.check(false)
                }
            }
            SettingsActionButton {
                visible: UpdateService.available
                variant: "accent"
                text: root.pending ? "Install and restart" : "Update now"
                onClicked: {
                    if (!root.pending) root.pending = root.report.latest
                    else {
                        UpdateService.install(root.pending)
                        root.pending = ""
                    }
                }
            }
        }
        SettingsToggleRow {
            title: "Check daily"
            subtitle: "Check when online. Installation always requires confirmation."
            checked: ConfigService.updates.automatic
            showDivider: true
            onToggled: value => {
                ConfigService.updates.automatic = value
                ConfigService.save()
                if (value) UpdateService.scheduledCheck()
            }
        }
        SettingsToggleRow {
            visible: ConfigService.updates.automatic
            title: "Notify me about updates"
            checked: ConfigService.updates.notify
            onToggled: value => { ConfigService.updates.notify = value; ConfigService.save() }
        }
    }
    SettingsSection {
        Layout.fillWidth: true
        title: "System information"
        Repeater {
            model: Object.keys(root.systemInfo)
            delegate: SettingsRow {
                required property string modelData
                title: modelData
                subtitle: root.systemInfo[modelData]
                highlighted: root.searchQuery === "version"
                showDivider: true
            }
        }
        SettingsRow {
            title: "Copy system information"
            clickable: true
            showArrow: true
            onClicked: {
                const details = Object.keys(root.systemInfo).map(k => k + ": " + root.systemInfo[k])
                Quickshell.execDetached(["wl-copy", "Mirai " + root.report.installed + "\n" + details.join("\n")])
            }
        }
    }
    SettingsSection {
        Layout.fillWidth: true
        title: "Resources"
        Repeater {
            model: [["GitHub repository", ""], ["Documentation", "/blob/main/README.md"], ["Report an issue", "/issues/new"]]
            delegate: SettingsRow {
                required property var modelData
                title: modelData[0]
                clickable: true
                showArrow: true
                showDivider: true
                onClicked: Qt.openUrlExternally(root.project + modelData[1])
            }
        }
        SettingsRow {
            title: root.logText ? "Hide update log" : "View update log"
            highlighted: root.searchQuery === "logs"
            clickable: true
            showArrow: true
            onClicked: {
                if (root.logText) root.logText = ""
                else logs.running = true
            }
        }
        Text {
            width: parent.width
            padding: 16
            visible: !!root.logText
            text: root.logText
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.family: Fonts.monoFont
            font.pixelSize: Fonts.sizeSm
            color: ThemeService.fg
        }
    }
}
