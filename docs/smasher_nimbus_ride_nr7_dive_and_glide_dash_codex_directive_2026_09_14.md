# NR-7 — 근두운비행 급강하 반격(S 더블탭, 공이 아래일 때) + 활공 대시(A/D 더블탭) (Codex 지시문, 2026-09-14)

기준선: 본 트리 `31605b5c8`(NR-5) 이후 최신 HEAD 재스냅샷(NR-6 허공환영 유지 락이 먼저 착지돼 있으면 그 위).
브랜치 `codex/smasher-nimbus-dive-glide-20260914`. 게이트 트리 `C:/codex_gate_trees/mi_e_bf763d0_20260910`
(detached `31605b5c8`) 재사용. 격리 브랜치 커밋·SHA 보고·본 트리 편집 금지·착지는 관제탑.

## 0. 사용자 결정 (2026-09-14)

| 항목 | 확정 |
| --- | --- |
| A. 급강하 반격 | FLY 중 S 더블탭인데 **공이 패들보다 아래(ball.y > 패들 하단 y)이고 하강 중(vy > 0)** 이면 공의 바닥 도달 예상 x 로 유도하며 급강하해 착지·반격. 그 조건이 아니면 현행 일반 착지 |
| A-1 유도 범위 | 예상 x 가 현재 패들 중심에서 **가로 260px 안**이면 유도, 밖이면 유도 없이 제자리 급강하(관제탑 가정, 사용자 무응답=수용) |
| A-2 반격 보너스 | 착지 후 **0.3초 안** 패들 접촉 = 급강하 반격: 공속 **+20%**(관제탑 가정=수용). 착지 충격 연출은 Claude FX 후속 |
| A-3 실점 확정 | 급강하 중 공이 바닥을 지나 실점이 확정돼도 발동을 막지 않는다("어쩔 수 없는 것") |
| B. 활공 대시 | FLY 중 **A/A 또는 D/D 더블탭(≤ 250ms)** → 그 방향으로 빙판식 미끄러짐. 활주 토큰 1개 소모. 지상 A/D 더블탭은 무동작(지상 활주는 현행 S+방향) |
| B-1 미끄러짐 | 초속 25px/frame, 프레임당 ×0.96 감쇠(빙판 `ICE_DASH_SLIDE_*` 상수 재사용), 속도 < 1.0 또는 벽 접촉이면 종료. 미끄러지는 동안 좌우 입력은 감쇠를 못 끊고 W/S 상하는 그대로. 잔상은 계속 |
| 우클릭 | 벽력유성 무장 그대로. 비행 대시에 우클릭을 쓰지 않는다(사용자 결정: 복잡) |

## 1. 현행 (관제탑 실측 — 재조사 금지)

- 상태 `characters/smasher_nimbus_ride_state.gd`: S 더블탭 판정 `:115-118`(`down_edge`·`_first_tap_msec`, 250ms),
  FLY 에서 더블탭 → `_begin_land()`(10px/frame, 좌우 조작 유지) `:118-119`, 착지 락은 `_begin_land(true)`
  24px/frame. LAND 도달 시 `force_land()`+쿨 6초+재이륙 0.3초 `:152-158`. `apply_movement_config` 가
  FLY/LAND 에서 이속 1.8·역방향 0.77 을 얹는다. 잔상은 `finalize_position` 이 FLY 에서만 샘플링.
- 컨트롤러 `smasher_player_controller.gd`: 근두운 `update_input` 뒤 `nimbus_airborne` 면 `dash_controller`
  (`handle_dash_input`/`update_dash_motion`/센서 자동 활주)를 **전부 건너뛴다**. 활주 토큰은
  `smasher_dash_token_state.gd:94 consume_full_dash_token(recharge_frames)`.
- 입력 스냅샷: `left_pressed`/`right_pressed`(에지 없음 → 상태가 이전값으로 에지 생성, GRT-019 리더 무변).
- 공 데이터: 플레이어 config 에 `ball_pos`·`ball_vel`(`battle_scene_player_control_config_builder.gd:74-75`),
  `play_left`/`play_right`/`paddle_width`. 공 단위 px/frame.
- 바닥 도달 x 예측 선례: `ai/boss_ai_prediction_state.gd:95 predict_future_x` / `:137 predict_exact_arrival_x`
  (벽 반사 포함, 인자 `play_left/right`). 플레이어 바닥 방향으로 쓰려면 y 축 반전만 다르다 — **복제하지 말고**
  static 헬퍼로 재사용하거나 `ball/` 에 공용 `predict_floor_arrival_x(ball_pos, ball_vel, floor_y, play_left,
  play_right, ball_size)` 를 두고 보스 쪽은 무변.
- 빙판 미끄러짐 모델: `stages/common/weather_event_state.gd:1296-1330 _apply_player_ice_dash_slide`
  (`ICE_DASH_SLIDE_INITIAL_SPEED 25`, `ICE_DASH_SLIDE_DECAY 0.96`, 벽 클램프에서 종료). 근두운은 자기 상태 안에
  `_glide_speed`·`_glide_dir` 로 같은 수식을 돌린다(날씨 상태 무변, 상수는 참조).
- 반격 보너스 선례: 풍운천선무 `paddle_bounce_post_hit_handler.gd:145-150 consume_ball_hit` 결과 플래그로
  속도 배수·상한 적용. 근두운은 `consume_dive_counter_hit(current_msec) -> bool`(착지 시각 + 300ms 안 1회)을
  같은 자리에서 물어 `ball_vel *= 1.2` (기존 `max_ball_speed` 클램프 준수, 상한 해제 없음).

## 2. 상태 기계 개정

```
FLY --S 더블탭, 공이 아래+하강--> DIVE(유도/비유도) --바닥--> IDLE(+쿨 6s, 재이륙 0.3s, dive_counter_until = now+300ms)
FLY --S 더블탭, 그 외--> LAND (현행)
FLY --A/A 또는 D/D--> FLY + glide(_glide_speed=25, _glide_dir=±1), 토큰 -1
```

- DIVE: 세로 24px/frame. 가로는 `dx = target_x − 현재 중심 x` 를 `frames = ceil(offset_y / 24)` 로 나눠
  프레임당 `clamp(dx/frames, −18, 18)`(도달 불가면 상한으로 최대 접근). 유도 실패(범위 밖)면 dx = 0.
  조작 불가(좌우·상하 입력 무시), 잔상 없음, 드레인 계속, 벽 클램프 `play_left/right`.
  target_x 는 **발동 프레임에 1회** 계산(GRT-011: 매 프레임 재예측 금지), 벽 반사 1회까지 포함.
- 착지 락(스턴 등)이 DIVE 중 걸리면 DIVE 를 유지한다(이미 낙하 중).
- glide: FLY 의 수평 이동을 `_glide_speed × _glide_dir` 로 덮고 `update_horizontal` 의 입력 가속은 무시
  (`apply_movement_config` 에서 `paddle_max_speed_multiplier 0`, 위치는 상태가 `next_pos.x` 에 직접 더한 뒤
  `play_left/right` 클램프 → 벽이면 glide 종료). 감쇠 `×0.96^fps_scale`, `< 1.0` 종료. glide 중 S 더블탭
  착지/급강하 가능(급강하가 glide 를 끊는다), W/S 상하 그대로, 잔상 샘플링 그대로.
- 더블탭 버퍼는 방향키 2개·S 각각 독립(`_first_tap_msec_left/right/down`). 서로 다른 키 탭은 서로의 버퍼를
  버린다(A 뒤 D 는 더블탭 아님). 착지 락·유지 락·좌클릭 홀드 중에는 방향 더블탭도 버린다.
- 토큰: `consume_full_dash_token` 이 false(토큰 0)면 glide 불발, 버퍼만 소모. 센서 자동 활주·경신보는 무관.
- 컨텍스트 7키는 유지하되 값으로 `state` 에 DIVE 를 추가(enum 확장은 키 추가가 아님). 온라인 스냅샷 동일.

## 3. 씰 (`smasher_nimbus_ride_smoke.gd` 레그 추가)

값으로 관측한다.
- NR-23 급강하 조건: FLY 350, 공이 패들 아래(ball.y = 패들 하단+40) 하강 중 → S 더블탭 → state DIVE; 같은
  상황에 공이 위 또는 상승 중 → LAND(현행). 
- NR-24 유도: 공 x 가 패들 중심 +200, 바닥 도달 예상 x 를 헬퍼로 계산 → DIVE 종료 시 패들 중심 x 가 예상 x
  ±6px. +300 이면 유도 없이 x 불변(제자리 급강하). 벽 반사 1회 케이스(예상 x 가 반사 후 값)도 1레그.
- NR-25 급강하 낙하: 350 → 바닥 ≤ 15프레임, 그 동안 좌우 입력 무시, 잔상 샘플 0, 드레인 = 프레임수×0.5.
- NR-26 반격 보너스: 착지 후 12프레임에 패들 접촉 → 반사 속도 = 기본 반사 × 1.2(max_ball_speed 안), 착지 후
  20프레임 접촉 → 배수 없음, 두 번째 접촉 → 없음(1회).
- NR-27 활공 대시: FLY 에서 D/D 200ms → 다음 프레임 x +25, 10프레임 뒤 x 증가량이 25×(1−0.96^10)/0.04 ±1,
  토큰 1→0; 토큰 0 이면 x 불변. A 뒤 D(200ms) → 불발. 미끄러지는 중 A 홀드해도 감쇠 곡선 불변, W 홀드 시
  offset 증가. 벽 도달 시 즉시 종료. 지상 IDLE 에서 D/D → 활주 미발동·토큰 불변.
- NR-28 glide 중 급강하: glide 진행 중 공 아래+하강 S 더블탭 → DIVE, `_glide_speed == 0`.
- 실점 확정 케이스: DIVE 중 공이 바닥을 지나도 DIVE 는 정상 완료(발동 게이트 없음)·쿨 등록.
- RNG 차분 시드 불변. 반증(RED 인용): (a) 급강하 조건을 제거해 항상 LAND → NR-23 RED (b) 유도 범위 무한 →
  NR-24 +300 레그 RED (c) 감쇠 제거 → NR-27 RED (d) 보너스 창 무한 → NR-26 20프레임 레그 RED (e) 토큰 소모
  제거 → NR-27 토큰 레그 RED.

## 4. 표현·문구·게이트

- 문구(7 로케일, `description_max_lines` 안에서 합쳐라): "비행 중 공이 아래로 떨어지면 S 더블탭으로 급강하해
  받아칩니다. A/D 더블탭으로 구름을 타고 미끄러집니다." 툴팁 컨트롤 행 2줄 추가(`[key A]/[key D] 더블탭
  활공 대시 · 활주 1회`, `[key S] 더블탭 급강하(공이 아래일 때)`). 한국어 엠대시 금지.
- 급강하·glide 의 절차 연출(착지 충격·미끄러짐 구름 자국)은 Claude FX 후속. 이번엔 기존 잔상·구름 궤적만.
- 게이트: `smasher_nimbus_ride_smoke`(신규 레그)·`smasher_nimbus_launch_fx_smoke`·`smasher_wheel_rebound_smoke`
  (반격 배수 자리 공유)·`smasher_plasma_parity_smoke`·보스 예측 씰(헬퍼 공유 시)·접촉 파일 warning scan·
  headless load·`git diff --cached --check`·실창 캡처 3장(급강하 유도 중 / 착지 반격 순간 / 활공 대시 미끄러짐
  궤적). CI/pre-push 는 기존 씰 확장이라 무변 확인.

---

# NR-7 rev1 — A 교체: 유도 급강하 → 도술 착지(가운데 순간이동 + 뭉게구름 파동) / 근두운 쿨 30초 (2026-09-14)

사용자 결정으로 §0 A·A-1·A-2·A-3 과 §2 의 DIVE 상태·§3 NR-23~26·28 을 **폐기**하고 아래로 대체한다.
B(활공 대시)는 그대로. 이미 A 를 구현했으면 되돌리고, 헬퍼(`predict_floor_arrival_x`)는 쓰지 않으면 지운다.

## A′. 도술 착지

| 항목 | 확정 |
| --- | --- |
| 발동 | FLY 중 **S 더블탭**(조건 없음, 현행 일반 착지를 대체). glide 중에도 가능 |
| 이동 | **즉시** 지상 가운데로 순간이동: 패들 중심 x = 380(760/2), y = 바닥(`player_floor_y`). 낙하 없음, 그 프레임에 IDLE |
| 파동 | 착지 프레임에 뭉게구름 파동이 패들 중심에서 좌우로 **0.25초에 각 200px** 전개(총 폭 ≈ 패들 155 + 400), **1.5초** 유지 후 **0.4초** 페이드 |
| 판정 | 파동 영역(전개된 폭 × 높이 = 패들 높이, 바닥에 붙음)에 공이 닿으면 반사. 천뢰진각 충격파 판정(`viper_skill_emp_strike_ball_motion_runtime._try_primary_dive_hit`: 세로 gap 0~높이·1회 마킹)을 준용하되 반사 속도는 **일반 패들 반사**(`emp_strike_hit_velocity` 배수 없음), 골드·기력 없음. **파동당 1회** — 맞은 뒤 판정 소멸, 그림은 페이드까지 남는다 |
| 비용 | 기력 0 |
| 쿨타임 | **근두운비행 자체 `COOLDOWN_SECONDS` 6 → 30초**(도술 착지가 초식에 포함된 기능이므로 하나의 쿨). 일반 낙하 착지(기력 0 강제 착지·스턴 낙하)도 같은 30초. 재이륙 0.3초는 그대로 |
| HUD | 오브 하나(30초 쿨). 별도 표식 없음 |

- 순간이동은 **표시≠물리 금지**: 그 프레임 `player_pos` 자체를 (380 − 패들폭/2, floor) 로 반환하고 충돌·렌더·
  그림자가 같이 간다. 잔상·구름 궤적은 `afterimage.reset()`, 도약 FX host 는 `tear_down`.
- 파동 판정은 근두운 상태가 소유(`_wave_active_until_msec`, `_wave_center_x`, `_wave_half_width(t)`, `_wave_hit_available`).
  충돌 컨텍스트는 잔상과 같은 `warp_gate_afterimage_rects` 키에 `source: "nimbus_wave"` 1엔트리(전개 폭 rect)로 실어
  기존 잔영 반사 경로(`_build_afterimage_bounce_deps` 일반 반사)를 그대로 태운다. 소비 루틴이 source 로 근두운
  상태의 `consume_wave_hit` 를 부른다. NR-5 의 비행 중 기력 차단은 IDLE 착지 뒤라 적용되지 않으므로 **파동 반사
  전용으로 기력 획득 0** 을 잔영 반사 deps 에 플래그로 넣어라(`nimbus_wave_hit`, 이벤트 라우터 게이트 AND).
- 표현: 파동 그림은 NR-FX-1 퍼프 텍스처로 즉시 드로우(전개 중인 폭에 맞춰 퍼프를 좌우로 깔고 페이드). 촤아악
  퍼지는 절차 연출 다듬기는 Claude FX 후속. 소리는 기존 `play_nimbus_launch` 재사용.
- 문구(7 로케일): "비행 중 S 더블탭으로 지상 가운데에 도술 착지하며 좌우로 구름 파동을 펼칩니다. 파동은 공을
  한 번 받아냅니다." 쿨타임 표기 30초(툴팁 `쿨타임: 30초`, 카드·비급 detail 동기). `description_max_lines` 안.

## 씰 (NR-23~26·28 대체)

- NR-23′ 착지: FLY 350·x 100 에서 S 더블탭 → 같은 프레임 IDLE·`player_pos == (380 − w/2, floor)`·충돌 컨텍스트
  `player_pos` 동일(표시≠물리 반증), 잔상 0, 쿨 30.0 등록, 재이륙 0.3초.
- NR-24′ 파동 전개: 착지 후 0/7/15프레임의 파동 rect 폭 = 155 / ≈155+2·(200·7/15) / 555(±2), 90프레임(1.5s)까지
  유지, 114프레임(+0.4s) 뒤 rect 부재.
- NR-25′ 반사: 파동 안 공 접촉 → `warp_gate_afterimage_hit`·`source == "nimbus_wave"`·vy < 0·속도 = 일반 반사
  (×1.0), `special_gauge` 불변, 두 번째 접촉 → 판정 없음(1회). 파동 밖(x = 중심 ± 300) 접촉 → 없음.
- NR-26′ glide 중 S 더블탭 → 도술 착지, `_glide_speed == 0`.
- NR-28′ 쿨: 일반 낙하(기력 0 강제)·스턴 낙하 착지도 쿨 30.0. 툴팁 문자열에 "30".
- 반증: 순간이동 대신 LAND 로 되돌리면 NR-23′ RED / 파동 판정 1회 제한 제거 → NR-25′ 두 번째 접촉 RED /
  기력 차단 플래그 제거 → NR-25′ 기력 레그 RED / 쿨 6 으로 되돌리면 NR-28′ RED.
- 실창 캡처 3장: 착지 직후 파동 전개 중 / 파동 반사 순간 / 페이드 중. B 의 활공 캡처 1장은 그대로.

게이트는 원안 §4 와 같다(`smasher_wheel_rebound_smoke` 는 반격 배수가 사라졌으니 목록에서 빼도 된다).
