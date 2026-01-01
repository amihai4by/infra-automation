#!/usr/bin/env bash
set -euo pipefail

DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${DIR}/../lib/logging.sh"
source "${DIR}/../lib/aws.sh"
source "${DIR}/../lib/validation.sh"
source "${DIR}/../lib/utils.sh"

require_cmd aws
require_gnu_date
require_aws_cli
require_aws_auth

CREATED_BY_TAG=${CREATED_BY_TAG:-infra-automation}
RETENTION_DAYS=${RETENTION_DAYS:-14}
NO_REBOOT=${NO_REBOOT:-true}
DATE_SUFFIX=$(date -u '+%F_%H-%M-%SZ')
DRY_RUN=${DRY_RUN:-false}
MAIL_TO=${MAIL_TO:-}

# Optional filter: only back up instances that match this Name tag glob (case-sensitive).
NAME_GLOB=${NAME_GLOB:-}

_tmpdir=$(mktemp_dir)
trap 'rm -rf "${_tmpdir}"' EXIT
REPORT_FILE="${_tmpdir}/backup_report.txt"

log_info "Starting EC2->AMI backup run (CreatedBy=${CREATED_BY_TAG}, RetentionDays=${RETENTION_DAYS}, DryRun=${DRY_RUN})"

instances=$(list_backup_instances || true)
if [[ -z "${instances}" ]]; then
  log_warn "No instances matched tag BACKUP=ON"
  echo "No instances matched tag BACKUP=ON" >"${REPORT_FILE}"
else
  {
    echo "EC2 -> AMI backup report"
    echo "RunUTC: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    echo "CreatedBy: ${CREATED_BY_TAG}"
    echo "RetentionDays: ${RETENTION_DAYS}"
    echo
  } >"${REPORT_FILE}"

  for instance_id in ${instances}; do
    inst_name=$(get_instance_name "${instance_id}")
    if [[ -z "${inst_name}" || "${inst_name}" == "None" ]]; then
      inst_name="${instance_id}"
    fi

    if [[ -n "${NAME_GLOB}" ]]; then
      if [[ "${inst_name}" != ${NAME_GLOB} ]]; then
        log_debug "Skipping ${instance_id} (${inst_name}) due to NAME_GLOB=${NAME_GLOB}"
        continue
      fi
    fi

    ami_name="${inst_name}_${DATE_SUFFIX}"

    log_info "Creating AMI for ${instance_id} (${inst_name}) as ${ami_name}"

    if is_truthy "${DRY_RUN}"; then
      echo "DRY_RUN: would create AMI for ${instance_id} (${inst_name}) name=${ami_name}" | tee -a "${REPORT_FILE}" >/dev/null
      continue
    fi

    no_reboot_flag=()
    if is_truthy "${NO_REBOOT}"; then
      no_reboot_flag+=(--no-reboot)
    fi

    # Tag both the AMI and all created snapshots.
    # AWS CLI create-image supports tagging image/snapshot via --tag-specifications.
    image_id=$(aws ec2 create-image \
      --instance-id "${instance_id}" \
      --name "${ami_name}" \
      "${no_reboot_flag[@]}" \
      --tag-specifications \
        "ResourceType=image,Tags=[{Key=CreatedBy,Value=${CREATED_BY_TAG}},{Key=SourceInstanceId,Value=${instance_id}},{Key=SourceInstanceName,Value=${inst_name}},{Key=RetentionDays,Value=${RETENTION_DAYS}}]" \
        "ResourceType=snapshot,Tags=[{Key=CreatedBy,Value=${CREATED_BY_TAG}},{Key=SourceInstanceId,Value=${instance_id}},{Key=SourceInstanceName,Value=${inst_name}},{Key=RetentionDays,Value=${RETENTION_DAYS}}]" \
      --query 'ImageId' \
      --output text)

    echo "Created AMI: ${image_id} for ${instance_id} (${inst_name}) name=${ami_name}" | tee -a "${REPORT_FILE}" >/dev/null
  done
fi

if [[ -n "${MAIL_TO}" ]]; then
  if command -v mail >/dev/null 2>&1; then
    subject="EC2 AMI Backup Results - $(date -u '+%Y-%m-%d')"
    mail -s "${subject}" "${MAIL_TO}" <"${REPORT_FILE}" || log_warn "mail failed (MAIL_TO=${MAIL_TO})"
  else
    log_warn "MAIL_TO is set but 'mail' command not found; skipping email"
  fi
fi

log_info "Backup run completed. Report: ${REPORT_FILE}"
cat "${REPORT_FILE}"
