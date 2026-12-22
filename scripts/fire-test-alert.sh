#!/usr/bin/env bash
# 백엔드에 테스트 경보를 보내요. (서명 검증 추가 전 임시용)
set -euo pipefail
curl -fsS -X POST "${BACKEND_URL:-http://localhost:8080}/webhooks/grafana" \
  -H 'Content-Type: application/json' \
  -d '{"status":"firing","alerts":[{"labels":{"alertname":"OrderErrorRate","service":"order-api","env":"demo"},"startsAt":"2026-12-16T05:04:00Z"}]}'
echo
