#!/usr/bin/env bash
set -euo pipefail

BRIDGE_IP="192.168.10.140"
API_KEY="K7pELVL6OmyTtDzT66f1xYojmtc0vxHb92EJ33bu"
BASE_URL="http://${BRIDGE_IP}/api/${API_KEY}"

PING_TARGET="72.72.72.72"
LIGHT_ID=46
FAILURE_FILE="/tmp/hue-modem-failures"
MAX_FAILURES=3
REBOOT_WAIT=15

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*"
}

check_internet() {
    ping -c 3 -W 5 "$PING_TARGET" &>/dev/null
}

get_failure_count() {
    if [[ -f "$FAILURE_FILE" ]]; then
        cat "$FAILURE_FILE"
    else
        echo 0
    fi
}

set_failure_count() {
    echo "$1" > "$FAILURE_FILE"
}

light_on() {
    curl -s -X PUT "${BASE_URL}/lights/${LIGHT_ID}/state" -d '{"on":true}'
}

light_off() {
    curl -s -X PUT "${BASE_URL}/lights/${LIGHT_ID}/state" -d '{"on":false}'
}

reboot_modem() {
    log "Power-cycling modem outlet..."
    light_off
    log "Outlet OFF. Waiting ${REBOOT_WAIT}s..."
    sleep "$REBOOT_WAIT"
    light_on
    log "Outlet ON. Modem rebooting."
    set_failure_count 0
}

# --- Main ---

if check_internet; then
    log "Internet is up."
    set_failure_count 0
else
    count=$(get_failure_count)
    count=$((count + 1))
    log "Internet check failed. Consecutive failures: ${count}/${MAX_FAILURES}"
    set_failure_count "$count"

    if [[ "$count" -ge "$MAX_FAILURES" ]]; then
        log "Failure threshold reached. Rebooting modem."
        reboot_modem
    fi
fi
