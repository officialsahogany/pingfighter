# F2 비전투 탑 표면 상단 띠 후보 — 2026-09-13

F2-1~F2-6 구현 후보. 착지는 관제탑이며 본 트리 편집·통합·푸시는 수행하지 않았다.

- 기준 커밋: `6319e5893aa064fa09ae70b6eb8eb46113403054`
- 격리 브랜치: `codex/f2-noncombat-top-bar-20260913`
- 격리 워크트리: `E:/codex_tmp/bosspong_f1_node_modal_20260913`
- 사용자 지시로 기존 F1 트리/캐시를 재사용했다. 원래 F1 브랜치는 보존했다.
- 상태: 검증 후 커밋하여 `review_pending` 인계. 최종 SHA는 인계 응답 및 브랜치 tip으로 확인한다.
- 원본 로그/원해상도 PNG: `E:/codex_tmp/f2_noncombat_audit_20260913`
- 캐시 선언 6 GiB, 저장 여유 80 GiB 정책 유지. 기존 materialized LFS 자산 406개를 스테이징하지 않았다.
  필요한 자산 51개를 해당 HEAD LFS 바이트로 추가 materialize하고 source/sidecar 해시가 맞는 임포트만
  task-local cache에 시딩했다. 자산 457개와 캐시는 커밋 범위에서 제외했다.
  본 트리 에디터/게임 종료, headless import, 본 트리의 미커밋 코드 반입은 없었다.

## 구현과 소유권

| 항목 | 결과 |
| --- | --- |
| F2-1 | active Tower flow + 전투 불씨 투영 null이면 시작된 런의 current/max 사용. 전투/전투 지도는 전투 투영 우선. 런 보스 숫자 -1, 우측 불씨 0. |
| F2-2 | `should_defer_top_bar`를 early band/currency/tooltip와 후행 pass가 공유. 보상·overlay·transition·route·기존 NODE_MODAL에서 surface 뒤, fade 앞에 한 번 제출. 닫히는 지도도 포함. |
| F2-3 | 현재 프레임의 크롬/무혼 사각을 early 단계에서 준비해 첫 진입·리사이즈의 이전 프레임 좌표를 피한다. 제목 실제 상단이 board bottom + 12×scale 아래에 오도록 center anchor를 보정한다. 잔액 행 모델은 유지하고 그리기만 생략한다. |
| 구매 흡수 | 일반 구매 목적지를 현재 `muhon_rect` 중앙으로 연결. 흡수 카드/효과는 후행 띠 위·fade 아래에서 같은 프레임 모델로 한 번 그린다. 기존 초식/무공 슬롯 목적지는 보존. 지도 preview/외부 보상 모달에서는 후행 flight 억제. reset 시 모델 해제. |
| F2-4 | 기존 M 라우터 진입점을 재사용. ROUTE_AIM의 화면 좌표 힌트 클릭은 플레이필드 좌표 변환 전에 라우팅. 비활성 아이콘/키캡 alpha 0.45, hover/press 및 hit rectangle 없음. |
| F2-5 | 자매 production-path smoke, 두 역방향 주입, Vulkan 두 해상도/네 표면, 구매 3프레임, 퍽 선택 별도 이미지. |
| F2-6 | ownership ledger F1 항목과 run projection/renderer 계약 갱신, CI/pre-push focused 목록에 동일 smoke 등록. |

지시문의 F2-2 목록에는 ROUTE_AIM이 없지만 F2-5는 네 표면 모두 pillar=0을 요구한다.
후자의 씰을 만족하도록 ROUTE_AIM도 같은 후행 제출을 사용했다.

이 기준 커밋에서 보상 화면의 실제 커밋된 소유자는
`runtime_perk_overlay_renderer.gd:draw_tower_reward_pick`이다.
지시문에 적힌 분리 파일 `runtime_perk_reward_screen_renderer.gd`는 본 트리의 미커밋 WIP였으므로 가져오지 않았다.
관제탑이 후속 분리 변경 위에 착지할 경우 제목/잔액/후행 흡수 hunk를 해당 소유자로 옮겨야 한다.

`normal_renderer.draw`는 레거시 진입점이다. 런 투영은 별도 `draw_ember_values`로 기존 숫자 몸체를 공유한다.
클래스 전체 호출이 0이라는 주장이 아니며, 레거시 진입 0과 c07 창 좌표·빈 보스·레거시 크롬 생략을 검증했다.
지도 좌상단 제목의 힌트 겹침은 실제 캡처에서 확인해 두 제목 줄만 띠 아래로 옮겼다.
지도 카메라·경로 좌표·우측 닫기 조작의 위치는 바꾸지 않았다.

## 프레임/입력 씰

`battle_scene_drawer.draw` 전체 호출을 통해 stage pillar, reward renderer, 실제 flow의 지도/경로,
후행 band, fade 순서를 계측한다. 직접 helper만 호출한 결과가 아니다.
실제 그래프 생성 성공 및 노드 25개 초과도 확인한다.

env 미설정 4×3프레임 + `PILLAR_HUD_RETAINED_ENABLE=1` inline 4×3프레임 = **24개 표면 샘플**.
각 프레임에 `draw.scene.top_bar_over_surface` sample도 정확히 1개다.

| 표면 | 모드별 샘플 | pillar | late / total | top_bar_commands | legacy draw | gold fallback | player / boss |
| --- | ---: | ---: | --- | ---: | ---: | ---: | --- |
| A 보상 | 3 + 3 | 0 | 1 / 1 | 6 | 1 (전투 숫자 경로) | 0 | 4 / 3 |
| B 전투 MAP_OVERLAY | 3 + 3 | 0 | 1 / 1 | 6 | 1 (전투 숫자 경로) | 0 | 4 / 3 |
| B reset 뒤 MAP_TRANSITION | 3 + 3 | 0 | 1 / 1 | 6 | 0 | 0 | 4 / -1 |
| C ROUTE_AIM | 3 + 3 | 0 | 1 / 1 | 6 | 0 | 0 | 4 / -1 |

대표 터미널 라인(로그 자동 줄바꿈만 연결):

```text
NONCOMBAT_SURFACE_GREEN leg=default_unset surface=reward samples=3 pillar=0 late=1 commands=6 normal=1 gold_fallback=0 player=4 boss=3
NONCOMBAT_SURFACE_GREEN leg=default_unset surface=overlay samples=3 pillar=0 late=1 commands=6 normal=1 gold_fallback=0 player=4 boss=3
NONCOMBAT_SURFACE_GREEN leg=default_unset surface=transition samples=3 pillar=0 late=1 commands=6 normal=0 gold_fallback=0 player=4 boss=-1
NONCOMBAT_SURFACE_GREEN leg=default_unset surface=route samples=3 pillar=0 late=1 commands=6 normal=0 gold_fallback=0 player=4 boss=-1
```

같은 네 줄이 retained_inline에서도 GREEN이다.
M keyboard로 보상 read-only preview 열기, ROUTE_AIM 힌트 press/release 열기,
지도 M 닫기와 closing 프레임의 late=1/비활성 힌트, ROUTE_AIM TAB 소비 후 phase 유지도 확인했다.
보상 위 별도 모달이 입력을 소유하면 보상 M 라우터가 거절하며 힌트 hit rectangle도 없어진다.

| 화면 | M 키 및 힌트 | TAB 키 및 힌트 |
| --- | --- | --- |
| 승리 보상 | 기존 `handle_read_only_preview_shortcut → open_read_only_map_preview`, 활성. 외부 보상 모달이 열리면 비활성. | 보상 입력이 소비, 정보창을 열지 않으므로 비활성. |
| MAP_OVERLAY | 기존 flow의 M/ESC 닫기 유지. 힌트는 비활성 선택. | flow 소유, 비활성. |
| MAP_TRANSITION | 기존 flow 키 처리 유지. 힌트는 비활성 선택. | flow 소유, 비활성. |
| ROUTE_AIM | 기존 `handle_open_shortcut → open_map_overlay`, 가능할 때만 활성. 힌트 클릭도 동일 진입점. | flow가 소비, 정보창을 열지 않으므로 비활성. |

## 역방향

격리 트리의 정확한 hunk만 일시 변경하고 원복했다. reset/checkout/stash를 사용하지 않았다.

| 주입 | 래퍼 exit | 검출 |
| --- | ---: | --- |
| 런 투영 gate를 NODE_MODAL로 축소 | 1 | ROUTE_AIM 및 transition 크롬 명령 0, legacy/fallback 재등장. `red-run-gate.log` |
| reward hide 복구 | 1 | A late/total 0, 크롬 명령 0. `red-reward-hide.log` |

```text
NONCOMBAT_SURFACE_RED leg=default_unset surface=route samples=3 pillar=0 late=1 commands=0 normal=1 gold_fallback=1 player=0 boss=0
NONCOMBAT_SURFACE_RED leg=default_unset surface=reward samples=3 pillar=0 late=0 commands=0 normal=0 gold_fallback=0 player=0 boss=0
```

양쪽 환경에서 검출했다. 원복 후 F2 smoke와 F1/hint 회귀 smoke가 GREEN이다.

## Vulkan 픽셀

실제 windowed Vulkan / Godot 4.6.2 / RTX 5070 / Forward Mobile.
1920×1080, 2560×1440 SubViewport에 실제 production draw를 호출하고 원해상도 픽셀을 읽었다.
각 표면에서 후행 band를 제거한 대조 캡처와 RGB 차이 >16인 상단 픽셀을 계산한다.
보상 제목은 별도 no-title 대조의 실제 bbox로 계산한다. 판정은 축소 전 픽셀 기준이다.

| 캡처 | band pixels (>1,500) | 제목 pixel gap (≥0) | 축소 증거 |
| --- | ---: | ---: | --- |
| 1920x1080_reward | 56,710 | 15 | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/1920x1080_reward_hud.png) |
| 1920x1080_overlay | 58,721 | — | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/1920x1080_overlay_hud.png) |
| 1920x1080_transition | 59,915 | — | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/1920x1080_transition_hud.png) |
| 1920x1080_route | 58,796 | — | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/1920x1080_route_hud.png) |
| 2560x1440_reward | 101,806 | 103 | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/2560x1440_reward_hud.png) |
| 2560x1440_overlay | 104,374 | — | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/2560x1440_overlay_hud.png) |
| 2560x1440_transition | 106,472 | — | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/2560x1440_transition_hud.png) |
| 2560x1440_route | 104,660 | — | [50% PNG](qa_evidence/ember_top_bar_noncombat_20260913/2560x1440_route_hud.png) |

[pixel_metrics.json](qa_evidence/ember_top_bar_noncombat_20260913/pixel_metrics.json)과
[capture_receipts.json](qa_evidence/ember_top_bar_noncombat_20260913/capture_receipts.json)에
모든 프레임 순서·bbox·호출 수가 있다. 저장 PNG는 모두 50% 크기다.
지도 본문 유색 픽셀도 100,000 초과를 요구해 빈 지도 캡처를 통과시키지 않는다.
초기 그래프 없는 캡처는 폐기 판정했으며 최종 증거는 실제 그래프를 생성한
`visual_5336_20260913013111088/raw`만 사용했다.

### 구매 1회, 3프레임

실제 `tower_reward_pick_state._purchase`로 무혼 **56 → 54**(한 번 차감).
도착점 **(430.5784, 35.5387)**, 무혼 bbox **(391.1091, 15.6056, 78.9387, 39.8662)** 내부.
도착 ROI의 변화 픽셀은 **1,914**다. 카드는 띠 위에서 보인다.

| 진행률 | 캡처 |
| --- | --- |
| 0.05 | [출발](qa_evidence/ember_top_bar_noncombat_20260913/purchase_05.png) |
| 0.55 | [비행](qa_evidence/ember_top_bar_noncombat_20260913/purchase_55.png) |
| 0.98 | [상단 무혼 도착](qa_evidence/ember_top_bar_noncombat_20260913/purchase_98.png) |

퍽 선택의 띠 숨김은 유지했다.
[범위 밖 퍽 선택 화면](qa_evidence/ember_top_bar_noncombat_20260913/perk_choice_out_of_scope.png).

## 표준 게이트와 한계

검증별 exit/terminal 및 로그 해시는 같은 증거 폴더의 `validation_results.json`으로 확정한다.

- 관련 회귀 smoke 5개: `smoke-final.log`, PASS=5 FAIL=0 TOTAL=5, exit 0.
- 외부 보상 모달/닫기 경계까지 추가한 최종 F2 smoke: `smoke-boundary-verified.log`.
- touched warning scan: GDScript 19개, 경고 0개.
- headless load: graceful application shutdown marker와 래퍼 통과 확인.
- Vulkan wrapper 및 픽셀 분석: exit 0, `surfaces=8 purchase_frames=3`.
- CI/pre-push focused 목록 동일 등록, immutable candidate tree inventory exit 0:
  tests=512, missing=5, allowed=5, new=0, stale=0, errors=0. 기존 허용 debt 5개는 유지했다.
- `verify_agent_harness`: `agent harness verification: ok`, 64-file skill mirror 일치.
- scoped/index `git diff --check`.

추가 실행한 `tower_reward_pick_smoke`는 **기준선 RED**다.
F2의 모든 runtime hunk를 원복해 `git diff -- godot/scripts`가 비어 있는 기준선에서도
후보와 같은 오류 문자열 **5개**가 발생했다(양쪽 래퍼 exit 1).

1. Treasure Map Lv.1 무혼 2 차감 실패
2. Lv.1 Fusion modal 열기 실패
3. Lv.2 Fusion modal 열기 실패
4. Lv.3 Fusion modal 열기 실패
5. 같은 화면 refreshed Fusion 무혼 2 차감 실패

원본은 `f2-focus-6.log`(PASS=5 FAIL=1)와 `reward-baseline.log`(PASS=0 FAIL=1).
이 경제/융합 오류를 F2 회귀 또는 GREEN으로 보고하지 않으며 범위 밖 수정도 하지 않았다.

QA fixture에서 관련 없는 Dalji boss HUD 모듈을 제공하지 않아
`prewarmed module unavailable` 경고 1종이 남는다. 최종 touched warning scan의 GDScript 경고와 구분한다.
fixture는 보상 2장과 고정 런/그래프를 사용하며 아이콘은 fixture의 fallback이다.
이 증거는 production draw/실제 Vulkan 픽셀 증거이고 수동 전체 런 플레이 또는 성능 수용 증거는 아니다.
전체 nightly smoke와 uncontended 성능 측정은 미실행이다.
760×750 띠 부재, 퍽 선택 띠 정책, NPC 모달 제목/상점 헤더 겹침은 지시문의 범위 밖으로 유지했다.

본 트리 HEAD는 작업 중 `57f45e2a142e135516d6e9f7ad88cc1e81a57f4f`로 이동했다.
후보의 기준선은 시작 시점 SHA를 유지했으며 그 후 본 트리 변경을 통합하지 않았다.
