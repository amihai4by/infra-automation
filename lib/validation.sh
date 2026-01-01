#!/usr/bin/env bash
set -euo pipefail

require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "ERROR: required command not found: $cmd" >&2
    exit 2
  }
}

require_gnu_date() {
  date -d '1970-01-01T00:00:00Z' +%s >/dev/null 2>&1 || {
    echo "ERROR: GNU date required (date -d ...). On macOS install coreutils and use gdate." >&2
    exit 2
  }
}

require_env() {
  local var
  for var in "$@"; do
    if [[ -z "${!var:-}" ]]; then
      echo "ERROR: required environment variable not set: $var" >&2
      exit 2
    fi
  done
}
