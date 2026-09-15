# PW-2 rev1 — 와이드 전장 보스 이동 폭 스케일 보고서

## 1. 인계 상태와 기준

- 상태: **review_pending**. 착지 담당은 관제탑.
- 기준 HEAD: `8ea573dc7821531550fd05a5b63126cf945c3af3`. 사용자 하한 커밋 이후 작업 시작 시점의 최신 HEAD이며 커밋 직전 본 트리 HEAD도 동일했다.
- 구현/검증 코드 tip: `88fb19c974e5c5b0546dc9e41e5d0fc4dde2251b`.
- 브랜치: `codex/stage1-wide-boss-movement-20260915`.
- 격리 경로: `C:/codex_gate_trees/frame_cost_p1_20260911`.
- 최종 후보는 코드 tip과 이 보고서 후속 커밋을 포함한다. 최종 SHA는 인계 응답에 기록한다.
- 기존 게이트 트리와 캐시를 재사용했다. 본 트리 편집, 통합, push, 새 완전시딩, 아라울 미추적 PNG/WIP 반입은 하지 않았다. 본 트리의 다른 세션 작업과 index를 보존했다.

## 2. 판정 요약

| 분류 | 결과 |
|---|---|
| 기능 GREEN | 전장 전체 초기 위치를 표본화한 200랠리/조건 비교: 와이드 가드율 84.0%, 760은 85.5%, 스케일 OFF 와이드는 64.5%. 반전 평균 비율 1.204배 |
| 기능 GREEN | 프로필 760 기존 float 바이트, 와이드 4항목 비율, 플레이어 기본 1.0 무변, 실제 상수 1.5 토글 및 근두운 2.7 합성 |
| 기능 GREEN | PW-1/PW-2 13개 봉인 각각 성공 terminal. 변경 GDScript 10개 warning scan, headless load, 1920×1080 Vulkan, diff check, CI/pre-push 목록 일치 |
| 의도한 RED | 실제 보스 정책을 disabled로 바꾸면 신규 가드율/프로필 2개가 모두 실패. 복구 후 3/3, wrapper exit 0 |
| 기준선 RED | 추가 회귀 `boss_kick_read_failure_smoke`: 그림자 파동 적중 fixture 오류 3개. 변경 런타임 4파일을 기준 HEAD 내용으로 되돌린 재실행에서도 동일, exit 1 |
| 별도 진단 RED / 한계 | 중앙 고정 출발 프로토콜은 OFF 열화 조건을 재현하지 못하며 반전 비율 1.445배로 1.3배 초과. 아래 수치와 분포 차이를 그대로 기록 |
| 미실행 | 전체 nightly/CI 실행, 전체 warning scan, 3838×2157 사용자 플레이 시퀀스 재현, 비경합 성능 측정 |

전체 프로젝트 GREEN이나 모든 서브 분포에서의 1.3배 보장을 주장하지 않는다.

## 3. 구현과 불변 범위

폭 정책의 `BOSS_WIDE_MOVEMENT_SCALE_MODE = "width_ratio"`가 폭/760을 반환한다. 760은 1.0, 1334는 **1.755263157894737**이다. 보스 컨텍스트 빌더가 기존 stage·league·variant 곱 뒤에 이 값을 한 번 곱하고, 프로필과 실제 컨텍스트에 `boss_wide_movement_scale`을 게시한다.

Stage 1 달지 챔피언 값:

| 컨텍스트 값 | 760 | 1334 |
|---|---:|---:|
| boss_max_speed | 6.3175 | 11.088875 |
| boss_movement_max_speed | 9.47625 | 16.6333125 |
| boss_movement_accel | 1.197 | 2.10105 |
| boss_movement_decel | 1.197 | 2.10105 |

속도와 가감속을 함께 키워 폭 대비 일반 이동 횡단 시간과 가속 구간 프레임 수를 유지한다. Stage 1/2/6 × junior/champion/limit/mythic 프로필도 동일한 비율로 검사했다. 현재 Stage 2/6의 정책 폭은 760이므로 실제 일반 이동 배율은 1.0이다.

**A 유지: 플레이어 기본값은 1.0이다.** `PLAYER_WIDE_MOVEMENT_SCALE` 한 상수로 와이드에서만 켤 수 있다. config 빌더 마지막에서 기존 `paddle_max_speed_multiplier`, `paddle_accel`, `paddle_turn_decel`에 곱한다. 1.0일 때는 즉시 반환하여 기존 key set도 유지한다. 폭과 오른쪽 경계만 정규화한 760/1334 플레이어 config는 직렬화 바이트가 같았다.

근두운의 기존 ×1.8 소비자는 그대로다. 실제 정책 상수를 잠시 1.5로 수정한 검사에서 `scale=1.5 nimbus=2.7`을 확인한 뒤 1.0으로 복구했다. Commando firearm 소비자는 기존 speed multiplier를 덮어쓰므로 곱 합성으로 고쳤다. 기존 계수 1.2 × 폭 계수 1.5 × firearm 0.6 = 1.08을 검증했고, 기존 horn/weapon controller 봉인도 2/2 통과했다.

보스 대시 이동 상수·거리·쿨다운, 플레이어 활주 거리, 공 속도 정책, 패들 크기, 보스 y는 수정하지 않았다. 더 빠른 일반 이동에 따라 **대시 사용 판단/횟수**는 달라질 수 있다. `boss_dash_*` 컨텍스트 값은 좁은/넓은 프로필에서 바이트 동일함을 검사했다.

## 4. 생산 소비자 확인

| 생산 경로 | 실제 읽는 값 / 확인 |
|---|---|
| `battle_update_boss_ai_context_builder._build_base_context` | 네 프로필 값과 debug 배율을 실제 AI 컨텍스트에 전달 |
| `boss_ai_state.gd:573,669` | live 이동이 `turn_inertia_resolver.update_velocity(..., context)` 호출 |
| `boss_ai_turn_inertia_resolver.gd:108-110` | 컨텍스트의 accel/decel/movement_max_speed 읽음. 로컬 상수는 키 누락 시 fallback |
| `boss_ai_prediction_state.gd:417` | 도달 가능 시뮬레이션도 같은 resolver에 같은 context를 전달 |
| `boss_ai_state.gd:799`, `_try_start_boss_dash` | `context.boss_max_speed × BOSS_DASH_AI_COVER_MULTIPLIER`로 일반 이동 커버리지 평가 |
| `boss_ai_state.gd:709` | Stage 2 speed-defense 초기 속도 역시 `context.boss_max_speed`. 대시 경로와 구분 |
| `smasher_nimbus_ride_state.gd:289` | 기존 config multiplier × `FLY_SPEED_MULT` |
| `commando_player_controller.gd:96` | 기존 config multiplier × firearm 배율로 수정 |

전체 `godot/scripts`에서 관련 상수/키 사용을 검색했다. 생산 프로필을 우회하여 고정 일반 이동 속도를 읽는 추가 소비자는 발견하지 못했다. AI/예측 모듈 자체를 수정하지 않고 기존 컨텍스트 경로를 사용했다.

## 5. 가드율 하네스와 수치

### 고정 프로토콜

`tests/support/stage1_wide_boss_guard_fixture.gd`가 실제 `boss_ai_state.update`와 `ball_update_controller.update`를 매 tick 호출한다. 공은 실제 motion stepper, 벽 충돌, paddle bounce controller/state, Stage 1 챔피언 ball physics를 사용한다. stepper 관측 subclass는 `super.step` 결과의 event만 기록한다. `boss_paddle` 이벤트와 반사된 양의 ball_vel.y가 가드이고, 실제 player score_event가 실패다.

- 각 조건 200회, 총 800회. 표본 seed **20260915**, AI RNG는 각 랠리마다 seed+랠리번호로 재설정.
- 각도는 수직 위쪽 기준 균등 **−60°~+60°**. 초기 ball y=680, 속력 **18**, impact boost=1.
- **18은 빠른 첫 도달 공을 시험하기 위한 fixture 입력이다. 기본 서브 속도의 실측값이나 생산 속도 상수 변경이 아니다.**
- 보스 중심과 발사 x를 각각 폭의 **0.1~0.9**에서 독립 균등 표본화한다. 같은 정규화 표본을 두 폭과 ON/OFF에 재사용한다. 보스 초기 속도 0, y=25, 패들 크기는 동일하다.
- 생산 AI 실수와 대시는 활성 상태다. 아이템·캐릭터 스킬 등 추가 의존성은 fixture에 넣지 않았다.
- 1/60초 step, 첫 가드/득점까지 최대 240tick. 모든 표본 timeout 0.
- OFF 대조군은 생산 빌더의 네 이동 값만 게시된 배율로 나눠 760 프로필로 되돌린다. 나머지 조건은 동일하다.
- 반전은 `abs(boss_vel)>0.0001`인 연속 비영 부호가 달라지는 횟수다. 중간 0은 직전 비영 부호를 지우지 않는다.

### 주 비교 결과

| 폭 | 정책/대조군 | 가드 수/200 | 가드율 | 반전/랠리 | 대시 사용 랠리 |
|---|---|---:|---:|---:|---:|
| 760 | ON (×1.0) | 171 | **85.5%** | **1.375** | 67 |
| 1334 | ON (×1.755263) | 168 | **84.0%** | **1.655** | 40 |
| 760 | OFF 대조군 | 171 | **85.5%** | 1.375 | 67 |
| 1334 | OFF 대조군 | 129 | **64.5%** | 1.010 | 91 |

- 수리 후 와이드 손실 **1.5%p ≤ 5%p**.
- OFF 와이드 손실 **21.0%p ≥ 15%p**.
- 반전 비율 **1.655 / 1.375 = 1.203636 ≤ 1.3**.
- 와이드 ON/OFF 차이 **+19.5%p**.
- 기계 판독 결과: [guard_metrics.json](../godot/.godot/pw2_rev1/guard_metrics.json).
- 최종 복구 실행: [smoke_restored.log](../godot/.godot/pw2_rev1/smoke_restored.log), `PASS=3 FAIL=0 TOTAL=3`, wrapper exit **0**.

### 중앙 출발 진단의 한계

첫 검사는 보스/공의 x를 모두 중앙으로 고정했다. 동일한 seed·각도 범위·속력에서 760 ON/OFF **88.0%**, 1334 ON **95.0%**, OFF **93.0%**였고 반전은 760 **1.045**, wide ON **1.510**, wide OFF **0.790**이었다. OFF 와이드 손실 15%p 조건이 성립하지 않았으며 ON 반전 비율은 **1.444976**이다. 로그 [guard_first.log](../godot/.godot/pw2_rev1/guard_first.log), wrapper exit **1**.

따라서 중앙 출발만으로는 보고된 전장 커버리지 결함을 재현하지 못했다. 이후 전장 전체 초기 위치를 포함하도록 프로토콜을 명시했다. 생산 속도나 수용 threshold/seed는 이 결과에 맞춰 조정하지 않았다. 위치 표본을 추가하므로 RNG 소비 순서에 따른 개별 각도 열은 중앙 검사와 다르지만 최종 네 조건 간에는 같은 표본을 사용한다. `spread_positions=false`로 중앙 진단을 다시 실행할 수 있다. **중앙 진단의 반전 초과는 해소되었다고 판정하지 않으며, 전체 플레이 분포에 대한 보편적 개선 증거로 확장하지 않는다.**

## 6. 반증과 기준선 분리

### 실제 보스 정책 OFF — 의도한 RED

`BOSS_WIDE_MOVEMENT_SCALE_MODE`를 실제로 `"disabled"`로 바꿔 가드율/프로필 봉인을 실행했다. 와이드 가드율 64.5%로 5%p 조건이 실패하고 프로필 비율도 실패했다. [reverse_disabled.log](../godot/.godot/pw2_rev1/reverse_disabled.log): `PASS=0 FAIL=2 TOTAL=2`, wrapper exit **1**. 최종 상수는 `"width_ratio"`로 복구했다.

### 추가 그림자 파동 봉인 — 기준선 RED

24개 묶음은 `PASS=23 FAIL=1 TOTAL=24`, wrapper exit **1**이다. 실패는 `boss_kick_read_failure_smoke` 한 개이며 오류는 다음과 같다.

- `fixture: shadow step wave should hit the ball`
- `shadow step ball hit should publish exactly one kick-read event`
- `boss AI context should carry the kick-read event id`

후보 런타임 변경 4파일을 focused patch로 기준 HEAD의 정확한 내용으로 되돌리고 같은 기존 봉인만 재실행했다. 생산 파일 diff가 없는 상태에서 **동일한 3개 오류**, `PASS=0 FAIL=1 TOTAL=1`, wrapper exit **1**을 재현했다. 이후 후보 파일을 복구하여 4파일 모두 복구 전 SHA-256과 일치함을 확인했다. 기존 봉인/그림자 파동 생산 코드는 수정하지 않았다. 로그: [smoke_final.log](../godot/.godot/pw2_rev1/smoke_final.log), [kick_baseline.log](../godot/.godot/pw2_rev1/kick_baseline.log).

## 7. Vulkan 16:9 생산 추격 증거

- 실행: `./tools/stage1_wide_boss_movement_vulkan_qa.ps1` (godot 디렉터리).
- Godot **4.6.2**, Vulkan **1.4.325**, Forward Mobile, NVIDIA **RTX 5070**.
- 실창 **1920×1080**, 내부 전장 **1334×750**, Stage 1 달지.
- 실제 Main/registry를 준비한 기존 PW-2 capture fixture 위에서 **production actor/ball update driver**를 32tick 호출했다. 기록된 좌표 재생이 아니라 실제 AI와 공 update가 만든 추격이다.
- 초기 보스 x=617, 공 (667,680), 각도 +50°, 속력 18. 32tick 후 보스 x=1091.662로 오른쪽 먼 코너 방향 **474.662px** 이동했다.
- `-AllowDuringPlay`, 검증된 BelowNormal, PID/UTC 고유 로그, finally 우선순위 복구. 본 트리 editor/game을 종료하지 않았다.
- wrapper exit **0**, `stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art`, `tree_quit`, tick31 marker 확인. 종료 시 기존 QA와 같은 ObjectDB leak warning 1건이 있으며 serious engine error는 없었다.

| tick | boss x | boss_vel | ball x,y |
|---:|---:|---:|---|
| 0 | 619.1011 | 2.10105 | 680.7888, 668.4298 |
| 8 | 709.096 | 16.6333125 | 791.0994, 575.8683 |
| 16 | 842.1624 | 16.6333125 | 901.4099, 483.3068 |
| 24 | 975.2288 | 16.6333125 | 1011.72, 390.7452 |
| 31 | 1091.662 | 16.6333125 | 1108.242, 309.7539 |

캡처를 직접 열어 오른쪽으로 이동한 보스와 접근 중인 공을 확인했다. 이 32tick 캡처는 추격 증거이며 200랠리 가드율 대신 사용하지 않는다.

- [추격 캡처 PNG](../godot/.godot/pw2/captures/pw2_rev1_dalji_stage1_1920x1080_wide_boss_corner_rally.png)
- SHA-256: `ba7d8fe78e1b3ef1e07debbd460dc0e22d82d8eed8c3d8fcbd95a47c58c2aef9`
- [native 로그](../godot/.godot/pw2_rev1/run_32300_20260915082034570/stage1_1920x1080.log), [wrapper 로그](../godot/.godot/pw2_rev1/vulkan.log)

이미지/로그는 위 격리 트리의 ignored 증거로 보존하며 캐시는 커밋하지 않는다.

## 8. 검증 범위와 재실행

| 게이트 | 결과 / 로그 |
|---|---|
| PW-1/PW-2 + 신규 3 + 인접 AI/player 회귀 | 24개 중 23개 성공, 1개 기준선 실패; `smoke_final.log`, exit 1 |
| 최종 정책 복구 후 신규 profile/player/guard | 3/3, exit 0, `smoke_restored.log` |
| 플레이어 실제 상수 1.5 토글 | 1/1, exit 0, `player_toggle_15.log`; 최종 1.0 복구 |
| Commando horn/weapon 회귀 | 2/2, exit 0, `commando_regression.log` |
| `run_warning_scan.ps1 -Paths` | 변경 .gd 10개, checked 10/10, no GDScript warnings, exit 0; `warning_final.log` |
| `run_headless_load_check.ps1` | graceful shutdown/tree_quit, passed, exit 0; `load_final.log` |
| Vulkan | PASS exit 0, 위 증거 |
| CI/pre-push immutable committed tree inventory | tests=553, missing=5, allowed=5, new=0, stale=0, errors=0, exit 0; `inventory_committed.log` |
| `git diff --cached --check` | exit 0. 신규 파일 EOF 공백만 정리한 뒤 재확인 |

기존 허용 missing 5개는 변경하지 않았다. inventory 일치는 전체 553개 테스트 실행을 뜻하지 않는다. EOF 빈 줄 정리 외에는 마지막 검사 후 코드 의미 변경이 없다.

PW-1/PW-2 성공 봉인 13개(아래 이름에 `_smoke.gd`):

`battle_playfield_width_policy`, `stage1_playfield_width_context_parity`, `stage1_playfield_width_ball_wall`, `stage1_playfield_width_stage_entry`, `stage1_playfield_width_layout`, `stage1_floor_art_extension`, `stage1_playfield_width_fx_clip`, `stage1_playfield_width_highlight`, `stage1_playfield_width_shared_bounds`, `stage1_playfield_full_bleed_layout`, `stage1_playfield_full_bleed_border`, `active_item_hud_vertical_layout`, `boss_skill_card_wide_anchor`.

인접 성공 7개는 `boss_ai_context_builder`, `boss_ai_stage_speed`, `boss_ai_stage_dash`, `boss_ai_turn_inertia_resolver`, `boss_ai_prediction_mistake`, `player_control_config_builder`, `smasher_nimbus_ride`다. 추가된 세 봉인은 CI/pre-push 양쪽 동일 위치에 등록했다.

핵심 재실행 명령(godot 디렉터리):

```powershell
./tools/run_smoke_tests.ps1 -Tests @(
  'res://tests/stage1_wide_boss_movement_profile_smoke.gd',
  'res://tests/stage1_wide_player_movement_scale_smoke.gd',
  'res://tests/stage1_wide_boss_guard_rate_smoke.gd'
)
./tools/run_headless_load_check.ps1
./tools/stage1_wide_boss_movement_vulkan_qa.ps1
./tools/verify_focused_smoke_inventory.ps1 -Treeish HEAD
```

## 9. 접촉 파일과 남은 판단

코드/검증 15파일 + 보고서 1파일이다.

- `.github/workflows/godot-ci.yml`
- `docs/godot_port_architecture.md`
- `docs/godot_module_ownership_ledger.md`
- `godot/scripts/core/battle_playfield_width_policy.gd`
- `godot/scripts/core/battle_update_boss_ai_context_builder.gd`
- `godot/scripts/core/battle_scene_player_control_config_builder.gd`
- `godot/scripts/characters/commando_player_controller.gd`
- `godot/tests/battle_playfield_width_policy_smoke.gd`
- `godot/tests/stage1_wide_boss_movement_profile_smoke.gd`
- `godot/tests/stage1_wide_player_movement_scale_smoke.gd`
- `godot/tests/stage1_wide_boss_guard_rate_smoke.gd`
- `godot/tests/support/stage1_wide_boss_guard_fixture.gd`
- `godot/tests/stage1_wide_boss_movement_vulkan_qa.gd`
- `godot/tools/stage1_wide_boss_movement_vulkan_qa.ps1`
- `godot/tools/run_pre_push_checks.ps1`
- `docs/stage1_wide_boss_movement_scale_pw2_rev1_report_2026_09_15.md`

관제탑의 착지 검토에는 전장 분산 프로토콜의 통과 수치와 중앙 고정 프로토콜의 반전 초과를 함께 사용해야 한다. 플레이어 기본 1.0은 유지했으며 PW-2 배치 B의 공/HUD 변경은 이 후보에 포함하지 않았다. 기준선 그림자 파동 fixture 실패와 종료 ObjectDB warning은 별도 미해결로 남긴다.
