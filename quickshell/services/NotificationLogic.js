// =============================================================================
// Mirai Notification Logic & Sanitization Utilities
// =============================================================================

function isChromiumDerived(app, appIcon) {
  var source = (String(app || "") + "\n" + String(appIcon || "")).toLowerCase();
  return source.indexOf("chrom") >= 0 || source.indexOf("brave") >= 0 ||
         source.indexOf("vivaldi") >= 0 || source.indexOf("microsoft-edge") >= 0 ||
         source.indexOf("opera") >= 0;
}

function isImageTag(tag) {
  var name = /^<[^A-Za-z0-9]*([A-Za-z0-9]+)/.exec(tag);
  return !!name && name[1].toLowerCase() === "img";
}

// Strip <img ...> tags so QQuickStyledText won't issue unauthenticated GET requests
function stripImageTags(text) {
  var out = "";
  var i = 0;

  while (i < text.length) {
    var open = text.indexOf("<", i);
    if (open === -1) {
      out += text.slice(i);
      break;
    }

    out += text.slice(i, open);

    var close = text.indexOf(">", open);
    var tag = close === -1 ? text.slice(open) : text.slice(open, close + 1);

    if (!isImageTag(tag)) out += tag;
    i = close === -1 ? text.length : close + 1;
  }

  return out;
}

function sanitizeBody(body, app, appIcon) {
  var text = stripImageTags(String(body || ""));
  if (!isChromiumDerived(app, appIcon)) return text;

  return text
    .replace(/^\s*<a\b[^>]*>\s*(?:https?:\/\/|www\.)?(?:[a-z0-9-]+\.)+[a-z]{2,}(?::\d+)?(?:\/[^<\s]*)?\s*<\/a>\s*/i, "")
    .replace(/^\s*(?:https?:\/\/|www\.)?(?:[a-z0-9-]+\.)+[a-z]{2,}(?::\d+)?(?:\/\S*)?\s+/i, "");
}

function styledBody(body, app, appIcon) {
  return stripImageTags(sanitizeBody(body, app, appIcon).replace(/\r\n|\r|\n/g, "<br/>"));
}

function shouldBypassDnd(notification, criticalUrgency) {
  var appName = String((notification && notification.appName) || "");
  if (appName === "mirai-action" || appName === "qs-action") return true;
  return (appName === "notify-send" || appName === "system") && notification && notification.urgency === criticalUrgency;
}

function stringHint(hints, name) {
  try {
    if (hints) {
      var value = hints[name];
      if (value !== undefined && value !== null) return String(value);
    }
  } catch (e) { }
  return "";
}

function iconKeyFromHints(hints) {
  return stringHint(hints, "mirai-icon-key")
    || stringHint(hints, "mirai-glyph")
    || stringHint(hints, "qs-glyph");
}

function execArgvFromHints(hints) {
  return stringHint(hints, "mirai-exec-argv")
    || stringHint(hints, "qs-exec-argv");
}

function snapshotOf(notification, timestamp) {
  var n = notification || {};
  var id = n.id || ("notif_" + Date.now() + "_" + Math.floor(Math.random() * 1000));
  var expireTimeout = Number(n.expireTimeout || 0);
  if (!isFinite(expireTimeout) || expireTimeout < 0) expireTimeout = 0;

  var actionList = [];
  try {
    if (n.actions) {
      for (var i = 0; i < n.actions.length; i++) {
        var a = n.actions[i];
        if (a && a.identifier && a.identifier !== "default") {
          actionList.push({
            id: String(a.identifier),
            text: String(a.text || a.identifier)
          });
        }
      }
    }
  } catch (e) { }

  return {
    id: id,
    originalId: id,
    app: String(n.appName || "Notification"),
    appIcon: String(n.appIcon || ""),
    summary: String(n.summary || ""),
    body: styledBody(n.body, n.appName, n.appIcon),
    image: String(n.image || (n.hints ? n.hints["image-path"] || "" : "")),
    iconKey: iconKeyFromHints(n.hints),
    execArgv: execArgvFromHints(n.hints),
    urgency: typeof n.urgency === "number" ? n.urgency : 1,
    expireTimeout: expireTimeout > 0 ? expireTimeout : (n.urgency === 2 ? 10000 : 5000),
    remainingMs: expireTimeout > 0 ? expireTimeout : (n.urgency === 2 ? 10000 : 5000),
    hovered: false,
    timestamp: timestamp === undefined ? Date.now() : timestamp,
    actionsJson: JSON.stringify(actionList)
  };
}
