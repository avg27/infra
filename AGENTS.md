# infra 작업 지침

## 공통 문서

이 저장소는 "AI 장애 분석과 복구 자동화" 프로젝트의 일부다. 전체 서비스를 docker compose로 함께 실행하는 저장소다.

작업 전에 공통 지침 `../docs/AGENTS.md`를 먼저 읽고, 거기서 안내하는 문서 중 지금 작업에 필요한 것만 연다.
`docs` 저장소가 옆 폴더에 없으면 [avg27/docs](https://github.com/avg27/docs/blob/main/AGENTS.md)에서 읽는다. 읽지 못했다면 내용을 추측하지 말고 그 사실을 알린다.

이 저장소에서 자주 보는 문서:

- 시스템 구성: `../docs/architecture/overview.md` ([링크](https://github.com/avg27/docs/blob/main/architecture/overview.md))
- 서비스별 책임: `../docs/architecture/boundaries.md` ([링크](https://github.com/avg27/docs/blob/main/architecture/boundaries.md))
- 장애 재현 절차: `../docs/verification/scenarios.md` ([링크](https://github.com/avg27/docs/blob/main/verification/scenarios.md))
- 규칙별 검사 위치: `../docs/verification/enforcement.md` ([링크](https://github.com/avg27/docs/blob/main/verification/enforcement.md))

## 지킬 것

- 포트는 `127.0.0.1`에만 연다.
- 요구사항 내용은 여기에 옮겨 적지 않는다. 원본은 `docs` 저장소에만 둔다.
- 비밀값과 `.env`는 커밋하지 않는다.

## 확인 명령

```bash
docker compose config -q   # .env가 필요하다
```

실행한 검사와 결과를 보고하고, 실행하지 못한 검사는 이유를 적는다.
