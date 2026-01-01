#!/usr/bin/env bash
set -euo pipefail

DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${DIR}/../lib/logging.sh"
source "${DIR}/../lib/validation.sh"
source "${DIR}/../lib/utils.sh"

require_cmd aws
require_cmd curl
require_gnu_date

INCAPSULA_IPS_URL=${INCAPSULA_IPS_URL:-https://my.incapsula.com/api/integration/v1/ips}
SECURITY_GROUP_ID=${SECURITY_GROUP_ID:-}
PROTOCOL=${PROTOCOL:-tcp}
PORTS=${PORTS:-80,443}
DRY_RUN=${DRY_RUN:-false}

if [[ -z "${SECURITY_GROUP_ID}" ]]; then
  echo "ERROR: SECURITY_GROUP_ID is required" >&2
  exit 2
fi

_tmpdir=$(mktemp_dir)
trap 'rm -rf "${_tmpdir}"' EXIT

wanted_file="${_tmpdir}/wanted.txt"
current_file="${_tmpdir}/current.txt"

log_info "Fetching Incapsula/Imperva CIDRs from ${INCAPSULA_IPS_URL}"
# Original script used: curl -k -s --data "resp_format=text" ...
# Keep the same request format for compatibility.
curl -ks --data "resp_format=text" "${INCAPSULA_IPS_URL}" \
  | sed -e 's/\r$//' \
  | awk 'NF' \
  | sort -u >"${wanted_file}"

if ! [[ -s "${wanted_file}" ]]; then
  fatal "No CIDRs returned from Incapsula endpoint; refusing to modify security group"
fi

# Build a list of current CIDRs in the SG for each target port.
# We only reconcile the specified PORTS and PROTOCOL.
IFS=',' read -r -a ports_arr <<<"${PORTS}"

>"${current_file}"
for p in "${ports_arr[@]}"; do
  aws ec2 describe-security-groups \
    --group-ids "${SECURITY_GROUP_ID}" \
    --query "SecurityGroups[0].IpPermissions[?IpProtocol=='${PROTOCOL}' && FromPort==\`${p}\` && ToPort==\`${p}\`].IpRanges[].CidrIp" \
    --output text \
    | tr '\t' '\n' \
    | awk 'NF' \
    >>"${current_file}" || true
done

sort -u "${current_file}" -o "${current_file}"

log_info "Desired CIDRs: $(wc -l <"${wanted_file}")"
log_info "Current CIDRs: $(wc -l <"${current_file}")"

# CIDRs to add: wanted - current
comm -23 "${wanted_file}" "${current_file}" >"${_tmpdir}/to_add.txt" || true
# CIDRs to remove: current - wanted
comm -13 "${wanted_file}" "${current_file}" >"${_tmpdir}/to_remove.txt" || true

add_count=$(wc -l <"${_tmpdir}/to_add.txt")
rm_count=$(wc -l <"${_tmpdir}/to_remove.txt")

log_info "CIDRs to add: ${add_count}; to remove: ${rm_count}"

if [[ "${DRY_RUN}" == "true" ]]; then
  echo "DRY_RUN=true; planned changes:"
  if [[ -s "${_tmpdir}/to_add.txt" ]]; then
    echo "ADD:"
    cat "${_tmpdir}/to_add.txt"
  fi
  if [[ -s "${_tmpdir}/to_remove.txt" ]]; then
    echo "REMOVE:"
    cat "${_tmpdir}/to_remove.txt"
  fi
  exit 0
fi

# Apply removals first (minimize window where untrusted CIDRs remain).
if [[ -s "${_tmpdir}/to_remove.txt" ]]; then
  while IFS= read -r cidr; do
    [[ -z "${cidr}" ]] && continue
    for p in "${ports_arr[@]}"; do
      log_info "Revoking ${PROTOCOL}:${p} from ${cidr}"
      aws ec2 revoke-security-group-ingress \
        --group-id "${SECURITY_GROUP_ID}" \
        --protocol "${PROTOCOL}" \
        --port "${p}" \
        --cidr "${cidr}" \
        >/dev/null || log_warn "Failed revoke (may not exist): ${cidr} port ${p}"
    done
  done <"${_tmpdir}/to_remove.txt"
fi

# Apply additions.
if [[ -s "${_tmpdir}/to_add.txt" ]]; then
  while IFS= read -r cidr; do
    [[ -z "${cidr}" ]] && continue
    for p in "${ports_arr[@]}"; do
      log_info "Authorizing ${PROTOCOL}:${p} from ${cidr}"
      aws ec2 authorize-security-group-ingress \
        --group-id "${SECURITY_GROUP_ID}" \
        --protocol "${PROTOCOL}" \
        --port "${p}" \
        --cidr "${cidr}" \
        >/dev/null || log_warn "Failed authorize (may already exist): ${cidr} port ${p}"
    done
  done <"${_tmpdir}/to_add.txt"
fi

log_info "Security group reconciliation complete"
