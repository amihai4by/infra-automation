# ELK baseline (Docker Compose)

This directory replaces the legacy `base_line_elk_dock1.sh` with a reproducible Docker Compose setup.

## Quick start

1. Copy `.env.example` to `.env` and set `ELASTIC_VERSION`.
2. Start the stack:

```bash
docker compose up -d
```

3. Generate a test log:

```bash
echo 101 >> var/log/test.log
```

4. Verify Elasticsearch:

```bash
curl http://localhost:9200/
```

5. Open Kibana:

- http://localhost:5601

Notes

- `ELASTICSEARCH_HOSTS` is the supported environment variable for Kibana. citeturn0search7turn0search3
