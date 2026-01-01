#!/usr/bin/env bash
set -euo pipefail

# AWS helper functions. Requires AWS CLI v2.

require_aws_cli() {
  command -v aws >/dev/null 2>&1 || {
    echo "ERROR: aws CLI not found in PATH" >&2
    exit 2
  }
}

require_aws_auth() {
  # Validates that the AWS CLI can call STS.
  aws sts get-caller-identity --output json >/dev/null 2>&1 || {
    echo "ERROR: AWS credentials not available. Use an IAM role or configure credentials." >&2
    exit 2
  }
}

aws_region() {
  aws configure get region 2>/dev/null || true
}

get_instance_name() {
  local instance_id=$1
  aws ec2 describe-instances \
    --instance-ids "$instance_id" \
    --query 'Reservations[0].Instances[0].Tags[?Key==`Name`].Value | [0]' \
    --output text 2>/dev/null | sed -e 's/None//g'
}

list_backup_instances() {
  # Instances where tag BACKUP=ON
  aws ec2 describe-instances \
    --filters "Name=tag:BACKUP,Values=ON" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[].Instances[].InstanceId' \
    --output text
}

list_images_by_tag_created_by() {
  local created_by=$1
  aws ec2 describe-images \
    --owners self \
    --filters "Name=tag:CreatedBy,Values=${created_by}" \
    --query 'Images[].ImageId' \
    --output text
}

image_creation_date_epoch() {
  local image_id=$1
  # CreationDate is ISO 8601 like 2020-01-01T00:00:00.000Z
  local cd
  cd=$(aws ec2 describe-images --image-ids "$image_id" --query 'Images[0].CreationDate' --output text)
  # Convert to epoch seconds; GNU date required.
  date -d "$cd" +%s
}

list_snapshots_for_image() {
  local image_id=$1
  # Collect snapshot IDs referenced in the image's block device mappings.
  aws ec2 describe-images \
    --image-ids "$image_id" \
    --query 'Images[0].BlockDeviceMappings[].Ebs.SnapshotId' \
    --output text
}
