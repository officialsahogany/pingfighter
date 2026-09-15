# PW-5 — 노드 경로 선택(ROUTE_AIM) 풀블리드: 전투와 같은 개방 전장으로 (Codex 지시문, 2026-09-15)

기준선: 본 트리 `31aabadac` 이후 최신 HEAD(PW-1~4 + 인트로 HUD 이중표시 수리 포함).
**격리 워크트리·격리 브랜치 `codex/stage1-route-aim-full-bleed-20260915` 에서 작업하고 커밋해 SHA 를 보고하라.
본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** `C:/codex_gate_trees` 아래 `git status --porcelain` 이 0 이고 잠기지 않은 기존 트리 재사용, 새 완전시딩 금지.
보고서: `docs/stage1_route_aim_full_bleed_pw5_report_2026_09_15.md`.

## 0. 사용자 결정 (2026-09-15, 실플레이 스크린샷)

"노드 경로 선택 공 발사일 때도 동일하게 지금처럼 개방된 버전으로." 현재 ROUTE_AIM 은 PW-2 A6 대로 760 으로 강등돼 금테 사각 전장·필러 HUD·하단 아이템 트레이가 다시 나온다. 전투와 같은 1334 풀블리드(여백 0·테두리 없음·HUD 전장 좌표·세로 슬롯)로 맞춘다.

### 관제탑 가정 (착지 전 확인)

- **A1 폭 규칙:** `sync_frame` 의 ROUTE_AIM 을 "760 강등"에서 **`width_for_stage(current_stage)`** 로. 즉 스테이지1 층의 경로 선택은 1334, 다른 층은 그 층 폭(지금은 760). NODE_MODAL·MAP_TRANSITION 뒤 노드 배경·RUN_SETTLEMENT·ENDING 은 760 유지(760 아트). **스냅 지점이 승리→ROUTE_AIM 에서 ROUTE_AIM→NODE_MODAL 로 옮겨진다** — 모달이 열리며 배경이 바뀌는 순간이라 가려진다.
- **A2 표적·픽업 배치는 폭 비례:** 760 상수를 폭 분수로. 표적 x 220/540/380 → `width × (0.2895 / 0.7105 / 0.5)`, 픽업 배치 rect (70, 235, 620, 310) → x `width × 0.092`, 폭 `width × 0.816`(y 불변), 획득 목표 (380, 690) → `(width × 0.5, 690)`. 760 이면 현행과 동일 값(소수점 오차 ±0.5 이내).
- **A3 테두리:** 와이드에서 `draw_tower_route_playfield_border` 를 그리지 않는다(전투 §2.2 와 같은 규칙). 760 은 그대로.
- **A4 범퍼·로프:** 와이드 ROUTE_AIM 에서 공은 HUD 범퍼에 **반사만**(뱅크샷으로 표적 맞히기 허용), **페이로드 없음**(경로 선택 중 아이템 발동·보스 토큰 충전은 무의미하고 위험). 플레이어 로프는 그대로 작동(같은 전장). 보스는 없음.
- **A5 힌트 문구:** "서브로 다음 행로의 표적을 맞히세요" 두 줄은 `width × 0.5` 중심(현행 x 80 폭 600 = 380 중심).

## 1. 관제탑 실측 (재조사 금지)

- 폭 정책 `core/battle_playfield_width_policy.gd sync_frame`: `COMBAT`/`MAP_TRANSITION` → 스테이지 폭, `MAP_OVERLAY` → 유지, 그 외(ROUTE_AIM 포함) → 760.
- 표적 배치 `tower_ascent/tower_ascent_flow_map_progress.gd _route_target_aim_position(target_index, count)`: `TowerAscentTuning.TEMP_ROUTE_TARGET_{LEFT_X 220, RIGHT_X 540, CENTER_X 380, Y 165}`(`tower_ascent_tuning.gd:108-111`). 획득 목표 `tower_ascent_flow_node_progress.gd:1058 Vector2(380.0, 690.0)`.
- 픽업 배치 `tower_ascent/tower_ascent_route_pickup_state.gd:186` `TEMP_ROUTE_PICKUP_PLACEMENT_RECT := Rect2(70, 235, 620, 310)`(`tuning.gd:150`), `:189-205` 그 rect 안에서 랜덤/격자.
- 렌더러 `tower_ascent/tower_route_presentation_renderer.gd:79 PLAYFIELD_SIZE(760,750)`, `:196-197` 힌트 문구 `Vector2(80, 42|64)` 폭 600 중앙정렬, `:221` 바람 파티클 rect, `:463` 라벨 패널 오른쪽 클램프. 폭은 `battle_scene_drawer._draw_tower_ascent_playfield_flow_only(canvas, registry, width, height)` 가 이미 전달한다 — 렌더러/플로우가 그 `width` 를 받아 쓰도록(상수 제거).
- 경로 테두리 `core/battle_playfield_scene_drawer.gd:46-54 draw_tower_route_playfield_border(canvas, width, height)`.
- 경로 서브 런타임 `tower_ascent/tower_ascent_route_serve_runtime.gd` 는 owner `player_pos`/`player_paddle_width` 기준(폭 무관) ✓. 이동 클램프는 `player_movement_state` `play_right`(정책 폭) ✓.
- 입력 `core/battle_scene_input_controller.gd:37-38, 484-490 _build_tower_input_layout` 은 `GAME_WIDTH 760` 고정 → ROUTE_AIM 이 와이드가 되면 지도/정보 힌트 등 히트테스트가 어긋난다(GRT-022). 정책 폭으로.
- 범퍼 페이로드 `ball/hud_obstacle_payload_resolver.gd resolve(...)`(PW-3), 장애물 주입 `ball_update_context`. 플로우 국면은 `tower_ascent_flow_owner.get_phase_name()`.
- 기존 씰: `tests/support/tower_route_resume_serve_fixture.gd`(PW-1 개정, 컨텍스트 중심), route pickup/serve 스모크는 760 rect 를 단언할 수 있음 — 폭 분수로 개정 대상.

## 2. 구현 계약

1. `sync_frame`: ROUTE_AIM → `width_for_stage(current_stage)`. 씰: stage1 ROUTE_AIM 1334, stage2 ROUTE_AIM 760, NODE_MODAL 760 유지.
2. `TowerAscentTuning` 에 폭 분수 상수 추가(`ROUTE_TARGET_LEFT_FRACTION 0.2895` 등)하고 기존 TEMP 상수는 760 폭에서 같은 값을 돌려주는 **파생**으로(리터럴 중복 금지). `_route_target_aim_position`·픽업 rect·획득 목표가 `width` 를 인자로 받는다(플로우는 `PlayfieldWidthPolicy.get_width(owner)`).
3. 렌더러 상수 `PLAYFIELD_SIZE` 제거 → 전달받은 `width/height`. 힌트 문구 중심 `width × 0.5`. 바람 rect·패널 클램프도 폭.
4. 와이드에서 경로 테두리 미표시(`is_full_bleed(width)`).
5. 페이로드 게이트: `hud_obstacle_payload_resolver.resolve` 에 국면 인자(또는 컨텍스트 키 `combat_phase_active`) — COMBAT 이 아니면 빈 결과(반사·펄스는 유지). 씰: ROUTE_AIM 컨텍스트에서 `player_gauge`/`item_slot` 히트 → 페이로드 없음, 반사는 있음.
6. 입력 컨트롤러 탑 레이아웃 → 정책 폭.
7. 760 경로는 바이트 동일(스테이지 2 ROUTE_AIM 캡처 diff·표적 좌표 동일 씰).

## 3. 씰·반증·게이트

- `route_aim_full_bleed_smoke.gd`: 정책(1)·표적 좌표(1334 → 386.2/947.8/667, 760 → 220/540/380)·픽업 rect(1334 → x 122.7 폭 1088.5)·획득 목표·테두리 호출 0(와이드)/1(760)·힌트 중심.
- `route_aim_bumper_payload_gate_smoke.gd`: 계약 5.
- 기존 route serve/pickup/resume 씰 GREEN 유지(개정 시 사유 표).
- 반증: (a) 정책 ROUTE_AIM 을 760 으로 되돌리면 route_aim 씰 RED, (b) 분수 상수를 760 리터럴로 되돌리면 표적 레그 RED, (c) 페이로드 게이트 제거 → 게이트 씰 RED.
- Vulkan 16:9: 스테이지1 승리 → ROUTE_AIM 진입(스냅 없음) → 표적 2개·픽업·힌트 캡처, 뱅크샷으로 범퍼 반사 1장, NODE_MODAL 진입 전후 1장씩. 스테이지2 ROUTE_AIM 760 회귀 1장.
- headless·경고 스캔(-Paths)·diff --check·CI/pre-push 락스텝.
