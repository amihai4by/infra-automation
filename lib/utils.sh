#!/usr/bin/env bash
set -euo pipefail

mktemp_dir() {
  local d
  d=$(mktemp -d 2>/dev/null || mktemp -d -t 'infra-automation')
  echo "$d"
}

is_truthy() {
  local v="${1:-}"
  shopt -s nocasematch
  [[ "$v" =~ ^(1|true|yes|y|on)$ ]]
}
