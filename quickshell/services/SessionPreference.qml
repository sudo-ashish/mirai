import QtQuick

// Apply a saved choice once, after startup. Only explicit requests confirmed by
// the backend may change the stored value. Never persist a transient boot default.
QtObject {
    id: pref
    required property string key
    required property string actual
    required property bool available
    required property var choices
    signal apply(string value)
    property string pending: ""
    property bool settled: false
    property int attempts: 0

    function request(value) {
        if (!available || !choices.includes(value)) return false;
        settled = true;
        pending = value;
        timeout.restart();
        if (actual !== value) apply(value);
        confirm();
        return true;
    }

    function confirm() {
        if (!ConfigService.ready || !available || !pending || actual !== pending) return;
        timeout.stop();
        ConfigService.session[key] = pending;
        pending = "";
        ConfigService.save();
    }

    onActualChanged: confirm()
    onAvailableChanged: confirm()
    readonly property bool ready: ConfigService.ready
    onReadyChanged: confirm()

    property Timer timeout: Timer {
        interval: 5000
        onTriggered: {
            console.warn("Unconfirmed setting", pref.key);
            pref.pending = "";
        }
    }

    property Timer restore: Timer {
        running: pref.ready && !pref.settled
        repeat: true
        interval: 500
        onTriggered: {
            const saved = ConfigService.session[pref.key];
            if (!saved || ++pref.attempts > 10) {
                if (saved && pref.actual !== saved)
                    console.warn("Unable to restore", pref.key, "on this device");
                pref.settled = true;
                return;
            }
            if (!pref.available || !pref.choices.includes(saved)) return;
            if (pref.actual === saved) {
                // Give daemons time to publish their real initial state.
                if (pref.attempts >= 3) pref.settled = true;
            } else if (pref.attempts === 1 || pref.attempts % 3 === 0) {
                pref.apply(saved);
            }
        }
    }
}
