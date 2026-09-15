# PW-4 — HUD 구슬 = 링 로프: 이동 접촉 소반동·활주 접촉 "띠용" 대반동, 플레이어·보스 대칭 (Codex 지시문, 2026-09-15)

기준선: **PW-2 배치 B 착지 커밋 이후 최신 HEAD**(관제탑이 착지 후 복붙 문구에 SHA 를 넣어 통보; B 착지 전 시작 금지).
**격리 워크트리·격리 브랜치 `codex/stage1-hud-rope-bounce-20260915` 에서 작업하고 커밋해 SHA 를 보고하라.
본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** 기존 게이트 트리 재사용, 새 완전시딩 금지.
보고서: `docs/stage1_hud_rope_bounce_pw4_report_2026_09_15.md`. PW-3(페이로드)와 **병행 가능** — 접촉 파일이 갈린다(이 건: 이동/대시/보스 이동 상태, PW-3: 공 이벤트/쿨/아이템). 둘 다 `hud_obstacle_hit_state` 에 메서드를 **추가**만 한다(기존 메서드 수정 금지). 찌그러짐 연출은 Claude 레인(밖).

## 0. 사용자 결정 (2026-09-15, 확정)

| # | 결정 |
| --- | --- |
| 1 | 패들이 **이동하다가** 구슬에 닿으면 **살짝 튕겨난다**(레슬링 링 로프에 부딪히듯) |
| 2 | 패들이 **활주(대시)로** 구슬에 닿으면 **"띠용"** — 구슬이 찌그러졌다 펴지며 **반대쪽으로 크게 튕겨난다** |
| 3 | **상대 보스도 마찬가지** — 보스 코너의 장애물(우상 보스 오브·좌상 보스 스킬카드 트레이)이 보스 패들에 같은 로프로 작동 |

### 관제탑 가정 (착지 전 확인)

- **A1 로프 = 패들 띠와 겹치는 장애물만.** 플레이어: 기력구슬 (147,650) r55·플레이어 활주구슬 (W-91,653) r55 → 패들 띠 y 700..750 과 5~8 단위 겹침. 보스: 보스 오브 (W-91,112) r55(띠 25..65 와 8 단위)·보스 카드 트레이 rect(y ≈ 48.. → 17 단위). 초식구슬·아이템 트레이는 패들 띠 밖이라 로프 아님. 겹침 판정은 **원/사각 vs 패들 rect** 실제 기하(`get_field_anchors` 단일 원천, PW-2 B 의 장애물 배열 재사용).
- **A2 이동 접촉(소반동):** 접촉 프레임에 패들을 장애물 밖으로 밀어내고(접선), 바깥 방향 속도 **4 px/frame, 감쇠 0.80/frame**(≈20 px 이동), 재접촉 쿨 10 프레임. 저항(`knockback_resist_pct`)·부동갑주 면역 **미적용**(자기 유발 반동, 별도 채널).
- **A3 활주 접촉(대반동):** 활주 중 접촉 → 활주 즉시 취소(`cancel_active_without_recovery`, **후딜 없음** = 로프 활용 보상), **5 프레임 정지(스태거)** 동안 구슬 찌그러짐, 그 뒤 반대 방향 **14 px/frame, 감쇠 0.86/frame**(≈100 px) 반동. 활주 토큰은 소모된 채. 반동 중 조작 불가(기존 넉백 규칙 그대로), 반동 끝나면 즉시 조작.
- **A4 보스 대칭:** 보스 일반 이동은 `boss_ai_state` 이동 결과에 같은 밀어내기+소반동(4/0.80). 보스 대시 접촉은 같은 5f 스태거 + 14/0.86 반동(폭 스케일 rev1 은 **반동 속도에 곱하지 않는다** — 반동 거리 ≈100 은 절대치). AI 목표 클램프(`min_center/max_center`)를 로프 안쪽으로 좁혀 AI 가 로프에 기대 떠는 것을 막는다: 원은 패들 띠 높이에서의 현(chord) 폭, 사각은 rect 폭.
- **A5 사운드:** 대반동 = `play_trampoline_bounce(impact_speed)` 재사용, 소반동 = 무음(펄스만). 새 오디오 금지.
- **A6 찌그러짐:** `hud_obstacle_hit_state.register_paddle_hit(id, kind: "walk"|"dash", from_side: -1|+1, now)` 만 기록. 시각은 Claude 레인이 이 상태를 읽는다. 이 슬라이스의 최소 피드백 = 링 펄스(walk 0.4, dash 1.0 강도).
- **A7 공과의 관계:** 스태거 5 프레임 동안 패들은 정지·타격 가능. 반동 중 패들 반사도 정상. 범퍼 페이로드(PW-3)와 무관.
- **A8 근두운비행 등 공중 상태:** 비행 중(`nimbus_ride` FLY)·제트팩 공중은 로프 판정 **제외**(y 가 패들 띠를 벗어난다; 상태 플래그로 명시 제외). 착지 후 정상.

## 1. 관제탑 실측 (재조사 금지)

- 플레이어 수평 이동 `characters/player_movement_state.gd:105-132 update_horizontal(…, play_left, play_right, …)` — 마지막에 `_apply_knockback` → `clamp(player_pos.x, play_left, play_right - paddle_width)`. 넉백 API `:28 start_knockback(velocity, frames=18, decay, replace_current, cleansable)` 은 `get_knockback_resist_scale()` 을 곱한다 → 로프용은 저항 우회 인자(`ignore_resist := true`) 또는 `start_rope_bounce` 를 추가.
- 활주: `characters/smasher_dash_state.gd:73 is_active()`, `:86 cancel_active_without_recovery()`, `:153 update(...)`, 후딜 `_get_dash_recovery_frames`. 세린 `viper_jetpack_state.gd`(제트팩=공중, 로프 제외), 포수/대장장이 활주 상태는 실측해 표로(공통 대시 상태를 쓰는지).
- 보스: `ai/boss_ai_state.gd:86-99 boss_dash_active/timer/direction`, `_try_start_boss_dash`, 이동 결과는 `turn_inertia_resolver.update_velocity` 경유(rev1 보고서 §4). 클램프 `min_center/max_center` 는 `boss_ai_prediction_state.gd:110-113` 및 `boss_ai_state` 각 이동 분기에서 `play_left/right ± paddle/2` 로 계산 — 로프 안쪽 값을 컨텍스트 키 `boss_rope_left/boss_rope_right` 로 실어 그 자리들이 읽게 한다(리터럴 재계산 금지).
- 장애물 원천: PW-2 B 의 `hud/battle_hud_obstacle_layout.build_obstacles(width, height, ctx)`(캐시 배열)·`hud_obstacle_hit_state`. 로프 후보 = 그 배열에서 패들 띠와 교차하는 것만 필터(프레임마다 필터하지 말고 배열 캐시 키에 묶어 캐시).
- 넉백 면역 `stages/common/player_knockback_immunity.gd`(부동갑주) — 로프 채널은 통과.
- 오디오 `audio/game_audio.gd:3310 play_trampoline_bounce(impact_speed)`.

## 2. 구현 계약

- 신설 `scripts/characters/hud_rope_bounce_resolver.gd`(RefCounted, 순수 함수): `resolve(paddle_rect: Rect2, move_dir: int, dashing: bool, ropes: Array, state: Dictionary) -> Dictionary` → `{contact: bool, push_x: float, bounce_dir: int, kind: "walk"|"dash"|"", obstacle_id}`. 플레이어·보스가 같은 함수를 쓴다(대칭 = 같은 코드).
- 플레이어: `update_horizontal` 끝, 클램프 직후에 resolver 호출 → walk 면 `push_x` 적용 + `start_rope_bounce(4.0 * dir, 0.80)`; dash 면 `dash_state.cancel_active_without_recovery()` + `rope_stagger_frames = 5`(스태거 동안 위치 고정, 입력 무시) + 스태거 종료 시 `start_rope_bounce(14.0 * dir, 0.86)` + `audio.play_trampoline_bounce(14.0)` + `hit_state.register_paddle_hit(id, "dash", side, now)`.
- 보스: 이동 결과 적용 직후 같은 resolver. AI 컨텍스트에 `boss_rope_left/right`(로프 안쪽 클램프). 보스 대시 접촉은 `boss_dash_active=false` + 스태거 + 반동(보스 `boss_vel` 채널). 보스 반동 중 AI 는 목표 갱신만 하고 속도는 반동이 소유.
- 760 폭(로프 배열 비어 있음)은 바이트 동일.

## 3. 씰 + 반증

1. `hud_rope_bounce_resolver_smoke.gd`: 기력구슬 현(chord)에 패들 왼끝이 들어가면 walk 접촉·push 가 양수(오른쪽)·bounce_dir=+1; 활주구슬은 대칭; dashing=true 면 kind="dash"; 띠 밖 장애물(초식구슬·트레이)은 접촉 없음; 760 은 빈 배열 → 접촉 없음.
2. `player_rope_bounce_smoke.gd`: 실제 `player_movement_state`+`smasher_dash_state` 로 (a) 왼쪽으로 걸어 접촉 → 20±3 px 되밀림·10f 쿨, (b) 활주 접촉 → 활주 비활성·후딜 0·5f 정지·그 뒤 ≈100 px 반동·트램펄린 큐 1회·`register_paddle_hit("player_gauge","dash",…)`, (c) 부동갑주 면역·저항 50% 상태에서도 반동 동일, (d) 근두운 FLY 중 접촉 없음.
3. `boss_rope_bounce_smoke.gd`: 보스 우측 대시 → 보스 오브 접촉 → 스태거·반동; AI 컨텍스트 `boss_rope_right` = 오브 현 왼끝 − 패들/2; rev1 가드율 하네스를 로프 포함으로 재실행해 **1334 가드율 ≥ 로프 없음 −5%p**(로프가 AI 를 망가뜨리지 않음) — 수치 보고.
4. 기존 넉백 씰(우박·상태이상)·rev1 씰·PW-2 B 씰 GREEN 유지.

**반증**: (a) resolver 호출 제거 → 2·3 RED, (b) `ignore_resist` 를 빼면 2(c) RED, (c) `boss_rope_*` 를 빼면 3 의 가드율 레그 RED(로프에 떠는 AI 재현 — 반전 횟수 상승도 기록).

## 4. 게이트·보고

headless·경고 스캔(-Paths)·diff --check·CI/pre-push 락스텝·Vulkan 16:9 캡처(활주 접촉 순간·반동 끝). 보고서: 기준 HEAD·tip·캐릭터별 대시 상태 표·A1~A8 판정·가드율 수치·미해결.
