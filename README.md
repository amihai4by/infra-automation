# infra-automation

A consolidated, secure refactor of the scripts found under `legacy/archived-original-scripts/`.

This repository is designed to run with **AWS CLI v2** and **IAM roles / standard AWS credential sources**.
It intentionally does **not** support hard-coded access keys.

## Repository layout

- `ec2/` — EC2 backup, cleanup, listing, and restore helpers.
- `security/` — Security group reconciliation utilities.
- `monitoring/` — Opsview, Graylog, and MySQL check tools.
- `elk/` — A docker-compose baseline for a single-node Elastic Stack.
- `lib/` — Shared bash helper library.
- `legacy/` — Read-only archive of original scripts.

## Requirements

- Bash 4+
- AWS CLI v2
- GNU `date` (Linux default)
- `curl`
- `jq` (only required for Graylog check script)
- `mail`/`mailx` (only if you enable email reporting)

## EC2 AMI backups

### Selection logic

Instances are selected when they have the tag:

- `BACKUP=ON`

### Backup command

```bash
cd ec2
./backup.sh
```

Key environment variables:

- `AMI_NAME_PREFIX` (default: instance Name tag)
- `CREATED_BY_TAG` (default: `infra-automation`)
- `RETENTION_DAYS` (default: `14`)
- `NO_REBOOT` (default: `true`)
- `MAIL_TO` (optional) — if set, a report email is sent via `mail`.

The backup process tags both the AMI and all created snapshots using `--tag-specifications`. citeturn0search1turn0search17

### Cleanup command

```bash
cd ec2
./cleanup.sh
```

Key environment variables:

- `RETENTION_DAYS` (default: `14`)
- `CREATED_BY_TAG` (default: `infra-automation`)
- `DRY_RUN` (default: `true`)

Cleanup:

1. Finds AMIs owned by the account with tag `CreatedBy=$CREATED_BY_TAG`.
2. Compares their `CreationDate` to the cutoff.
3. Deregisters AMIs and deletes associated snapshots.

## Imperva/Incapsula IPs → Security Group reconciliation

```bash
cd security
./update-incapsula-sg.sh
```

Key environment variables:

- `INCAPSULA_IPS_URL` (default matches the original script)
- `SECURITY_GROUP_ID` (required)
- `PORTS` (default: `80,443`)
- `PROTOCOL` (default: `tcp`)

This script is **idempotent**: it adds missing CIDRs and removes CIDRs that are no longer published.

## Monitoring

### Opsview

- `monitoring/opsview/register-host.sh` installs the agent (Debian/Ubuntu) and registers the host via Opsview REST API token auth.

You must provide:

- `OPSVIEW_URL`
- `OPSVIEW_USERNAME`
- `OPSVIEW_PASSWORD`

### Graylog

- `monitoring/graylog/check-stream.sh` checks a stream’s `/alerts/check` endpoint and returns Nagios-style exit codes.

### MySQL

- `monitoring/mysql/check_mysql_table_status.py` is a **Python 3** port of the original plugin.

## ELK baseline

`elk/docker-compose.yml` is a reproducible baseline to run Elasticsearch + Logstash + Kibana using Docker Compose.
It uses official Elastic images and modern configuration conventions. citeturn0search3turn0search19

## Security notes

- All embedded AWS keys found in the legacy files must be considered compromised and rotated immediately.
- Do not commit secrets. Use environment variables, AWS profiles, or instance roles.

