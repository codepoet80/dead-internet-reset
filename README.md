# Dead Internet Switch

Automatic modem rebooter. If the internet stays down, it power-cycles the modem by switching a Philips Hue smart outlet off and back on. It also turns the outlet back on if someone switches it off by accident.

## How it works

`check-reset-modem.sh` has two modes:

- **Full check** (no arguments): pings `PING_TARGET`. After `MAX_FAILURES` consecutive failed runs, it turns the outlet off, waits `REBOOT_WAIT` seconds, and turns it back on. Run this hourly.
- **Outlet-only check** (`--outlet-only`): if the outlet is off and no reboot is in progress, it turns the outlet back on. It doesn't ping anything. Run this often, e.g. every 5 minutes.

Both modes start by making sure the outlet is on. If a run finds it off unexpectedly, it turns it on and exits without counting an internet failure, so the modem gets time to boot.

While a reboot is in progress, the script writes the start time to `/tmp/hue-modem-rebooting`. Runs that see this file leave the outlet off. The script ignores the file if it's older than `REBOOT_WAIT` + 60 seconds, so an interrupted run can't leave the modem off for good.

## Requirements

- bash, `curl`, `ping`
- A Philips Hue bridge with the outlet paired to it
- A Hue API key (see [Hue's getting-started guide](https://developers.meethue.com/develop/get-started-2/))

## Setup

1. Create your config from the example:

   ```bash
   cp check-reset-modem.conf.example check-reset-modem.conf
   chmod 600 check-reset-modem.conf   # it holds your API key
   ```

2. Edit `check-reset-modem.conf` and set `BRIDGE_IP` and `API_KEY`. Optionally override:

   | Variable        | Default                     | Meaning                                 |
   |-----------------|-----------------------------|-----------------------------------------|
   | `PING_TARGET`   | `1.1.1.1`                   | IP to ping for the connectivity check   |
   | `LIGHT_ID`      | `46`                        | Hue light/outlet ID of the modem outlet |
   | `MAX_FAILURES`  | `3`                         | Consecutive failures before a reboot    |
   | `REBOOT_WAIT`   | `15`                        | Seconds to keep the outlet off          |
   | `FAILURE_FILE`  | `/tmp/hue-modem-failures`   | Where the failure count is stored       |
   | `REBOOT_MARKER` | `/tmp/hue-modem-rebooting`  | Reboot-in-progress marker               |

   The config file is loaded as bash, so keep it owned by you and not writable by anyone else.

   The script looks for `check-reset-modem.conf` next to itself. To keep it somewhere else, set `HUE_MODEM_CONFIG` to its path.

   To find your outlet's light ID, list your lights: `curl http://<BRIDGE_IP>/api/<API_KEY>/lights`.

3. Make the script executable and test it:

   ```bash
   chmod +x check-reset-modem.sh
   ./check-reset-modem.sh --outlet-only   # outlet check only
   ./check-reset-modem.sh                 # full check
   ```

## Cron

Edit your crontab with `crontab -e` and add (replace `/path/to`):

```cron
# Every 5 minutes: turn the modem outlet back on if someone switched it off
2-59/5 * * * * /path/to/check-reset-modem.sh --outlet-only >> /tmp/hue-modem.log 2>&1

# Hourly: internet check; power-cycle the modem after MAX_FAILURES consecutive failures
0 * * * * /path/to/check-reset-modem.sh >> /tmp/hue-modem.log 2>&1
```

The `2-59/5` offset keeps the frequent check from starting at the same moment as the hourly run. Running both at once is safe anyway, because of the reboot marker.

To keep the config somewhere other than next to the script, set `HUE_MODEM_CONFIG` in the crontab:

```cron
HUE_MODEM_CONFIG=/home/me/.config/check-reset-modem.conf
```

## Logs

Both modes log to stdout, and the cron lines above append that to `/tmp/hue-modem.log`. The outlet-only check is silent while the outlet is on. It logs only when it turns the outlet back on or can't reach the bridge. In normal use the log grows by about 24 short lines a day, and `/tmp` is usually cleared on reboot.

```bash
tail -f /tmp/hue-modem.log
```
