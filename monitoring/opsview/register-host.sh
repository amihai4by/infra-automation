#!/usr/bin/env bash
set -euo pipefail

# Installs Opsview agent (Debian/Ubuntu) and registers this host via Opsview REST API.
# Refactors legacy: "add to opsview-ubuntu.txt".

DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${DIR}/../../lib/logging.sh"
source "${DIR}/../../lib/validation.sh"

require_cmd curl
require_cmd sed

OPSVIEW_URL=${OPSVIEW_URL:-}              # e.g. https://monitoring-server.organization.com
OPSVIEW_USERNAME=${OPSVIEW_USERNAME:-}
OPSVIEW_PASSWORD=${OPSVIEW_PASSWORD:-}
HOSTGROUP=${HOSTGROUP:-Linux}
HOSTTEMPLATE=${HOSTTEMPLATE:-Linux Instance}
ICON_NAME=${ICON_NAME:-SYMBOL - Network Cloud}

# Agent package URL must be provided explicitly because Opsview agent versions and filenames vary by deployment.
# Example:
#   OPSVIEW_AGENT_DEB_URL=https://s3.amazonaws.com/opsview-agents/opsview-agent_6.11.0_amd64.deb
OPSVIEW_AGENT_DEB_URL=${OPSVIEW_AGENT_DEB_URL:-}
INSTALL_AGENT=${INSTALL_AGENT:-true}

require_env OPSVIEW_URL OPSVIEW_USERNAME OPSVIEW_PASSWORD

if [[ "${INSTALL_AGENT}" == "true" ]]; then
  require_cmd apt-get
  require_cmd dpkg

  if [[ -z "${OPSVIEW_AGENT_DEB_URL}" ]]; then
    fatal "OPSVIEW_AGENT_DEB_URL is required when INSTALL_AGENT=true"
  fi

  log_info "Installing Opsview agent dependencies"
  sudo apt-get -y -q update
  sudo apt-get -y -q install libgetopt-mixed-perl libmcrypt4

  deb_path="/tmp/opsview-agent.deb"
  log_info "Downloading Opsview agent package"
  curl -fsSL "${OPSVIEW_AGENT_DEB_URL}" -o "${deb_path}"

  log_info "Installing Opsview agent"
  sudo dpkg -i "${deb_path}"
  sudo service opsview-agent start || sudo systemctl start opsview-agent || true
fi

# AWS metadata is used in the legacy script; keep the same approach.
# These endpoints exist only on AWS.
META=http://169.254.169.254/latest/meta-data

NAME=${NAME_OVERRIDE:-$(curl -fsS "${META}/public-hostname" 2>/dev/null || hostname)}
IP=${IP_OVERRIDE:-$(curl -fsS "${META}/public-ipv4" 2>/dev/null || true)}
INSTANCE_ID=${INSTANCE_ID_OVERRIDE:-$(curl -fsS "${META}/instance-id" 2>/dev/null || true)}

if [[ -z "${IP}" ]]; then
  # Fall back to private IP if public not available.
  IP=$(curl -fsS "${META}/local-ipv4" 2>/dev/null || true)
fi

if [[ -z "${IP}" ]]; then
  fatal "Could not determine host IP (set IP_OVERRIDE to bypass metadata)"
fi

log_info "Logging in to Opsview API"
TOKEN=$(curl -ksS --data "username=${OPSVIEW_USERNAME}&password=${OPSVIEW_PASSWORD}" "${OPSVIEW_URL}/rest/login" \
  | sed -e 's/^.*"token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*$/\1/')

if [[ -z "${TOKEN}" || "${TOKEN}" == "{"* ]]; then
  fatal "Failed to obtain Opsview token. Check OPSVIEW_URL/credentials and connectivity."
fi

host_payload=$(cat <<JSON
{
  "name": "${NAME}",
  "ip": "${IP}",
  "hostgroup": {"name": "${HOSTGROUP}"},
  "hosttemplates": [{"name": "${HOSTTEMPLATE}"}],
  "icon": {"name": "${ICON_NAME}"},
  "hostattributes": [
    {"name": "AWS_INSTANCE", "value": "${NAME}"},
    {"name": "AWS_INSTANCE_ID", "value": "${INSTANCE_ID}"}
  ]
}
JSON
)

log_info "Registering host ${NAME} (${IP})"
# Opsview expects token headers on subsequent calls. citeturn0search2turn0search6
resp=$(curl -ksS -X PUT \
  -H "X-Opsview-Username: ${OPSVIEW_USERNAME}" \
  -H "X-Opsview-Token: ${TOKEN}" \
  -H "Content-Type: application/json" \
  -d "${host_payload}" \
  "${OPSVIEW_URL}/rest/config/host/")

echo "${resp}"

log_info "Requesting Opsview reload"
curl -ksS -X POST \
  -H "X-Opsview-Username: ${OPSVIEW_USERNAME}" \
  -H "X-Opsview-Token: ${TOKEN}" \
  -H "Content-Type: application/json" \
  "${OPSVIEW_URL}/rest/reload" \
  >/dev/null || log_warn "Reload request failed (host may still be staged)."

log_info "Opsview registration complete"
