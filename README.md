# infra

프로젝트 전체를 `docker compose` 한 번으로 띄워요. 각 서비스는 저장소별 CI가 GHCR에 올린 이미지를 가져와요.

## 빠른 시작

```bash
# 저장소들을 같은 폴더에 나란히 받아 두세요 (avg27/backend, avg27/grafana-plugin ...)
cp .env.example .env     # 비밀번호 3개 채우기
docker compose up -d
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

## 남은 일

- [ ] 주문 API 로그를 Loki로 보내기 (Alloy 또는 OpenTelemetry Collector)
- [ ] Grafana 알림 규칙과 웹훅 연락처 프로비저닝
- [ ] 이미지 태그를 digest로 고정
