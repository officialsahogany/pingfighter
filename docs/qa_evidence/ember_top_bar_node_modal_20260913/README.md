# F1-1~F1-3 NODE_MODAL 상단 띠 가시성 후보

기준선 `04a4b60ccd273dc2fda59c214b9e4a16ed371e47`. 격리 브랜치
`codex/f1-node-modal-visibility-20260913`, 워크트리
`E:/codex_tmp/bosspong_f1_node_modal_20260913`. 본 트리 편집·통합·푸시 없이
관제탑 검토용 후보로 제출한다. 지시문은
[F1 가시성 지시문](../../top_bar_node_modal_visibility_directive_2026_09_13.md).

## 구현

- `godot/scripts/core/battle_scene_drawer.gd:124` 후행 패스 호출, `:126` 툴팁,
  `:129` 전환 페이드. 구현 진입점은 `:928`이다. 활성 탑의 NODE_MODAL만 통과하며
  모달 페이드 0/0.5/1에서 모두 그린다. MAP_OVERLAY·MAP_TRANSITION·ROUTE_AIM은 제외한다.
- `stage1_pillar_hud_scene_drawer.gd:193`의 조기 띠 및 `:230`의 조기 통화 패스를
  생략한다. 현재 스테이지가 소유한 공통 `hud_scene_drawer.draw_top_bar`에서 기존
  통화 준비·미니판·inside 통화 지오메트리를 사용한다.
- `scoreboard_renderer.gd:56`의 `draw_top_mini_immediate`는 기존 본체와 툴팁
  영수증 발행을 공유하며, 부착된/부착 대기 중 리테인드 자식을 숨긴다.
  툴팁 인라인 정책, 런 불씨 투영, 보스 공백, 정화, 입력 라우터는 변경하지 않았다.
- CI/pre-push focused 목록에 새 스모크를 함께 추가했다. 이전 스모크는 리테인드
  투영/재발행 계약만 검증한다고 명시했다. 소유권 원장과 비용 핸드오프 링크를 갱신했다.

## 기능 및 역방향 증거

`smoke.log`: wrapper exit **0**, `Smoke summary: PASS=4 FAIL=0 TOTAL=4`.
새 스모크는 **85 checks**, 이전 NODE_MODAL 스모크는 **66 checks**, 통화 툴팁은
**99 checks**, 기존 top-mini retained-host 스모크도 통과했다.

```text
NODE_MODAL_OVER_SURFACE_GREEN leg=default_unset pillar=0 late=1 samples=1 commands=6
NODE_MODAL_OVER_SURFACE_GREEN leg=retained_inline pillar=0 late=1 samples=1 commands=6
NODE_MODAL_OVER_SURFACE_GREEN leg=retained_no_host pillar=0 late=1 samples=1 commands=6
NODE_MODAL_COUNTERPROOF_RED missing_late leg=default_unset late_commands=0
NODE_MODAL_COUNTERPROOF_RED duplicate_early leg=default_unset band_calls=2 samples=2
```

`reverse_missing.log`, `reverse_duplicate.log`은 엔진/래퍼 각각 **exit 1**인 의도적 RED다.
리테인드+호스트 없음의 조기 패스 복원에서는 제출 샘플이 2이고, 조기 리테인드 명령은
후행 즉시 패스가 숨기므로 실제 본체 실행은 1이다. 기본/인라인 레그는 본체도 2회다.

모든 레그의 gold/muhon/ember_player 툴팁: **early=0, calls=1, panels=1**.
`last_top_bar_tooltip_draw_count`는 기존 구현상 판 호출 수가 아니라 내부 드로우 명령
수이며 각각 **25/25/22**다. 카운터 의미를 바꾸지 않고 호출/판 횟수를 별도로 씰했다.
760×750 inside·1080p 명판 통화 각 1회, 보상/퍽 선택 및 외부 숨김 때 띠·통화·툴팁 0회,
다시 표시할 때 1회도 검증했다.

## Vulkan 픽셀 증거

`visual.log`: 엔진/래퍼 **exit 0**, `ember_top_bar_node_modal_visual_qa: ok captures=20`.
생산 `battle_scene_drawer.draw` 전체와 실제 필러 패스/flow/모달을 사용한다.
환경변수는 **미설정**이며, 리테인드 자식의 z-order에 의존하지 않는다.
`capture_receipts.json`은 각 프레임의 생산 perf 라벨 순서와 띠 1회 영수증을 보존한다.
`pixel_metrics.json`은 원본 HUD on/off/title/tooltip PNG에서 분석했다.
분석기 **exit 0**, `NODE_MODAL_PIXEL_QA PASS cases=20`; 기존 band 임계 **>1,500** 유지.

| 해상도 | 모닥불 | 상점 | 수련장 | 수호의 샘터 | 타락승 |
|---|---:|---:|---:|---:|---:|
| 1920×1080 | 58,500 | 56,485 | 58,286 | 58,316 | 58,437 |
| 760×750 | 23,336 | 23,005 | 23,120 | 23,327 | 23,298 |
| 2560×1440 | 103,728 | 100,240 | 103,417 | 103,446 | 103,610 |
| 3440×1440 | 103,728 | 66,126 | 103,333 | 103,657 | 103,588 |

1080p 모닥불/상점/샘터는 관제탑 기준 **58,500/56,485/58,316**과 일치한다.
툴팁도 모달 위 픽셀 **36,149~91,536**으로 20건 전부 통과했다.
정화 4→6의 띠 변화는 해상도 순서대로 **961/430/1,731/1,731 pixels**다.
1080p/760×750 접촉 시트와 1080p 상점 툴팁 전체 캡처를 직접 확인했다.

## 게이트와 제한

- 수정 GDScript 8개 경고 스캔 exit 0, 경고 없음. 이후 계수/숨김 검증을 추가한
  픽스처와 스모크 2개도 재스캔 exit 0, 경고 없음.
- `git diff --check` exit 0. 에이전트 하네스 검증 exit 0.
- 불변 staged tree의 focused inventory exit 0: CI/pre-push **505 tests** 일치,
  **new=0, stale=0, errors=0**. 기존 명시 허용 누락 5개는 그대로다 (`inventory.log`).
- 전체 headless load exit **0**: `graceful headless shutdown complete` 및
  `Godot headless load check passed.` (`headless_load.log`). 심각 오류/누수 없음.
- 실행은 저장소의 `-AllowDuringPlay` 선언, BelowNormal 검증, 고유 로그 및 `finally`
  우선순위 복구 래퍼를 사용했다. 편집기를 닫거나 headless import를 실행하지 않았다.
- 신규 캐시 예산 6 GiB, 잔여 80 GiB 보존 사전 검사 통과. 검증 준비는 HEAD LFS 원본과
  source/.import 해시가 일치하는 캐시만 격리 트리에 복사했다. `materialization_audit.json`
  의 404개 원본은 HEAD와 동일하다. 캐시/실물화 원본 변경 표시는 커밋 대상에서 제외한다.
- 초기 실패 로그는 격리 트리 `godot/.godot/f1_*first.log`, `f1_load_second.log`에 보존한다.
  초기 PNG/폰트/음성 캐시 누락을 해시 일치 자료로 준비한 뒤 재검증했다.
- 기존 제목 겹침(최대 291 pixels)과 상점 재화 중복은 범위 밖으로 유지했다.
  ROUTE_AIM 정책, 지도 위 띠 표시, F2~F5 성능 봉인, GRT 신규 등재, 본 트리 착지는 하지 않았다.
  본 증거는 기능·가시성 검증이며 무간섭 실플레이 성능 수락을 주장하지 않는다.
