pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property var report: ({})
    readonly property bool busy: worker.running || !!report.busy
    readonly property bool available: !!report.available && !busy
    readonly property bool online: NetworkService.isWifiConnected || NetworkService.isWiredConnected
    property bool background: false
    property bool loaded: false

    function run(action, automatic) {
        if (worker.running) return
        background = !!automatic
        worker.command = ["mirai", "updates", action]
        worker.running = true
    }
    function check(automatic) {
        if (busy) return
        report = Object.assign({}, report, {message:"Checking for updates…", error:false})
        run("check", automatic)
    }
    function install(revision) {
        if (!available || revision !== report.latest) return
        report = Object.assign({}, report, {busy:true, message:"Starting update…"})
        Quickshell.execDetached(["mirai", "updates", "install", revision])
    }
    function scheduledCheck() {
        if (!loaded || !ConfigService.ready || !ConfigService.updates.automatic || !online || busy) return
        if (Date.now() / 1000 - (report.attempted || 0) >= 86400) check(true)
    }
    Component.onCompleted: run("status", false)
    onOnlineChanged: if (online) schedule.restart()
    Timer {
        id: schedule
        interval: 12000
        running: true
        onTriggered: root.scheduledCheck()
    }
    Timer {
        interval: 1800000
        running: ConfigService.updates.automatic
        repeat: true
        onTriggered: root.scheduledCheck()
    }
    Timer {
        interval: 1000
        running: !!root.report.busy
        repeat: true
        onTriggered: root.run("status", false)
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.report = JSON.parse(text)
                    root.loaded = true
                    if (root.background && root.report.available && ConfigService.updates.notify && !ConfigService.notifications.dnd)
                        Quickshell.execDetached(["notify-send", "Mirai update available", "Open Settings → About to review the changes."])
                } catch (error) {
                    root.report = {error:true, message:"Update service unavailable. Verify the Mirai installation."}
                }
            }
        }
    }
}
