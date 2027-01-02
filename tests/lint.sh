#!/usr/bin/env bash
set -euo pipefail
for script in install.sh installer/*.sh installer/stages/*.sh lib/*.sh bin/*; do
    [[ -f "$script" ]] || continue
    case "$script" in
        bin/mirai-theme-apply|bin/mirai-display|bin/mirai-bluetooth) python3 -m ast "$script" >/dev/null ;;
        bin/default-browser) sh -n "$script" ;;
        bin/mirai-lockstate-monitor|bin/mirai-bluetooth-agent) continue ;;
        *) bash -n "$script" ;;
    esac
done
python3 -m ast lib/deploy.py >/dev/null
find nvim hypr -name '*.lua' -print0 | xargs -0 -n1 luac -p
lint=$(command -v qmllint || echo /usr/lib/qt6/bin/qmllint)
report=$(mktemp)
trap 'rm -f "$report"' EXIT
"$lint" $(find quickshell -name '*.qml' | sort) >"$report" 2>&1 || { cat "$report"; exit 1; }
if grep -E '^Error:|^Warning:.*\[(syntax|duplicate-property-binding|signal-handler-name-clash)\]' "$report"; then
    exit 1
fi
echo "QML warnings including Qt Quick diagnostics: $(grep -c '^Warning:' "$report" || true)"
