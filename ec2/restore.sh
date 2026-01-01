#!/usr/bin/env bash
set -euo pipefail

# Minimal helper to launch an instance from an existing AMI.
# This is intentionally explicit: you must provide the networking parameters.

DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${DIR}/../lib/logging.sh"
source "${DIR}/../lib/validation.sh"

require_cmd aws

usage() {
  cat <<USAGE
Usage:
  ./restore.sh --ami-id <ami-...> --subnet-id <subnet-...> --sg-id <sg-...> --instance-type <t3.micro> [--key-name <key>] [--iam-instance-profile <profile>] [--name <NameTag>]

Environment:
  DRY_RUN=true|false (default false)
USAGE
}

AMI_ID=""
SUBNET_ID=""
SG_ID=""
INSTANCE_TYPE=""
KEY_NAME=""
IAM_PROFILE=""
NAME=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ami-id) AMI_ID="$2"; shift 2;;
    --subnet-id) SUBNET_ID="$2"; shift 2;;
    --sg-id) SG_ID="$2"; shift 2;;
    --instance-type) INSTANCE_TYPE="$2"; shift 2;;
    --key-name) KEY_NAME="$2"; shift 2;;
    --iam-instance-profile) IAM_PROFILE="$2"; shift 2;;
    --name) NAME="$2"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1" >&2; usage; exit 2;;
  esac
done

if [[ -z "$AMI_ID" || -z "$SUBNET_ID" || -z "$SG_ID" || -z "$INSTANCE_TYPE" ]]; then
  usage
  exit 2
fi

DRY_RUN=${DRY_RUN:-false}

args=(
  aws ec2 run-instances
  --image-id "$AMI_ID"
  --instance-type "$INSTANCE_TYPE"
  --subnet-id "$SUBNET_ID"
  --security-group-ids "$SG_ID"
  --query 'Instances[0].InstanceId'
  --output text
)

if [[ -n "$KEY_NAME" ]]; then
  args+=(--key-name "$KEY_NAME")
fi

if [[ -n "$IAM_PROFILE" ]]; then
  args+=(--iam-instance-profile Name="$IAM_PROFILE")
fi

if [[ -n "$NAME" ]]; then
  args+=(--tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${NAME}}]")
fi

if [[ "$DRY_RUN" == "true" ]]; then
  log_info "DRY_RUN: ${args[*]}"
  exit 0
fi

instance_id=$("${args[@]}")
log_info "Launched instance ${instance_id} from ${AMI_ID}"
echo "${instance_id}"
