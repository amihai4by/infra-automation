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
DRY_RUN=${DRY_RUN:-true}

now_epoch=$(date -u +%s)
cutoff_epoch=$((now_epoch - (RETENTION_DAYS*86400)))

log_info "Starting AMI cleanup (CreatedBy=${CREATED_BY_TAG}, RetentionDays=${RETENTION_DAYS}, DryRun=${DRY_RUN})"

images=$(aws ec2 describe-images --owners self --filters "Name=tag:CreatedBy,Values=${CREATED_BY_TAG}" --query 'Images[].ImageId' --output text || true)
if [[ -z "${images}" ]]; then
  log_info "No images found with tag CreatedBy=${CREATED_BY_TAG}"
  exit 0
fi

for image_id in ${images}; do
  created_epoch=$(image_creation_date_epoch "${image_id}")
  if (( created_epoch > cutoff_epoch )); then
    log_debug "Keeping ${image_id} (created_epoch=${created_epoch})"
    continue
  fi

  creation_date=$(aws ec2 describe-images --image-ids "${image_id}" --query 'Images[0].CreationDate' --output text)
  name=$(aws ec2 describe-images --image-ids "${image_id}" --query 'Images[0].Name' --output text)

  log_warn "Deleting AMI ${image_id} name=${name} CreationDate=${creation_date}"

  snapshots=$(list_snapshots_for_image "${image_id}" || true)

  if is_truthy "${DRY_RUN}"; then
    echo "DRY_RUN: would deregister-image ${image_id}"
    if [[ -n "${snapshots}" ]]; then
      for snap in ${snapshots}; do
        echo "DRY_RUN: would delete-snapshot ${snap} (from ${image_id})"
      done
    fi
    continue
  fi

  aws ec2 deregister-image --image-id "${image_id}" >/dev/null
  log_info "Deregistered ${image_id}"

  if [[ -n "${snapshots}" ]]; then
    for snap in ${snapshots}; do
      aws ec2 delete-snapshot --snapshot-id "${snap}" >/dev/null || log_warn "Failed to delete snapshot ${snap} (continuing)"
      log_info "Deleted snapshot ${snap}"
    done
  fi

done

log_info "Cleanup completed"
