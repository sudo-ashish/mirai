// =============================================================================
// Mirai Audio Model & Parsing Utilities
// Strictly returns SEMANTIC ICON KEYS (zero raw unicode or ligatures)
// =============================================================================

function isPlaybackStream(node) {
  if (!node) return false;
  if (node.isStream) return true;
  if (node.isSink === true) return true;

  var mediaClass = String(node.type || "");
  return mediaClass.indexOf("Stream/Output/Audio") !== -1
    || mediaClass.indexOf("AudioOutStream") !== -1
    || mediaClass.indexOf("Output") !== -1;
}

function isAudioSource(node) {
  if (!node) return false;
  if (node.audio) return true;

  var mediaClass = String(node.type || "");
  return mediaClass.indexOf("Audio/Source") !== -1
    || mediaClass.indexOf("AudioSource") !== -1
    || mediaClass.indexOf("Source") !== -1;
}

function listSnapshot(list) {
  return list && list.slice ? list.slice() : [];
}

function outputVolumeName(volume, muted) {
  if (muted) return "Muted";
  var p = Math.round(volume * 100);
  if (p === 0) return "Silenced";
  if (p >= 100) return "Max Volume";
  if (p >= 85) return "Very High";
  if (p >= 70) return "High";
  if (p >= 50) return "Medium";
  if (p >= 30) return "Low";
  if (p >= 15) return "Quiet";
  return "Whisper";
}

function parseSinkAvailability(raw) {
  var next = {};
  var text = String(raw || "");

  if (text.indexOf("Sink #") === -1 && text.indexOf("\t") !== -1) {
    var lines = text.split("\n");
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim();
      if (!line) continue;
      var parts = line.split("\t");
      if (parts.length >= 2) next[parts[0]] = parts[1] !== "0";
    }
    return next;
  }

  var lines = text.split("\n");
  var currentName = "";
  var inPorts = false;
  var portCount = 0;
  var hasAvailablePort = false;

  function emitSink() {
    if (!currentName) return;
    next[currentName] = (portCount === 0 || hasAvailablePort);
  }

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var trimmed = line.trim();

    if (line.indexOf("Sink #") === 0) {
      emitSink();
      currentName = "";
      inPorts = false;
      portCount = 0;
      hasAvailablePort = false;
      continue;
    }

    if (trimmed.indexOf("Name: ") === 0) {
      currentName = trimmed.substring(6).trim();
      continue;
    }

    if (trimmed === "Ports:") {
      inPorts = true;
      continue;
    }

    if (inPorts) {
      if (trimmed.indexOf("Active Port:") === 0 || trimmed.indexOf("Formats:") === 0 || trimmed.indexOf("Properties:") === 0) {
        inPorts = false;
        continue;
      }
      if (line.match(/^\s{2,}\S/) || line.match(/^\t\t/)) {
        portCount++;
        if (line.indexOf("not available") === -1) {
          hasAvailablePort = true;
        }
      }
    }
  }

  emitSink();
  return next;
}

function friendlyDeviceLabel(text) {
  var label = String(text || "").trim();
  label = label.replace(/^sof-soundwire\s+/i, "");
  label = label.replace(/^built-?in audio\s+/i, "");
  label = label.replace(/\s+Output$/i, "");
  label = label.replace(/\s+Input$/i, "");
  label = label.replace(/\bMicrophones\b/g, "Microphone");
  return label;
}

function nodeProps(node) {
  return node && node.ready && node.properties ? node.properties : {};
}

function nodeLabel(node) {
  if (!node) return "Unknown";
  var p = nodeProps(node);
  var nickname = friendlyDeviceLabel(node.nickname || node.nick || p["node.nick"] || p["device.profile.description"] || "");
  if (nickname) return nickname;
  return friendlyDeviceLabel(node.description || p["node.description"] || node.name || "Unknown");
}

function isHeadphones(node) {
  if (!node) return false;
  var p = nodeProps(node);
  var blob = String([
    node.name, node.description, node.nickname,
    p["device.icon-name"] || "",
    p["device.product.name"] || "",
    p["node.description"] || "",
    p["node.nick"] || "",
    p["device.form_factor"] || "",
    p["device.form-factor"] || "",
    p["media.name"] || "",
    p["api.bluez5.profile"] || ""
  ].join(" ")).toLowerCase();

  if (blob.indexOf("headphone") !== -1
    || blob.indexOf("headset") !== -1
    || blob.indexOf("earbud") !== -1
    || blob.indexOf("earphone") !== -1
    || blob.indexOf("airpod") !== -1
    || blob.indexOf("airdopes") !== -1
    || blob.indexOf("buds") !== -1
    || blob.indexOf("tws") !== -1
    || blob.indexOf("in-ear") !== -1
    || blob.indexOf("over-ear") !== -1
    || blob.indexOf("wireless audio") !== -1
    || blob.indexOf("audio-headset") !== -1
    || blob.indexOf("audio-headphones") !== -1) {
    return true;
  }

  var isBt = String(node.name || "").indexOf("bluez_output") !== -1 || blob.indexOf("bluetooth") !== -1;
  if (isBt) {
    if (blob.indexOf("speaker") === -1 && blob.indexOf("soundbar") === -1 && blob.indexOf("tv") === -1) {
      return true;
    }
  }

  return false;
}

// Returns clean semantic icon key (speaker, headphones, bluetooth, display)
function sinkIconKey(node) {
  if (!node) return "speaker";
  if (isHeadphones(node)) return "headphones";
  var p = nodeProps(node);
  var blob = String([
    node.name, node.description, node.nickname,
    p["device.icon-name"] || "",
    p["device.product.name"] || ""
  ].join(" ")).toLowerCase();
  if (blob.indexOf("bluetooth") !== -1) return "bluetooth";
  if (blob.indexOf("hdmi") !== -1 || blob.indexOf("display") !== -1) return "display";
  return "speaker";
}

// Returns clean semantic icon key (mic, camera, headphones, bluetooth)
function sourceIconKey(node) {
  if (!node) return "mic";
  var p = nodeProps(node);
  var blob = String([
    node.name, node.description, node.nickname,
    p["device.icon-name"] || ""
  ].join(" ")).toLowerCase();
  if (blob.indexOf("headset") !== -1) return "headphones";
  if (blob.indexOf("bluetooth") !== -1) return "bluetooth";
  if (blob.indexOf("webcam") !== -1 || blob.indexOf("camera") !== -1) return "camera";
  return "mic";
}

// Returns clean semantic icon key for apps
function appIconKey(appName, binary) {
  var b = String(appName || binary || "").toLowerCase();
  if (b.indexOf("spotify") !== -1) return "spotify";
  if (b.indexOf("firefox") !== -1 || b.indexOf("chrome") !== -1 || b.indexOf("chromium") !== -1 || b.indexOf("brave") !== -1 || b.indexOf("browser") !== -1) return "browser";
  if (b.indexOf("mpv") !== -1 || b.indexOf("vlc") !== -1 || b.indexOf("celluloid") !== -1 || b.indexOf("video") !== -1) return "video";
  if (b.indexOf("music") !== -1 || b.indexOf("amberol") !== -1 || b.indexOf("cider") !== -1) return "music";
  if (b.indexOf("terminal") !== -1 || b.indexOf("kitty") !== -1 || b.indexOf("alacritty") !== -1 || b.indexOf("foot") !== -1) return "terminal";
  return "apps";
}

function friendlyStreamLabel(label) {
  label = String(label || "").trim();
  if (!label) return "";
  var known = { "spotify": "Spotify" };
  var normalized = label.toLowerCase();
  return known[normalized] || label;
}

function streamLabelKey(label) {
  return String(label || "").trim().toLowerCase();
}

function streamLabelIsGeneric(label) {
  return streamLabelKey(label) === "audio-src";
}

function rawStreamLabel(node) {
  if (!node) return "";
  var p = nodeProps(node);
  return p["application.name"]
    || node.description
    || p["media.name"]
    || p["node.name"]
    || node.name;
}

function streamLabel(node) {
  return nodeLabel(node);
}

function sinkDescription(node) {
  return nodeLabel(node);
}
