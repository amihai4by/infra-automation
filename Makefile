SHELL := /bin/bash

.PHONY: help lint shellcheck

help:
	@echo "Targets:"
	@echo "  lint        - basic sanity checks (bash + python)"
	@echo "  dry-backup   - run EC2 backup in DRY_RUN mode (no AMIs created)"
	@echo "  cleanup      - run EC2 cleanup (default DRY_RUN=true)"
	@echo "  elk-up       - start the Elastic Stack (docker compose)"
	@echo "  elk-down     - stop the Elastic Stack"

lint:
	@command -v bash >/dev/null
	@command -v python3 >/dev/null
	@python3 -m py_compile monitoring/mysql/check_mysql_table_status.py
	@echo "OK"

dry-backup:
	@(cd ec2 && DRY_RUN=true ./backup.sh)

cleanup:
	@(cd ec2 && ./cleanup.sh)

elk-up:
	@(cd elk && docker compose up -d)

elk-down:
	@(cd elk && docker compose down)
