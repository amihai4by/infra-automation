# Migration notes

This repository refactors and replaces the legacy scripts in `legacy/archived-original-scripts/`.

## Mapping

- `backup-ec2-to-ami.sh` / `ja-backup1.sh` → `ec2/backup.sh`
- `ec2-delete-images.sh` and the cleanup portions of `ec2-to-ami-internetversion.txt` → `ec2/cleanup.sh`
- `changeSG.sh` → `security/update-incapsula-sg.sh`
- `template.sh` → `monitoring/graylog/check-stream.sh`
- `add to opsview-ubuntu.txt` → `monitoring/opsview/register-host.sh`
- `checkMySQLTableStatus.py` → `monitoring/mysql/check_mysql_table_status.py`
- `base_line_elk_dock1.sh` → `elk/docker-compose.yml`
