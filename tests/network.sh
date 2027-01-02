#!/usr/bin/env bash
# Fake NetworkManager and QR encoder. No real profiles or credentials are read.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cat > "$work/nmcli" <<'MOCK'
#!/usr/bin/env bash
case "$*" in
    "general permissions") echo "org.freedesktop.NetworkManager.settings.modify.system yes" ;;
    *"con show --active") echo "uuid:wifi:wlan0" ;;
    "con mod "*) exit 0 ;;
    "dev reapply "*|"con up "*) exit "${FAIL_APPLY:-0}" ;;
    *"GENERAL.CON-UUID"*) echo "uuid" ;;
    *"--show-secrets"*) printf 'Example\nwpa-psk\n%s\nno\n\n' "${EXAMPLE_KEY:-}" ;;
    *) exit 1 ;;
esac
MOCK
cat > "$work/qrencode" <<'MOCK'
#!/usr/bin/env bash
payload=$(cat)
[[ $payload == 'WIFI:T:WPA;S:Example;P:test-key;;' ]] || exit 1
echo '##  ##'
MOCK
chmod +x "$work/nmcli" "$work/qrencode"
ln -s /usr/bin/false "$work/pkcheck"
export PATH="$work:$PATH" XDG_STATE_HOME="$work/state"
bin/mirai-dns Google >/dev/null
if FAIL_APPLY=1 bin/mirai-dns DHCP > /dev/null 2>&1; then exit 1; fi
[[ $(bin/mirai-dns) == Google ]]
if bin/mirai-network-qr --meta wlan0 >/dev/null 2>&1; then exit 1; fi
[[ $(EXAMPLE_KEY=test-key bin/mirai-network-qr --meta wlan0 | tail -n1) == 101 ]]
echo "Network checks passed"
