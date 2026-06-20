# BlueBubbles Health Check

Hourly health monitoring for a [BlueBubbles](https://bluebubbles.app/) iMessage
server running on a Mac, scheduled from a Linux home server.

## How it works

BlueBubbles exposes a REST API (default port `1234`). This kit performs an
authenticated `GET /api/v1/ping` against it. A healthy server responds with
HTTP `200` and a body containing `pong`. The check script
([`check-bluebubbles.sh`](./check-bluebubbles.sh)) logs each result and returns
an exit code so cron / systemd (and future alerting) can act on it:

| Exit | Meaning                                             |
|------|-----------------------------------------------------|
| `0`  | Healthy (`200` + `pong`)                             |
| `1`  | Reachable but unhealthy (bad auth, server error)    |
| `2`  | Unreachable (timeout, connection refused, DNS)      |
| `3`  | Misconfiguration (missing host/password)            |

Each run appends a line to `bluebubbles-health.log`, e.g.:

```
2026-06-20T08:00:01-0700 [UP]   OK http=200 time=0.043s http://192.168.1.50:1234/api/v1/ping?password=***
2026-06-20T09:00:02-0700 [DOWN] UNREACHABLE http://192.168.1.50:1234/api/v1/ping?password=*** (connection refused / host unreachable)
```

The password is always redacted in the log.

## Setup

1. **On the MacBook (BlueBubbles):** note the server **port** and **password**
   from BlueBubbles → Settings → Server. A static LAN IP for the Mac is
   recommended so the address doesn't change (set a DHCP reservation in your
   router, or a manual IP).

2. **On the home server**, clone/copy this repo, then configure:

   ```bash
   cd ops/bluebubbles-healthcheck
   cp config.env.example config.env
   chmod 600 config.env          # contains the server password
   $EDITOR config.env            # set BB_HOST, BB_PORT, BB_PASSWORD
   chmod +x check-bluebubbles.sh
   ```

3. **Test it manually:**

   ```bash
   ./check-bluebubbles.sh; echo "exit=$?"
   ```

   You should see an `[UP]` line and `exit=0`. If not, the exit code and log
   message tell you whether it's a config, network, or auth problem.

## Schedule it hourly

Pick **one** of the following.

### Option A — systemd timer (recommended)

```bash
# Adjust the paths inside the unit files to where the repo lives, then:
sudo cp systemd/bluebubbles-healthcheck.service /etc/systemd/system/
sudo cp systemd/bluebubbles-healthcheck.timer   /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now bluebubbles-healthcheck.timer

# Verify:
systemctl list-timers bluebubbles-healthcheck.timer
journalctl -u bluebubbles-healthcheck.service --no-pager
```

`Persistent=true` means a missed run (server asleep/off) fires as soon as the
machine is back.

### Option B — cron

```bash
crontab -e
```

Add (update the path):

```cron
# BlueBubbles health check, every hour on the hour
0 * * * * /opt/angular-webstore/ops/bluebubbles-healthcheck/check-bluebubbles.sh >/dev/null 2>&1
```

The script writes its own timestamped log, so cron output is discarded here.

## Watching the log

```bash
tail -f ops/bluebubbles-healthcheck/bluebubbles-health.log
# Recent failures only:
grep DOWN ops/bluebubbles-healthcheck/bluebubbles-health.log
```

## Configuration reference

All values can be set in `config.env` or as environment variables (env wins).

| Variable      | Default                | Description                                      |
|---------------|------------------------|--------------------------------------------------|
| `BB_HOST`     | _(required)_           | LAN IP or hostname of the Mac (e.g. `192.168.1.50`) |
| `BB_PORT`     | `1234`                 | BlueBubbles server port                          |
| `BB_PASSWORD` | _(required)_           | BlueBubbles server password                      |
| `BB_SCHEME`   | `http`                 | `http` or `https`                                |
| `BB_TIMEOUT`  | `10`                   | Per-request timeout (seconds)                    |
| `BB_LOG_FILE` | `./bluebubbles-health.log` | Where results are appended                   |

## Adding alerts later

Currently the kit is **log-only**. To get notified on failure, the cleanest hook
is the script's exit code. For example, append to the cron line:

```cron
0 * * * * /path/check-bluebubbles.sh || /path/notify.sh "BlueBubbles is DOWN"
```

…where `notify.sh` sends an email, hits an IFTTT webhook for a phone push, or
files a Todoist task. Ask and this can be wired up.
