#!/usr/bin/env bash
set -euo pipefail

# Nagios-style check for Graylog stream alerts.
# Refactors legacy: template.sh
#
# Endpoint:
#   GET /streams/<stream-id>/alerts/check
# Expected JSON includes: total_triggered

DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${DIR}/../../lib/logging.sh"
source "${DIR}/../../lib/validation.sh"

require_cmd curl
require_cmd jq

GRAYLOG_URL=${GRAYLOG_URL:-}   # e.g. http://graylog.example.com:12900
STREAM_ID=${STREAM_ID:-}
USER=${USER:-}
PASSWORD=${PASSWORD:-}
EXPECT=${EXPECT:-OFF}          # OFF or ON
TIMEOUT=${TIMEOUT:-10}

usage() {
  cat <<USAGE
Usage:
  GRAYLOG_URL=http://host:12900 STREAM_ID=<id> USER=<user> PASSWORD=<pass> ./check-stream.sh

Optional:
  EXPECT=OFF|ON (default OFF)
  TIMEOUT=10

Exit codes:
  0 OK
  2 CRITICAL
USAGE
}

if [[ -z "${GRAYLOG_URL}" || -z "${STREAM_ID}" || -z "${USER}" || -z "${PASSWORD}" ]]; then
  usage
  exit 2
fi

url="${GRAYLOG_URL%/}/streams/${STREAM_ID}/alerts/check"

json=$(curl -fsS --max-time "${TIMEOUT}" -u "${USER}:${PASSWORD}" "${url}")
triggered=$(echo "${json}" | jq -r '.total_triggered // 0')

if ! [[ "${triggered}" =~ ^[0-9]+$ ]]; then
  echo "UNKNOWN: could not parse total_triggered"
  exit 2
fi

state="OFF"
if (( triggered > 0 )); then
  state="ON"
fi

if [[ "${EXPECT}" == "OFF" ]]; then
  if [[ "${state}" == "OFF" ]]; then
    echo "OK: Alarm:OFF Stream:${STREAM_ID} total_triggered=${triggered}"
    exit 0
  else
    echo "CRITICAL: Alarm:ON Stream:${STREAM_ID} total_triggered=${triggered}"
    exit 2
  fi
elif [[ "${EXPECT}" == "ON" ]]; then
  if [[ "${state}" == "ON" ]]; then
    echo "OK: Alarm:ON Stream:${STREAM_ID} total_triggered=${triggered}"
    exit 0
  else
    echo "CRITICAL: Alarm:OFF Stream:${STREAM_ID} total_triggered=${triggered}"
    exit 2
  fi
else
  echo "UNKNOWN: EXPECT must be OFF or ON"
  exit 2
fi
