# Dead Internet Switch

Automatic modem rebooter. A cron job runs `check-reset-modem.sh` every hour. It pings a target IP to check internet connectivity. After 3 consecutive failures, it power-cycles the fiber modem by toggling a Hue smart outlet off and back on.

## Architecture

- `check-reset-modem.sh` — single bash script, run hourly via cron
- `check-reset-modem.sh --outlet-only` — run frequently (e.g. every 5 min) via a second cron entry; only turns the outlet back ON if it's off outside a reboot, no internet check
- Reboot-in-progress marker in `/tmp/hue-modem-rebooting` (start epoch) so the outlet check doesn't undo a power-cycle
- Failure count persisted in `/tmp/hue-modem-failures` (resets on reboot, which is fine)
- Logs to stdout; cron redirects to `/tmp/hue-modem.log`

## Hue API

- Uses Philips Hue API v1 (not CLIP v2)
- Bridge IP and API key come from the config file (see below)
- The "Fiber Modem" outlet is light ID 46 — it only supports on/off (no brightness/color)
- API calls: `PUT /api/<key>/lights/46/state` with `{"on":true}` or `{"on":false}`

## Configuration

Settings live in `check-reset-modem.conf` next to the script (gitignored; copy from `check-reset-modem.conf.example`), or the path in `$HUE_MODEM_CONFIG`. It's sourced as bash. `BRIDGE_IP` and `API_KEY` are required; the rest have defaults in the script:

- `BRIDGE_IP` — Hue bridge IP (192.168.10.140)
- `API_KEY` — Hue API key
- `PING_TARGET` — IP to ping for connectivity check (1.1.1.1)
- `LIGHT_ID` — Hue light/outlet ID (46)
- `MAX_FAILURES` — consecutive failures before reboot (3)
- `REBOOT_WAIT` — seconds to wait with outlet off (15)
