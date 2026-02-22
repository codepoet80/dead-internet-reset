# Dead Internet Switch

Automatic modem rebooter. A cron job runs `check-reset-modem.sh` every hour. It pings a target IP to check internet connectivity. After 3 consecutive failures, it power-cycles the fiber modem by toggling a Hue smart outlet off and back on.

## Architecture

- `check-reset-modem.sh` — single bash script, run hourly via cron
- Failure count persisted in `/tmp/hue-modem-failures` (resets on reboot, which is fine)
- Logs to stdout; cron redirects to `/tmp/hue-modem.log`

## Hue API

- Uses Philips Hue API v1 (not CLIP v2)
- Bridge IP and API key are hardcoded at the top of the script
- The "Fiber Modem" outlet is light ID 46 — it only supports on/off (no brightness/color)
- API calls: `PUT /api/<key>/lights/46/state` with `{"on":true}` or `{"on":false}`

## Configuration

All tunables are variables at the top of `check-reset-modem.sh`:

- `BRIDGE_IP` — Hue bridge IP (192.168.10.140)
- `API_KEY` — Hue API key
- `PING_TARGET` — IP to ping for connectivity check (1.1.1.1)
- `LIGHT_ID` — Hue light/outlet ID (46)
- `MAX_FAILURES` — consecutive failures before reboot (3)
- `REBOOT_WAIT` — seconds to wait with outlet off (15)
