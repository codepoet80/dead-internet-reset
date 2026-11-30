#!/usr/bin/env bash
set -euo pipefail

# Defaults (override any of these in the config file)
BRIDGE_IP=""
API_KEY=""
PING_TARGET="1.1.1.1"
LIGHT_ID=46
FAILURE_FILE="/tmp/hue-modem-failures"
REBOOT_MARKER="/tmp/hue-modem-rebooting"
MAX_FAILURES=3
REBOOT_WAIT=15

# Config file: $HUE_MODEM_CONFIG if set, else check-reset-modem.conf next to this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${HUE_MODEM_CONFIG:-${SCRIPT_DIR}/check-reset-modem.conf}"
if [[ -f "$CONFIG_FILE" ]]; then
    # shellcheck source=/dev/null
    source "$CONFIG_FILE"
fi

if [[ -z "$BRIDGE_IP" || -z "$API_KEY" ]]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: BRIDGE_IP and API_KEY must be set in ${CONFIG_FILE}" >&2
    exit 1
fi

BASE_URL="http://${BRIDGE_IP}/api/${API_KEY}"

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

# Prints "true", "false", or "" (if the bridge couldn't be reached/parsed)
get_light_state() {
    curl -s --max-time 10 "${BASE_URL}/lights/${LIGHT_ID}" \
        | grep -o '"on": *[a-z]*' | head -n 1 | grep -o '[a-z]*$' || true
}

# True if a reboot is in progress (marker exists and isn't stale)
reboot_in_progress() {
    [[ -f "$REBOOT_MARKER" ]] || return 1
    local started now
    started=$(cat "$REBOOT_MARKER" 2>/dev/null || echo 0)
    now=$(date +%s)
    # Anything older than the wait plus a generous margin is stale
    (( now - started < REBOOT_WAIT + 60 ))
}

reboot_modem() {
    log "Power-cycling modem outlet..."
    date +%s > "$REBOOT_MARKER"
    trap 'light_on >/dev/null; rm -f "$REBOOT_MARKER"' EXIT
    light_off
    log "Outlet OFF. Waiting ${REBOOT_WAIT}s..."
    sleep "$REBOOT_WAIT"
    light_on
    rm -f "$REBOOT_MARKER"
    trap - EXIT
    log "Outlet ON. Modem rebooting."
    set_failure_count 0
}

# --- Main ---

# Usage: check-reset-modem.sh [--outlet-only]
#   --outlet-only  Only make sure the outlet is ON; skip the internet check.
#                  Safe to run frequently (e.g. every 5 minutes).
OUTLET_ONLY=false
if [[ "${1:-}" == "--outlet-only" ]]; then
    OUTLET_ONLY=true
fi

# Make sure the outlet is ON unless we're intentionally in a reboot wait
state=$(get_light_state)
if [[ "$state" == "false" ]]; then
    if reboot_in_progress; then
        log "Outlet is OFF, but a reboot is in progress. Leaving it alone."
        exit 0
    fi
    log "Outlet is OFF unexpectedly. Turning it back ON."
    rm -f "$REBOOT_MARKER"
    light_on >/dev/null
    # Give the modem a chance to boot before counting failures
    exit 0
elif [[ -z "$state" ]]; then
    log "Could not read outlet state from Hue bridge."
fi

if [[ "$OUTLET_ONLY" == true ]]; then
    exit 0
fi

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
