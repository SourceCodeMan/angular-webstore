#!/usr/bin/env bash
#
# check-bluebubbles.sh
# -----------------------------------------------------------------------------
# Health check for a BlueBubbles iMessage server running on a Mac.
#
# It performs an authenticated GET against the BlueBubbles REST API ping
# endpoint (/api/v1/ping). A healthy server replies HTTP 200 with a body that
# contains "pong". Anything else (timeout, connection refused, non-200, wrong
# body) is treated as a failure.
#
# Designed to be run hourly from a Linux home server via cron or a systemd
# timer. Results are appended to a log file; the exit code reflects health so
# schedulers / future alerting can act on it:
#
#   exit 0  -> healthy
#   exit 1  -> unhealthy (reachable but bad response)
#   exit 2  -> unreachable (timeout / connection refused / DNS)
#   exit 3  -> misconfiguration (e.g. missing password)
#
# Configuration is read from (in order of precedence):
#   1. Environment variables already set in the calling shell
#   2. A config file (default: ./config.env next to this script)
# -----------------------------------------------------------------------------

set -u

# --- Locate script dir so it works regardless of the caller's CWD ------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Load config file if present (env vars still take precedence) ------------
CONFIG_FILE="${BB_CONFIG_FILE:-$SCRIPT_DIR/config.env}"
if [[ -f "$CONFIG_FILE" ]]; then
  # shellcheck disable=SC1090
  set -a
  source "$CONFIG_FILE"
  set +a
fi

# --- Defaults ----------------------------------------------------------------
BB_SCHEME="${BB_SCHEME:-http}"          # http or https
BB_HOST="${BB_HOST:-}"                  # LAN IP or hostname of the MacBook, e.g. 192.168.1.50 or macbook.local
BB_PORT="${BB_PORT:-1234}"              # BlueBubbles server port (default 1234)
BB_PASSWORD="${BB_PASSWORD:-}"          # BlueBubbles server password
BB_TIMEOUT="${BB_TIMEOUT:-10}"          # per-request timeout in seconds
BB_LOG_FILE="${BB_LOG_FILE:-$SCRIPT_DIR/bluebubbles-health.log}"

# --- Helpers -----------------------------------------------------------------
timestamp() { date '+%Y-%m-%dT%H:%M:%S%z'; }

log_line() {
  # log_line <STATUS> <message...>
  local status="$1"; shift
  local line
  line="$(timestamp) [$status] $*"
  # Ensure the log directory exists, then append.
  mkdir -p "$(dirname "$BB_LOG_FILE")" 2>/dev/null
  echo "$line" >> "$BB_LOG_FILE"
  # Also echo to stdout so cron mail / journald capture it.
  echo "$line"
}

# --- Validate config ---------------------------------------------------------
if [[ -z "$BB_HOST" ]]; then
  log_line "CONFIG-ERROR" "BB_HOST is not set. Edit $CONFIG_FILE (see config.env.example)."
  exit 3
fi
if [[ -z "$BB_PASSWORD" ]]; then
  log_line "CONFIG-ERROR" "BB_PASSWORD is not set. Edit $CONFIG_FILE (see config.env.example)."
  exit 3
fi

# --- Build URL (password sent as query param, per BlueBubbles API) -----------
BASE="$BB_SCHEME://$BB_HOST:$BB_PORT"
PING_URL="$BASE/api/v1/ping?password=$BB_PASSWORD"

# A redacted version for logging so the password never hits the log file.
PING_URL_REDACTED="$BASE/api/v1/ping?password=***"

# --- Perform the check -------------------------------------------------------
# Capture HTTP code, total time, and body in one curl invocation.
# Format: <body>\n<<<HTTP_CODE>>><http_code> <<<TIME>>><time_total>
RESP="$(curl -sS \
  --max-time "$BB_TIMEOUT" \
  --connect-timeout "$BB_TIMEOUT" \
  -w $'\n<<<META>>>%{http_code} %{time_total}' \
  "$PING_URL" 2>/dev/null)"
CURL_EXIT=$?

# Split body from the appended meta line.
META="${RESP##*<<<META>>>}"
BODY="${RESP%$'\n'<<<META>>>*}"
HTTP_CODE="${META%% *}"
TIME_TOTAL="${META##* }"

# --- Interpret results -------------------------------------------------------
if [[ $CURL_EXIT -ne 0 ]]; then
  # Network-level failure: server unreachable, DNS failure, timeout, refused.
  case $CURL_EXIT in
    6)  reason="could not resolve host" ;;
    7)  reason="connection refused / host unreachable" ;;
    28) reason="timed out after ${BB_TIMEOUT}s" ;;
    *)  reason="curl error code $CURL_EXIT" ;;
  esac
  log_line "DOWN" "UNREACHABLE $PING_URL_REDACTED ($reason)"
  exit 2
fi

if [[ "$HTTP_CODE" == "200" ]] && [[ "$BODY" == *pong* ]]; then
  log_line "UP" "OK http=$HTTP_CODE time=${TIME_TOTAL}s $PING_URL_REDACTED"
  exit 0
fi

# Reachable, but the response is not a healthy pong (auth failure, server error).
short_body="$(echo "$BODY" | tr -d '\n' | cut -c1-200)"
log_line "DOWN" "UNHEALTHY http=$HTTP_CODE time=${TIME_TOTAL}s body=\"$short_body\" $PING_URL_REDACTED"
exit 1
