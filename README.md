# infra

프로젝트 전체를 `docker compose` 한 번으로 띄워요. 각 서비스는 저장소별 CI가 GHCR에 올린 이미지를 가져와요.

## 빠른 시작

```bash
# 저장소들을 같은 폴더에 나란히 받아 두세요 (avg27/backend, avg27/frontend ...)
cp .env.example .env     # 빈 값 4개 채우기 (openssl rand -hex 16)
(cd ../frontend && npm install && npm run build)   # 플러그인 빌드
docker compose up -d

# 이미지를 받지 않고 옆 폴더 소스로 빌드하려면
docker compose -f docker-compose.yml -f docker-compose.build.yml up -d --build
```

| 서비스 | 주소 |
|---|---|
| Grafana | http://localhost:3000 |
| 백엔드 | http://localhost:8080 |
| 데모 주문 API | http://localhost:8081 |
| n8n | http://localhost:5678 |
| Prometheus | http://localhost:9090 |

- 모든 포트는 `127.0.0.1`에만 열려요.
- 테스트 경보 보내기: `./scripts/fire-test-alert.sh`

## 장애 감지 흐름 확인하기

1. `demo-order-service`에서 `./scripts/inject-bug.sh`로 장애 버전(v1.8.2)을 만들고, 위의 소스 빌드 명령으로 띄워요.
2. 쿠폰 없는 주문을 30초 정도 반복해서 보내요. HTTP 500이 나와요.
   ```bash
   for i in $(seq 1 30); do curl -s -o /dev/null -X POST localhost:8081/orders \
     -H 'Content-Type: application/json' -d '{"productId":"P-1","price":10000}'; sleep 1; done
   ```
3. Grafana 경보 `OrderErrorRate`가 백엔드로 전달되고, Grafana의 **More apps → Incident Recovery**에 장애가 나타나요.
4. `demo-order-service`를 `main`으로 되돌려 다시 빌드하면 1~2분 뒤 경보가 해제돼요.

## 남은 일

- [ ] 주문 API 로그를 Loki로 보내기 (Alloy 또는 OpenTelemetry Collector)
- [ ] 이미지 태그를 digest로 고정
