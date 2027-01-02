pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "AudioModel.js" as AudioModel

Scope {
    id: root

    // =========================================================================
    // Native PipeWire Service State
    // =========================================================================
    readonly property PwNode defaultSink: Pipewire.defaultAudioSink
    readonly property PwNode defaultSource: Pipewire.defaultAudioSource

    readonly property int maxVolumePercent: {
        var m = parseInt(ConfigService.audio.maxVolume, 10);
        if (isNaN(m)) return 100;
        return Math.max(100, Math.min(150, m));
    }
    readonly property real maxVolume: maxVolumePercent / 100.0

    readonly property real volume: (defaultSink && defaultSink.audio) ? defaultSink.audio.volume : 0.0
    readonly property bool muted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property real inputVolume: (defaultSource && defaultSource.audio) ? defaultSource.audio.volume : 0.0
    readonly property bool inputMuted: (defaultSource && defaultSource.audio) ? defaultSource.audio.muted : false

    readonly property bool isHeadphones: AudioModel.isHeadphones(defaultSink)
    readonly property string sinkIconKey: AudioModel.sinkIconKey(defaultSink)
    readonly property string sourceIconKey: AudioModel.sourceIconKey(defaultSource)
    readonly property string volumeName: AudioModel.outputVolumeName(volume, muted)
    readonly property string iconKey: {
        if (isHeadphones) return "headphones";
        if (muted || volume <= 0.001) return "volumeMute";
        var v = Math.round(volume * 100);
        if (v < 33) return "volumeLow";
        if (v < 66) return "volumeMedium";
        return "volumeHigh";
    }
    readonly property alias audioStreams: root.streams

    // =========================================================================
    // Sink Port Availability Check (On-Demand only)
    // =========================================================================
    property var sinkAvailability: ({})

    property Process _pactlProc: Process {
        id: pactlProc
        command: ["pactl", "list", "sinks"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: text => {
                root.sinkAvailability = AudioModel.parseSinkAvailability(text);
            }
        }
    }

    function refreshSinkAvailability() {
        if (!pactlProc.running) {
            pactlProc.running = true;
        }
    }

    // =========================================================================
    // Nodes Enumeration (Sinks, Sources, Streams) with PwObjectTracker
    // =========================================================================
    readonly property var candidateSinks: {
        var list = [];
        if (!Pipewire.nodes || !Pipewire.nodes.values) return list;
        var all = Pipewire.nodes.values;
        for (var i = 0; i < all.length; i++) {
            var n = all[i];
            if (n && n.isSink && !n.isStream) list.push(n);
        }
        return list;
    }

    readonly property var candidateSources: {
        var list = [];
        if (!Pipewire.nodes || !Pipewire.nodes.values) return list;
        var all = Pipewire.nodes.values;
        for (var i = 0; i < all.length; i++) {
            var n = all[i];
            if (n && !n.isSink && !n.isStream && AudioModel.isAudioSource(n)) {
                var name = n.name || "";
                if (name === "quickshell") continue;
                list.push(n);
            }
        }
        return list;
    }

    readonly property var candidateStreams: {
        var list = [];
        if (!Pipewire.nodes || !Pipewire.nodes.values) return list;
        var all = Pipewire.nodes.values;
        for (var i = 0; i < all.length; i++) {
            var n = all[i];
            if (!n || !n.isStream || !AudioModel.isPlaybackStream(n)) continue;
            var name = String(n.name || "");
            if (name === "quickshell" || name.indexOf("qs_internal") === 0) continue;
            list.push(n);
        }
        return list;
    }

    // PwObjectTracker ensures Quickshell observes and binds audio properties on every node
    property PwObjectTracker sinkTracker: PwObjectTracker { objects: root.candidateSinks }
    property PwObjectTracker sourceTracker: PwObjectTracker { objects: root.candidateSources }
    property PwObjectTracker streamTracker: PwObjectTracker { objects: root.candidateStreams }

    readonly property var sinks: {
        var list = [];
        for (var i = 0; i < candidateSinks.length; i++) {
            var n = candidateSinks[i];
            if (n && n.audio) {
                if (root.sinkAvailability[n.name] === false) continue;
                list.push(n);
            }
        }
        return list;
    }

    readonly property var sources: {
        var list = [];
        for (var i = 0; i < candidateSources.length; i++) {
            var n = candidateSources[i];
            if (n && n.audio) {
                list.push(n);
            }
        }
        return list;
    }

    readonly property var streams: {
        var list = [];
        for (var i = 0; i < candidateStreams.length; i++) {
            var n = candidateStreams[i];
            if (n && n.audio) {
                list.push(n);
            }
        }
        return list;
    }

    // =========================================================================
    // Max Volume Enforcement
    // =========================================================================
    property bool outputInitialized: false
    property Timer restoreOutput: Timer {
        interval: 650
        running: !root.outputInitialized && ConfigService.ready && root.defaultSink !== null
            && root.defaultSink.ready && !!root.defaultSink.audio
        onTriggered: {
            root.outputInitialized = true;
            const saved = ConfigService.session;
            const sink = root.defaultSink;
            if (!sink || !sink.audio || !saved.outputName || saved.outputName !== sink.name
                    || saved.outputVolume < 0 || saved.outputVolume > 150) return;
            if (saved.outputMuted) sink.audio.muted = true;
            sink.audio.volume = Math.min(root.maxVolume, saved.outputVolume / 100);
        }
    }

    function rememberOutput() {
        root.outputInitialized = true;
        if (!ConfigService.ready || !root.defaultSink || !root.defaultSink.name) return;
        const saved = ConfigService.session;
        const percent = Math.round(root.volume * 100);
        if (saved.outputName === root.defaultSink.name && saved.outputVolume === percent
                && saved.outputMuted === root.muted) return;
        saved.outputName = root.defaultSink.name;
        saved.outputVolume = percent;
        saved.outputMuted = root.muted;
        ConfigService.save();
    }

    function _clampDevicesToMax() {
        if (!ConfigService.ready) return;
        var cap = root.maxVolume;
        if (defaultSink && defaultSink.ready && defaultSink.audio && defaultSink.audio.volume > cap + 0.001) {
            defaultSink.audio.volume = cap;
        }
        if (defaultSource && defaultSource.ready && defaultSource.audio && defaultSource.audio.volume > cap + 0.001) {
            defaultSource.audio.volume = cap;
        }
    }

    onVolumeChanged: {
        if (volume > root.maxVolume + 0.001) {
            Qt.callLater(root._clampDevicesToMax);
        }
    }

    onInputVolumeChanged: {
        if (inputVolume > root.maxVolume + 0.001) {
            Qt.callLater(root._clampDevicesToMax);
        }
    }

    onMaxVolumeChanged: {
        Qt.callLater(root._clampDevicesToMax);
    }

    // Track default sink changes
    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() {
            root.refreshSinkAvailability();
            Qt.callLater(root._clampDevicesToMax);
        }
    }

    function setMaxVolume(val) {
        return ConfigService.setMaxVolume(val);
    }

    // =========================================================================
    // Direct Native Volume Control (Zero wpctl duplicates)
    // =========================================================================
    function setVolume(pct) {
        if (!defaultSink || !defaultSink.audio) return false;
        var v = parseFloat(pct);
        if (isNaN(v)) return false;
        if (v > 1.5) v = v / 100.0;
        v = Math.max(0.0, Math.min(root.maxVolume, v));
        defaultSink.audio.volume = v;
        if (defaultSink.audio.muted && v > 0) {
            defaultSink.audio.muted = false;
        }
        root.rememberOutput();
        return true;
    }

    function stepVolume(delta, maxVol) {
        if (!defaultSink || !defaultSink.audio) return false;
        var limit = (maxVol !== undefined && maxVol > 0) ? Math.min(root.maxVolume, maxVol) : root.maxVolume;
        var cur = defaultSink.audio.volume;
        var next = Math.max(0.0, Math.min(limit, cur + delta));
        defaultSink.audio.volume = next;
        if (defaultSink.audio.muted && next > 0) {
            defaultSink.audio.muted = false;
        }
        root.rememberOutput();
        return true;
    }

    function toggleMute() {
        if (!defaultSink || !defaultSink.audio) return false;
        defaultSink.audio.muted = !defaultSink.audio.muted;
        root.rememberOutput();
        return defaultSink.audio.muted;
    }

    function setInputVolume(pct) {
        if (!defaultSource || !defaultSource.audio) return false;
        var v = parseFloat(pct);
        if (isNaN(v)) return false;
        if (v > 1.5) v = v / 100.0;
        v = Math.max(0.0, Math.min(root.maxVolume, v));
        defaultSource.audio.volume = v;
        return true;
    }

    function stepInputVolume(delta) {
        if (!defaultSource || !defaultSource.audio) return false;
        var cur = defaultSource.audio.volume;
        var next = Math.max(0.0, Math.min(root.maxVolume, cur + delta));
        defaultSource.audio.volume = next;
        return true;
    }

    function toggleInputMute() {
        if (!defaultSource || !defaultSource.audio) return false;
        defaultSource.audio.muted = !defaultSource.audio.muted;
        return defaultSource.audio.muted;
    }

    function setDefaultSink(node) {
        if (!node) return;
        root.outputInitialized = true;
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
    }

    function setStreamVolume(node, pct) {
        if (!node || !node.audio) return;
        var v = parseFloat(pct);
        if (isNaN(v)) return;
        if (v > 1.5) v = v / 100.0;
        node.audio.volume = Math.max(0.0, Math.min(root.maxVolume, v));
    }

    function toggleStreamMute(node) {
        if (!node || !node.audio) return;
        node.audio.muted = !node.audio.muted;
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "audio"

        function stepVolume(delta: real): real {
            root.stepVolume(delta);
            return root.volume;
        }

        function setVolume(pct: real): real {
            root.setVolume(pct);
            return root.volume;
        }

        function setMaxVolume(pct: int): bool {
            return root.setMaxVolume(pct);
        }

        function getMaxVolume(): int {
            return root.maxVolumePercent;
        }

        function toggleMute(): bool {
            return root.toggleMute();
        }

        function stepInput(delta: real): real {
            root.stepInputVolume(delta);
            return root.inputVolume;
        }

        function setInput(pct: real): real {
            root.setInputVolume(pct);
            return root.inputVolume;
        }

        function toggleInputMute(): bool {
            return root.toggleInputMute();
        }

        function ping(): string {
            return "pong";
        }
    }

    Component.onCompleted: {
        refreshSinkAvailability();
    }
}
