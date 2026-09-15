# PW-2 rev1 — 와이드 전장 보스 이동 폭 스케일: 보스가 1334 폭을 못 덮고 "어버버"거리는 실플레이 결함 (Codex 지시문, 2026-09-15)

기준선: 본 트리 `42c4f257c` 이후 최신 HEAD(PW-2 A 착지 `1656c89af` + 기력구슬 앵커 수정 포함).
**격리 워크트리·격리 브랜치 `codex/stage1-wide-boss-movement-20260915` 에서 작업하고 커밋해 SHA 를 보고하라.
본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** 기존 게이트 트리 재사용, 새 완전시딩 금지.
PW-2 배치 B 와 **병행 가능**(접촉 파일이 다르다: 이 건은 `battle_update_boss_ai_context_builder.gd`·폭 정책·플레이어 이동 설정, B 는 공 충돌·HUD). 보고서: `docs/stage1_wide_boss_movement_scale_pw2_rev1_report_2026_09_15.md`.

## 0. 사용자 보고 (2026-09-15 실플레이, 3838x2157)

"보스 AI 가 바뀐 맵에 적응을 못하고 공을 가드를 못하고 어버버거린다." PW-1/PW-2 는 밸런스 상수 무변(A1)이 전제였고, 이것이 그 대가다.

## 1. 관제탑 실측 (재조사 금지)

- 보스 이동 프로필은 한 곳에서 만든다: `core/battle_update_boss_ai_context_builder.gd:385-394 _build_boss_movement_profile` → `boss_max_speed = BASE_BOSS_MAX_SPEED(6.3175) × stage × league × variant`, `boss_movement_accel/decel = BASE(0.798) × CHAMPION_BOSS_SPEED_MULTIPLIER(1.5) × …`, `boss_movement_max_speed = 6.3175 × 1.5 × …`. 소비는 `ai/boss_ai_state.gd:768,861`(`context.get("boss_max_speed")`) 등 컨텍스트 경유.
- 산수: 챔피언 보스 최대 ≈ 9.5 px/frame → 760 횡단 80 프레임(1.1초), **1334 횡단 140 프레임(1.95초)**. 공의 세로 횡단은 25~60 프레임. 보스가 물리적으로 먼 코너를 못 따라가고, 예측이 갱신될 때마다 방향을 바꾸며 제자리에서 흔들린다 — 그것이 "어버버".
- 보스 대시: `ai/boss_ai_state.gd:31-52` `BOSS_DASH_SPEED 40`, 10~40 프레임 — 폭과 무관한 절대 거리. 무변.
- 플레이어 이동: `characters/player_movement_state.gd update_horizontal` — `paddle_max_speed 6.0`, `paddle_accel 0.5`, `paddle_turn_decel 1.0`, 곱 노브 `paddle_max_speed_multiplier`(근두운 NR-2 가 +80% 에 씀). 폭 스케일 진입점은 이 곱 노브.
- 폭 원천: `core/battle_playfield_width_policy.gd` (`DEFAULT 760`, `STAGE1 1334`, `get_width(owner)`, `is_full_bleed`).

## 2. 구현 계약

- `BattlePlayfieldWidthPolicy`:
  - `const BOSS_WIDE_MOVEMENT_SCALE_MODE := "width_ratio"`, `static func get_boss_movement_scale(width) -> float` = `width / DEFAULT_PLAYFIELD_WIDTH`(760 → 1.0, 1334 → 1.7553). **횡단 시간 불변**이 규칙.
  - `const PLAYER_WIDE_MOVEMENT_SCALE := 1.0`, `static func get_player_movement_scale(width) -> float` = 와이드면 그 상수, 아니면 1.0. **기본 1.0(끔)** — 사용자가 켜면 상수 하나.
- `_build_boss_movement_profile(owner, …)`: `boss_max_speed`·`boss_movement_max_speed`·`boss_movement_accel`·`boss_movement_decel` 네 값에 `get_boss_movement_scale(get_width(owner))` 를 곱한다. 프로필 dict 에 `"boss_wide_movement_scale"` 키를 함께 실어 HUD/디버그/씰이 읽게. 다른 소비자(예측 `boss_ai_prediction_state` 의 도달 가능 판정, `BOSS_DASH_AI_COVER_MULTIPLIER` 경로)가 `boss_max_speed` 를 컨텍스트에서 읽는지 확인해 표로 — 상수를 직접 읽는 곳이 있으면 컨텍스트로 돌린다(재조사가 아니라 소비자 확인).
- 플레이어: `battle_scene_player_control_config_builder` 또는 movement config 조립 지점에서 `paddle_max_speed_multiplier *= get_player_movement_scale(width)`, `paddle_accel`·`paddle_turn_decel` 도 같은 배(가속 구간 프레임 수 불변). 기본 1.0 이라 바이트 동일. 근두운 NR-2 곱과 합성되는지(곱, 덮어쓰기 아님) 씰.
- 보스 대시·플레이어 활주 거리·공 속도·패들 크기·보스 y 무변.

## 3. 수용 기준 = 수치

- 헤드리스 가드율 하네스 `tests/stage1_wide_boss_guard_rate_smoke.gd`: 실제 `boss_ai_state` + `ball_update_controller` 로 서브 각도를 결정론 RNG(시드 고정)로 흩뿌려 **200 랠리 × {760, 1334}**, 보스가 첫 도달 공을 받아낸 비율을 잰다. 씰: **1334 가드율 ≥ 760 가드율 − 5%p**, 그리고 스케일을 1.0 으로 되돌리면 1334 가드율이 760 보다 **15%p 이상** 낮다(반증 = 결함 재현). 수치 4개를 보고서에.
- "어버버" 지표: 같은 하네스에서 보스 `boss_vel` 부호 반전 횟수/랠리 평균을 760 vs 1334 로 — 수리 후 1.3배 이내.
- 씰: `battle_playfield_width_policy_smoke` 확장(스케일 값 2종), 프로필 빌더 씰(760 바이트 동일·1334 ×1.7553), 플레이어 곱 합성 씰(기본 1.0 무변·상수 1.5 로 토글 시 근두운 +80% 과 곱).
- 실창 Vulkan 1회(16:9): 보스가 먼 코너 공을 따라가는 랠리 캡처 1장 + 보스 `boss_vel` 로그.

## 4. 게이트·보고

headless·경고 스캔(-Paths)·diff --check·PW-1/PW-2 씰 전부·CI/pre-push 락스텝. 보고서에 기준 HEAD·tip·가드율 4수치·반전 횟수·소비자 표·A(플레이어 기본 1.0) 유지 여부·미해결.
