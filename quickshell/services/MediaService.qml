pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Scope {
    id: root

    // =========================================================================
    // Active Player Selection Engine (Prioritizing non-playerctld players)
    // =========================================================================
    property string preferredPlayer: ""
    readonly property var players: (Mpris.players && Mpris.players.values) ? Mpris.players.values : []

    readonly property MprisPlayer activePlayer: {
        if (!Mpris.players || !Mpris.players.values) return null;
        var list = Mpris.players.values;
        if (list.length === 0) return null;

        if (root.preferredPlayer !== "") {
            for (var pIdx = 0; pIdx < list.length; pIdx++) {
                var cand = list[pIdx];
                if (cand && (cand.desktopEntry === root.preferredPlayer || cand.identity === root.preferredPlayer || cand.dbusName === root.preferredPlayer)) {
                    return cand;
                }
            }
        }

        var playingNonProxy = null;
        var anyPlaying = null;
        var nonProxy = null;

        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            if (!p) continue;
            var isProxy = (p.dbusName && p.dbusName.indexOf("playerctld") !== -1)
                || (p.desktopEntry && p.desktopEntry.indexOf("playerctld") !== -1);

            if (p.isPlaying) {
                if (!isProxy && !playingNonProxy) playingNonProxy = p;
                if (!anyPlaying) anyPlaying = p;
            }
            if (!isProxy && !nonProxy) nonProxy = p;
        }

        if (playingNonProxy) return playingNonProxy;
        if (anyPlaying) return anyPlaying;
        if (nonProxy) return nonProxy;
        return list[0];
    }

    // =========================================================================
    // Public Reactive Track State
    // =========================================================================
    readonly property bool hasMedia: activePlayer !== null && (activePlayer.trackTitle !== "" || activePlayer.isPlaying)
    readonly property bool isPlaying: activePlayer ? activePlayer.isPlaying : false
    readonly property string title: activePlayer ? (activePlayer.trackTitle || "No Track") : ""
    readonly property string artist: activePlayer ? (activePlayer.trackArtist || "") : ""
    readonly property string album: activePlayer ? (activePlayer.trackAlbum || "") : ""
    readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""
    readonly property string identity: activePlayer ? (activePlayer.identity || activePlayer.desktopEntry || "") : ""
    readonly property string desktopEntry: activePlayer ? (activePlayer.desktopEntry || "") : ""

    readonly property real length: activePlayer ? activePlayer.length : 0.0
    property real position: activePlayer ? activePlayer.position : 0.0
    readonly property real progress: (length > 0) ? Math.max(0.0, Math.min(1.0, position / length)) : 0.0

    Connections {
        target: root.activePlayer
        ignoreUnknownSignals: true
        function onTrackChanged() {
            if (root.activePlayer) root.position = root.activePlayer.position
        }
        function onPlaybackStateChanged() {
            if (root.activePlayer) root.position = root.activePlayer.position
        }
    }

    // High performance position timer (updates position every 500ms when playing)
    Timer {
        id: posTimer
        interval: 500
        repeat: true
        running: root.isPlaying
        onTriggered: {
            if (root.activePlayer) {
                root.activePlayer.positionChanged()
                root.position = root.activePlayer.position
            }
        }
    }

    readonly property bool canGoNext: activePlayer ? activePlayer.canGoNext : false
    readonly property bool canGoPrevious: activePlayer ? activePlayer.canGoPrevious : false
    readonly property bool canSeek: activePlayer ? activePlayer.canSeek : false
    readonly property bool shuffle: activePlayer ? activePlayer.shuffle : false
    readonly property int loopState: activePlayer ? activePlayer.loopState : MprisLoopState.None

    // =========================================================================
    // Control Methods
    // =========================================================================
    function togglePlay() {
        if (activePlayer && activePlayer.canTogglePlaying) {
            activePlayer.togglePlaying();
        } else if (activePlayer && activePlayer.isPlaying && activePlayer.canPause) {
            activePlayer.pause();
        } else if (activePlayer && !activePlayer.isPlaying && activePlayer.canPlay) {
            activePlayer.play();
        }
    }

    function playPause() {
        togglePlay();
    }

    function play() {
        if (activePlayer && activePlayer.canPlay) {
            activePlayer.play();
        }
    }

    function pause() {
        if (activePlayer && activePlayer.canPause) {
            activePlayer.pause();
        }
    }

    function next() {
        if (activePlayer && activePlayer.canGoNext) {
            activePlayer.next();
        }
    }

    function previous() {
        if (activePlayer && activePlayer.canGoPrevious) {
            activePlayer.previous();
        }
    }

    function seekTo(posSeconds) {
        if (activePlayer && activePlayer.canSeek) {
            activePlayer.position = Math.max(0.0, Math.min(length, posSeconds));
            root.position = activePlayer.position;
        }
    }

    function seek(posSeconds) {
        seekTo(posSeconds);
    }

    function toggleShuffle() {
        if (activePlayer && activePlayer.shuffleSupported) {
            activePlayer.shuffle = !activePlayer.shuffle;
        }
    }

    function cycleLoop() {
        if (!activePlayer || !activePlayer.loopSupported) return;
        if (activePlayer.loopState === MprisLoopState.None) {
            activePlayer.loopState = MprisLoopState.Playlist;
        } else if (activePlayer.loopState === MprisLoopState.Playlist) {
            activePlayer.loopState = MprisLoopState.Track;
        } else {
            activePlayer.loopState = MprisLoopState.None;
        }
    }

    function formatTime(seconds) {
        var s = Math.floor(seconds || 0);
        var m = Math.floor(s / 60);
        s = s % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    // =========================================================================
    // IPC Target
    // =========================================================================
    IpcHandler {
        target: "media"

        function toggle(): string {
            root.togglePlay();
            return root.isPlaying ? "playing" : "paused";
        }

        function play(): string {
            root.play();
            return "playing";
        }

        function pause(): string {
            root.pause();
            return "paused";
        }

        function next(): string {
            root.next();
            return "ok";
        }

        function prev(): string {
            root.previous();
            return "ok";
        }

        function ping(): string {
            return "pong";
        }
    }
}
