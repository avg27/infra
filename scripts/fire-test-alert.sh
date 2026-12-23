#!/usr/bin/env bash
# 백엔드에 테스트 경보를 보내요. infra/.env의 GRAFANA_WEBHOOK_TOKEN을 써요.
set -euo pipefail
cd "$(dirname "$0")/.."
TOKEN=$(sed -n 's/^GRAFANA_WEBHOOK_TOKEN=//p' .env)
curl -fsS -X POST "${BACKEND_URL:-http://localhost:8080}/webhooks/grafana" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"status":"firing","alerts":[{"status":"firing","labels":{"alertname":"OrderErrorRate","service":"order-api","env":"demo"},"startsAt":"2026-12-16T05:04:00Z"}]}'
echo
