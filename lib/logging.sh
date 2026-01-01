#!/usr/bin/env bash
set -euo pipefail

# Structured logging for shell scripts.
# Output format: ISO8601Z LEVEL component message

LOG_COMPONENT=${LOG_COMPONENT:-$(basename "${0}")}
LOG_LEVEL=${LOG_LEVEL:-INFO}
SYSLOG_FACILITY=${SYSLOG_FACILITY:-local1}
SYSLOG_TAG=${SYSLOG_TAG:-$(basename "${0}")}
SYSLOG_ENABLED=${SYSLOG_ENABLED:-0}

_ts() { date -u '+%Y-%m-%dT%H:%M:%SZ'; }

_log() {
  local level=$1; shift
  local msg="$*"
  printf '%s %s %s %s\n' "$(_ts)" "$level" "$LOG_COMPONENT" "$msg" >&2
  if [[ "${SYSLOG_ENABLED}" == "1" ]]; then
    logger -p "${SYSLOG_FACILITY}.info" -t "${SYSLOG_TAG}" -- "$level $msg"
  fi
}

log_debug() { [[ "${LOG_LEVEL}" == "DEBUG" ]] && _log DEBUG "$@" || true; }
log_info()  { _log INFO  "$@"; }
log_warn()  { _log WARN  "$@"; }
log_error() { _log ERROR "$@"; }

fatal() {
  log_error "$@"
  exit 2
}
