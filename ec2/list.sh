#!/usr/bin/env bash
set -euo pipefail

DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "${DIR}/../lib/aws.sh"
source "${DIR}/../lib/validation.sh"

require_cmd aws
require_aws_cli
require_aws_auth

aws ec2 describe-instances \
  --filters "Name=tag:BACKUP,Values=ON" \
  --query 'Reservations[].Instances[].{InstanceId:InstanceId,State:State.Name,Name:Tags[?Key==`Name`].Value|[0],AZ:Placement.AvailabilityZone,Type:InstanceType,PrivateIP:PrivateIpAddress,PublicIP:PublicIpAddress}' \
  --output table
