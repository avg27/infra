#!/usr/bin/env bash
# 주문 API에 주문을 계속 보내요. 쿠폰 없는 주문과 쿠폰 있는 주문을 번갈아 보내요.
# 시연하는 동안 켜 두면 오류율 경보와 복구 판정에 필요한 요청이 생겨요.
#
# 사용: ./scripts/send-orders.sh [-r 초당 건수] [-d 보낼 시간(초)] [-m 섞는 방법] [-u 주문 API 주소]
#   -r  초당 건수. 기본 2
#   -d  보낼 시간(초). 기본 0이고, 0이면 Ctrl-C로 멈출 때까지 보내요
#   -m  mixed(번갈아, 기본), no-coupon(쿠폰 없는 주문만), coupon(쿠폰 있는 주문만)
#   -u  주문 API 주소. 기본은 ORDER_API_URL 값이고, 없으면 http://localhost:8081
set -euo pipefail

RATE=2
DURATION=0
MODE=mixed
URL=${ORDER_API_URL:-http://localhost:8081}

die() { echo "$*" >&2; exit 2; }

while getopts 'r:d:m:u:h' opt; do
  case $opt in
    r) RATE=$OPTARG ;;
    d) DURATION=$OPTARG ;;
    m) MODE=$OPTARG ;;
    u) URL=$OPTARG ;;
    h) sed -n '2,9p' "$0"; exit 0 ;;
    *) die "사용법은 -h로 볼 수 있어요." ;;
  esac
done

[[ $DURATION =~ ^[0-9]+$ ]] || die "-d에는 0 이상의 정수를 넣어 주세요: $DURATION"
[[ $MODE == mixed || $MODE == no-coupon || $MODE == coupon ]] || die "-m에는 mixed, no-coupon, coupon 중 하나를 넣어 주세요: $MODE"
INTERVAL_MS=$(awk -v r="$RATE" 'BEGIN { if (r + 0 <= 0) exit 1; printf "%d", 1000 / r }') ||
  die "-r에는 0보다 큰 수를 넣어 주세요: $RATE"
(( INTERVAL_MS >= 1 )) || die "-r이 너무 커요. 1000 이하로 넣어 주세요: $RATE"

NO_COUPON='{"productId":"P-1","price":10000}'
WITH_COUPON='{"productId":"P-1","price":10000,"coupon":{"code":"C1000","discount":1000}}'

RESULTS=$(mktemp)
trap 'rm -f "$RESULTS"' EXIT
stop=0
trap 'stop=1' INT TERM

# 주문 한 건을 보내고 응답 코드를 적어요. 2초 안에 답이 없으면 000으로 적어요.
send() {
  local code
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 -X POST "$URL/orders" \
    -H 'Content-Type: application/json' -d "$1") || true
  echo "${code:-000}" >> "$RESULTS"
}

summary() {
  awk '
    { n++ }
    $1 == 201 { ok++ }
    $1 ~ /^5/ { err++ }
    $1 == "000" { none++ }
    END {
      printf "응답 %d건 · 성공(201) %d건 · 서버 오류(5xx) %d건 · 응답 없음 %d건 · 그 밖 %d건",
        n, ok, err, none, n - ok - err - none
      if (n > 0) printf " · 5xx 비율 %.1f%%", err * 100 / n
      print ""
    }' "$RESULTS"
}

# 시작부터 지난 시간(밀리초)을 ELAPSED_MS에 넣어요. bash 5보다 낮으면 초 단위로만 알아요.
START_US=${EPOCHREALTIME:-}
START_US=${START_US/[.,]/}
elapsed_ms() {
  local t=${EPOCHREALTIME:-}
  if [[ -n $START_US && -n $t ]]; then
    t=${t/[.,]/}
    ELAPSED_MS=$(( (t - START_US) / 1000 ))
  else
    ELAPSED_MS=$(( SECONDS * 1000 ))
  fi
}

echo "$URL/orders 에 1초에 ${RATE}건씩 보내요 ($MODE). 멈추려면 Ctrl-C를 눌러요."
sent=0
last_report=$SECONDS

while (( ! stop )); do
  elapsed_ms
  if (( DURATION > 0 && ELAPSED_MS >= DURATION * 1000 )); then break; fi

  case $MODE in
    mixed) if (( sent % 2 == 0 )); then body=$NO_COUPON; else body=$WITH_COUPON; fi ;;
    no-coupon) body=$NO_COUPON ;;
    coupon) body=$WITH_COUPON ;;
  esac
  send "$body" &
  sent=$(( sent + 1 ))

  if (( SECONDS - last_report >= 10 )); then
    printf '[%s] ' "$(date +%H:%M:%S)"; summary
    last_report=$SECONDS
  fi

  # 보낸 건수에 맞춰 다음 보낼 시각까지만 쉬어요. 오래 켜 둬도 초당 건수가 밀리지 않아요.
  elapsed_ms
  if [[ -n $START_US ]]; then
    wait_ms=$(( sent * INTERVAL_MS - ELAPSED_MS ))
  else
    wait_ms=$INTERVAL_MS
  fi
  if (( wait_ms > 0 )); then
    printf -v pause '%d.%03d' $(( wait_ms / 1000 )) $(( wait_ms % 1000 ))
    sleep "$pause" || true
  fi
done

wait
echo
echo "멈췄어요. 보낸 주문은 ${sent}건이에요."
summary
