#!/usr/bin/env bash
# 시연을 처음 상태로 되돌려요. 장애 기록을 비우고 주문 API를 정상 버전(v1.8.1)으로 돌려놔요.
# 시연용 환경에서만 써요. 지운 기록은 되돌릴 수 없어요.
#
# 사용: ./scripts/reset-demo.sh [--yes] [--dry-run] [--records-only | --order-api-only]
#   --yes             확인 질문 없이 실행해요
#   --dry-run         실행하지 않고 할 일만 보여 줘요
#   --records-only    기록만 비워요 (장애 복구 서버에서)
#   --order-api-only  주문 API만 돌려놔요 (운영 서버에서)
# 바꿀 수 있는 값: GOOD_VERSION(기본 v1.8.1), VERSION_FILE(기본 .env), ORDER_API_URL, BACKEND_URL
#
# 초안이에요. 아래가 정해지면 맞춰요.
#   - 버전을 적어 두는 파일. 지금은 .env의 ORDER_API_TAG를 고쳐요
#   - 배포 기록 API(POST /deployments). 아직 없어서 값 이름은 추정이고, 실패해도 멈추지 않아요
#   - 복구 실행기가 기억하는 조치 번호. 실행기가 생기면 함께 비워요
set -euo pipefail
cd "$(dirname "$0")/.."

GOOD_VERSION=${GOOD_VERSION:-v1.8.1}
VERSION_FILE=${VERSION_FILE:-.env}
VERSION_KEY=ORDER_API_TAG
ORDER_IMAGE=${ORDER_IMAGE:-ghcr.io/avg27/demo-order-service}
ORDER_API_URL=${ORDER_API_URL:-http://localhost:8081}
BACKEND_URL=${BACKEND_URL:-http://localhost:8080}
DEMO_ENV=${DEMO_ENV:-demo}
YES=0
DRY_RUN=0
DO_RECORDS=1
DO_ORDER_API=1

die() { echo "$*" >&2; exit 1; }

for arg in "$@"; do
  case $arg in
    --yes) YES=1 ;;
    --dry-run) DRY_RUN=1 ;;
    --records-only) DO_ORDER_API=0 ;;
    --order-api-only) DO_RECORDS=0 ;;
    -h | --help) sed -n '2,15p' "$0"; exit 0 ;;
    *) die "모르는 옵션이에요: $arg" ;;
  esac
done
(( DO_RECORDS || DO_ORDER_API )) || die "--records-only와 --order-api-only는 함께 쓸 수 없어요."

run() {
  if (( DRY_RUN )); then echo "+ $*"; else "$@"; fi
}

# Flyway 기록만 남기고 모든 표를 비워요. 표가 늘어도 이 스크립트를 고치지 않아도 돼요.
reset_records() {
  local sql="DO \$\$ DECLARE r record; BEGIN
    FOR r IN SELECT tablename FROM pg_tables
             WHERE schemaname = 'public' AND tablename <> 'flyway_schema_history' LOOP
      EXECUTE format('TRUNCATE TABLE %I RESTART IDENTITY CASCADE', r.tablename);
    END LOOP; END \$\$;"
  echo "장애 기록을 비워요."
  run docker compose exec -T postgres psql -U recovery -d recovery -v ON_ERROR_STOP=1 -q -c "$sql"
  echo "백엔드를 다시 켜요. 메모리에 남은 일을 비워요."
  run docker compose restart backend
}

set_version() {
  if (( DRY_RUN )); then echo "+ $VERSION_FILE 의 $VERSION_KEY 를 $1 로 바꿔요"; return; fi
  [[ -f $VERSION_FILE ]] || die "$VERSION_FILE 이 없어요."
  if grep -q "^$VERSION_KEY=" "$VERSION_FILE"; then
    sed -i "s|^$VERSION_KEY=.*|$VERSION_KEY=$1|" "$VERSION_FILE"
  else
    printf '%s=%s\n' "$VERSION_KEY" "$1" >> "$VERSION_FILE"
  fi
}

# 쿠폰 없는 주문이 201로 돌아올 때까지 2초마다, 60초까지 기다려요.
wait_for_order() {
  if (( DRY_RUN )); then echo "+ 쿠폰 없는 주문이 201로 돌아올 때까지 기다려요 (60초까지)"; return; fi
  local i code
  for i in $(seq 1 30); do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 -X POST "$ORDER_API_URL/orders" \
      -H 'Content-Type: application/json' -d '{"productId":"P-1","price":10000}') || true
    if [[ $code == 201 ]]; then echo "주문 API가 주문을 받아요 (${i}번째 확인)."; return; fi
    sleep 2
  done
  die "60초 안에 주문 API가 201로 답하지 않았어요. docker compose logs order-api를 확인해 주세요."
}

# 되돌린 버전을 배포 기록에 남겨요. 그래야 다음 장애에서 되돌릴 버전을 고를 수 있어요.
record_deployment() {
  if (( DRY_RUN )); then echo "+ $BACKEND_URL/deployments 에 $GOOD_VERSION 배포를 기록해요"; return; fi
  local token sha body code
  token=$(sed -n 's/^DEPLOY_TOKEN=//p' .env 2> /dev/null | tr -d '\r')
  if [[ -z $token ]]; then echo ".env에 DEPLOY_TOKEN이 없어서 배포 기록은 보내지 않았어요."; return; fi
  sha=$(docker image inspect -f '{{ index .Config.Labels "org.opencontainers.image.revision" }}' \
    "$ORDER_IMAGE:$GOOD_VERSION" 2> /dev/null) || sha=
  body=$(printf '{"environment":"%s","service":"order-api","version":"%s","commitSha":"%s","dbChanged":false,"deployedAt":"%s","source":"deploy_script"}' \
    "$DEMO_ENV" "$GOOD_VERSION" "$sha" "$(date -u +%Y-%m-%dT%H:%M:%SZ)")
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 -X POST "$BACKEND_URL/deployments" \
    -H 'Content-Type: application/json' -H "Authorization: Bearer $token" -d "$body") || true
  if [[ $code == 2* ]]; then
    echo "배포 기록을 남겼어요."
  else
    echo "배포 기록을 남기지 못했어요 (응답 ${code:-없음}). 배포 기록 API가 생기면 값 이름을 맞춰 주세요."
  fi
}

reset_order_api() {
  # 복구 실행기와 같은 규칙이에요. 이미지를 새로 받지 않고 이 서버에 있는 것만 써요.
  if (( ! DRY_RUN )) && ! docker image inspect "$ORDER_IMAGE:$GOOD_VERSION" > /dev/null 2>&1; then
    die "$ORDER_IMAGE:$GOOD_VERSION 이미지가 이 서버에 없어요. demo-order-service의 build-version-images.sh로 먼저 만들어 주세요."
  fi
  echo "주문 API를 $GOOD_VERSION 으로 돌려놔요."
  set_version "$GOOD_VERSION"
  run docker compose up -d --no-deps --pull never order-api
  wait_for_order
  record_deployment
}

if (( DO_RECORDS && ! YES && ! DRY_RUN )); then
  read -r -p "장애 기록을 모두 지워요. 되돌릴 수 없어요. 계속할까요? [y/N] " answer
  [[ $answer == [yY] ]] || die "그만뒀어요. 바꾼 것은 없어요."
fi

# 기록을 먼저 비워요. 그래야 되돌린 버전의 배포 기록이 남아요.
if (( DO_RECORDS )); then reset_records; fi
if (( DO_ORDER_API )); then reset_order_api; fi
echo "처음 상태로 되돌렸어요."
