# 지시문 배치 J1 — 배포 빌드 파싱 게이트: 에디터에서 통과하고 Release 에서 깨지는 코드를 나이틀리가 잡게 하라

발행 2026-09-08 (관제탑 Claude). 대상 Codex(새 세션, XHIGH). 계기 = 로딩 배치 I-2 측정 중 발견: 기준 `c78c0ccf4` 의 실제 Godot 4.6.2 Windows Release 빌드가
**세 호스트의 bare `free()` 를 파싱하지 못해 컴파일에 실패**했다(`common_starpoint_visual_host.gd:282`, `dash_token_boost_fx_host.gd:103`,
`commando_firearm_hud_rainbow_fx_host.gd:146`). 에디터·헤드리스·경고 스캔·스모크·CI 전부 GREEN 이었다. 즉 **지금까지 어떤 게이트도 배포 가능 여부를 보지 않았다.**
3줄 수리(`call("free")`)는 관제탑이 착지한다. 이 지시문은 재발 방지 게이트를 만드는 것이다.

## 0. 사실

- I-2 실측(각 3레그, 순서 무작위, 9레그 유효): 확정→워밍업 중앙값 에디터 17,115.9ms / Release OFF 10,308.8ms / Release ON 10,201.2ms.
  Release 대 에디터 −40.4%, 토큰 ON 대 OFF −1.04%(편차 이하, 개선 아님).
- 템플릿은 이 기계에 있다. CI(GitHub Actions)에는 없다. 나이틀리는 로컬에서 돈다.

## 1. 요구

### J1-1 — 나이틀리 배포 파싱 게이트 (차단급)

`run_nightly_smoke.ps1` 에 STAGE=export 를 추가하라. 스냅샷 트리에서 Release 프리셋으로 실제 export 를 수행하고, 산출 EXE/PCK 로 헤드리스 부팅까지 해서
스크립트 파싱 오류 0 을 확인한다. 실패 시 나이틀리 FAIL 로 승격하고 실패 스크립트 경로·행을 `LAST_RESULT.txt` 와 로그에 남긴다.
시간 예산: export + 부팅 5분 이내. 초과하면 별 스테이지로 분리하고 사유 기록. 템플릿 부재 시 SKIP 이 아니라 명시적 BLOCKED 로 기록하라.

### J1-2 — 값싼 정적 씰 (HIGH)

CI 에서도 도는 스모크로 **Release 파서가 거부하는 알려진 패턴**을 금지하라. 최소 `^\s*free\(\)\s*$`(bare `free()`), 그리고 J1-1 이 새로 찾아내는 패턴을 추가할 수 있는 목록 구조.
현재 HEAD 에 그 패턴이 0건임을 단언하고, 역픽스처(패턴 1건 주입)로 RED 를 확인한다. CI/pre-push 락스텝 등재.
⚠️`call("free")` 를 강제하지 마라 — 금지 대상은 bare 형태이고 `queue_free()`·`obj.free()`·`call("free")` 는 모두 허용이다.

### J1-3 — 소급 감사 (HIGH)

Release 전용 파싱·해석 차이를 한 번 훑어라. 최소: bare 내장 함수 호출(`free`, `notification` 등 Object 메서드), `@tool` 스크립트, `assert()` 제거 시 부작용,
`OS.is_debug_build()` 분기, `print_debug`/`breakpoint`, 조건부 컴파일 가정. 발견 항목은 J1-2 목록에 추가하거나 별건으로 보고.

### J1-4 — 배포 로딩 기준선 기록 (MEDIUM)

Release OFF 중앙값 10.3초를 **플레이어 기준 로딩 기준선**으로 문서화하라(`docs/loading_budget_i_results.md` 또는 후속 문서). 에디터 17.1초는 개발 환경 비용으로 별기.
바이너리 토큰은 이득 없음으로 닫고 재시도 금지 사유를 남겨라.

## 2. 하지 말 것

`project.godot` 의 export 프리셋을 생산 기본값으로 바꾸지 마라(측정용 프리셋은 별 파일). 레인 토큰 프로토콜 준수, 03:00~나이틀리 종료 사이 측정 금지.
본 트리 편집·통합·푸시 금지, 격리 브랜치 커밋, 착지는 관제탑.

## 3. 회신

J1-1 스테이지 로그 라인과 실패 시 출력 예시, J1-2 씰 정·역 라인, J1-3 감사표, J1-4 문서 diff. 확정/유예/차단/미검증.
