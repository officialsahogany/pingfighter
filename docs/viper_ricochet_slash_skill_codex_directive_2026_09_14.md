# RS-1 — 세린 신규 초식 「(이름 미정) 반탄 검기」(`ricochet_slash`): A/D 더블탭 벽 반사 검기 (Codex 지시문, 2026-09-14)

기준선: 본 트리 `a263f22c5` 이후 최신 HEAD(작업 시작 시 재스냅샷하고 보고서에 명시).
**격리 워크트리·격리 브랜치 `codex/viper-ricochet-slash-20260914` 에서 작업하고 커밋해
SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**
★새 완전시딩 워크트리를 만들지 마라(트리당 39GB). 잠기지 않고 `git status --porcelain`
이 0 인 기존 게이트 트리를 기준 HEAD 로 옮겨 재사용하라. 0 이 아니면 손대지 말고 보고하라.

## 0. 사용자 결정 (2026-09-14, 확정)

| 항목 | 확정값 |
| --- | --- |
| 이름 / id | 한국어 이름 **미정(사용자 결정 대기)**. 런타임 id 는 `ricochet_slash` 로 고정(호환 식별자, 이름이 정해져도 id 는 바꾸지 않는다). 임시 표시 문자열은 §1 참조 |
| 발동 | **A 더블탭 또는 D 더블탭**(두 탭 간격 ≤ 250ms). 탭 방향이 발사 방향. **지상·체공 모두 가능** |
| 모션 | **월담야습 참격 모션 그대로**: 세린 기본 공격 시트(좌/우) 8프레임 × 32ms = 0.256초, 검기 스폰은 3프레임째(0.096초). 새 시트 없음 |
| 통제불능 | 발동부터 **0.4초** 좌우·점프·다른 초식 입력 무시. 패들 충돌(가드)은 유지 |
| 반동 | 검기 스폰 프레임부터 **발사 반대 방향으로 96px** 를 0.3초에 걸쳐 ease-out 으로 밀림. 벽 클램프. 체공 중이면 **고도 유지**(y 불변), 수평만 |
| 검기 | 원본 강화디바인스톤 토르쉴드 검기 준용: 속도 **15px/frame**, 판정 **반경 14**, 수명 **1.6초**. **수평 기준 40°** 위로 발사(vx=±15cos40°≈±11.49, vy=−15sin40°≈−9.64) |
| 벽 반사 | 좌우 벽(margin 8) 에서 **횟수 제한 없이** vx 반전. 천장·바닥 반사 없음. y < −40 또는 수명 만료 시 소멸 |
| 공 타격 | 원본과 같다: 공 속도를 검기 진행 방향으로 `max(|v|×1.05, BALL_BASE_SPEED×1.10)` 로 재설정, 플레이어 타격으로 등록, 검기당 1회 기력 +30. 검기는 소멸하지 않고 계속 난다 |
| 보스 타격 | **적중 시 검기 소멸**(원본과 다름, 사용자 확정). 넉백 + **0.3초(18프레임) 스턴**. 검기당 최대 1회 |
| 비용 | 기력 **180**, 쿨타임 **22초** |
| 발사 시점 | 0.096초(3프레임째)에 발사. 0.256초 모션 종료. 0.4초 조작 복귀 |

### 관제탑 가정 (사용자 미확정, 착지 전 확인 대상)

- 더블탭 첫 탭 시각은 250ms 가 지나면 버린다. 발동 직후 **200ms** 는 같은 키 탭을 무시(연속 오발 방지).
- 활주(대시) 모션 중·활주 직후 회복 중에는 발동 불가(`is_dash_motion_busy`). 활주 중 A-A 는 흔한 입력이라 오발 방지 목적.
- 넉백 속도 **12px/frame**, 18프레임, 감쇠 0.92 (각시탈 부채 `stage1_gaksital_fan_projectile_contract.gd:22-25` 와 같은 값). 방향은 검기 진행 vx 부호.
- 동시 존재 검기 **최대 2발**(쿨 22초라 실질 1발이지만 쿨감 아이템 대비 상한).
- 이름 다국어: 한국어 이름이 정해지기 전이므로 **한국어 임시 표시 `반탄검기(가칭)`**, 나머지 로케일은 EN `Ricochet Slash` 를 임시로 두고 사용자가 이름을 주면 문자열만 교체. 서사·유래 문구를 지어내지 마라.

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지)

### 발동 순서와 입력 에지

- 진입점 `characters/viper_skill_activation_runtime.gd:14 try_activate_before_movement`. 순서:
  선풍각 윈드업 → **월담야습 `try_update_or_activate`(입력 독점)** → `command_tracker.update_before_movement`
  (여기서 `left_edge`/`right_edge`/`up_edge`/`pressed_edge` 가 만들어진다) → 독영절맥 → 쌍영분신 startup →
  천뢰진각 → 핵플립 → 쌍영분신 커맨드 → 혈영참 후속 → 혼천흑창 → 염화개맥 홀드 → 월영참 이동 →
  무영발 → 천뢰진각 홀드 → 무영발/화랑 → 혈영참/월영참(W) → 선풍각.
- **새 초식은 command_tracker 가 돌아간 직후, 독영절맥 분기 앞**에 `ViperSkillRicochetSlashRuntime.try_update_or_activate(runtime, delta, player_pos, special_gauge, config, deps, input_state, now_msec)` 를 넣는다.
  활성 중(0.4초 창)에는 handled 결과를 돌려주고 뒤 분기를 전부 막는다.
- 에지는 **`input_state.left_edge` / `right_edge` 를 그대로 쓴다**. `viper_input_reader.gd` 에 새 필드를 추가하지 마라(GRT-019). 더블탭 판정은 새 런타임이 마지막 에지 시각을 들고 만든다.
- 기존 A/D 커맨드와의 관계(실측): 쌍영분신은 A-D-A-D 교대(같은 키 반복이면 버퍼가 `[a]` 로 리셋, `viper_skill_command_tracker.gd:23`), 핵플립은 A+D 동시(`viper_skill_core_flip_runtime.gd:22`), 혼천흑창은 A-W-D. **같은 키 더블탭은 어느 것과도 겹치지 않는다.** 단 발동 프레임에 A 와 D 가 둘 다 눌려 있으면(핵플립 후보) 탭을 버려라.
- `vision_input_exclusive`(청린귀 비전) 이면 command_tracker 가 에지를 0 으로 돌려주므로 자동으로 막힌다.

### handled 결과 계약 = 0.4초 창의 몸체

- 컨트롤러 `characters/viper_player_controller.gd:44-60`: skill 결과가 `handled` 면 **제트팩 update 를 건너뛰고** `_build_skill_control_result` 로 간다. 즉 handled 창 동안 `player_pos.y` 는 결과 딕셔너리 값 그대로 = **고도 유지가 공짜**다. `allow_jetpack_overlay` 를 켜지 마라(혼천흑창 전용, 켜면 W/S 로 고도가 움직인다).
- 결과 형식은 월담야습 `_handled_result`(`viper_skill_wall_leap_runtime.gd:1213`): `{"handled": true, "activated": bool, "skill_name": SKILL_ID, "player_pos": current_pos, "player_speed": 0.0, "special_gauge": float}`. 반동은 **매 프레임 `current_pos.x` 를 직접 갱신해 이 결과로 내보낸다**. `player_hit_lunge_x` 로 그림만 밀지 마라(표시≠물리).
- 클램프는 월담야습 `_update_lateral_position`(`:594-605`) 과 같은 식: `clampf(x, 0, width - paddle_width)`, `paddle_width = config.paddle_width | player_paddle_width`.
- 조작 복귀 뒤 제트팩은 `viper_jetpack_state.offset_y` 를 그대로 들고 있으므로 `_last_player_pos` 와 결과 pos 가 어긋나지 않게, 창 종료 프레임의 결과 `player_pos` 가 창 시작 y 와 같아야 한다(레그 5).

### 모션 = `player_hit_*` 컨텍스트 재사용

- 월담야습 `get_actor_draw_context`(`viper_skill_wall_leap_runtime.gd:352-366`) 가 정본이다. 슬래시 가시 구간에
  `player_hit_active/center=false/side=facing/frame/frame_count=8/timer/anim_duration/effective_anim_duration/lunge_x=0/lunge_y=0/scale_x=0/scale_y=0` 를 merge 한다. 그대로 복제하되 `player_hit_side` 는 탭 방향.
- 프레임 상수 `SLASH_FRAME_SECONDS 0.032 / SLASH_FRAME_COUNT 8 / SLASH_IMPACT_FRAME 3`(`:24-27`). 새 런타임에 같은 값을 두고 검기 스폰은 `elapsed ≥ 0.032×3` 프레임에서 1회.
- 스테이지 렌더러는 `player_hit_*` 를 공통으로 소비하므로(스테이지1 `stage1_player_sprite_renderer.gd:449-459` 등) 스테이지별 배선은 없다. 캡처로만 확인.
- 검기 시작 버스트는 월담야습 `_start_blade_burst`/`BLADE_BURST_TEXTURE_PATH`(`:73, :976`) 를 재사용(텍스처는 이미 프리웜 목록에 있음).

### 검기 본체는 볼 패스에 산다 (월영참 준용, 월담야습 검기 아님)

- 월담야습 검기는 플레이어 패스에서 x 만 움직이고 **공을 통과**한다(`wall_leap_ball_passthrough_smoke`). 공 타격이 있는 검기의 정본은 월영참: `viper_skill_blade_ball_motion_runtime.gd apply_motion` 이 볼 패스 `ball/ball_frame_motion_controller.gd:250-275 apply_viper_chaos_spear` 에서 `needs_ball_motion_update()` 게이트 뒤에 호출된다.
- 새 런타임은 `apply_ricochet_slash_ball_motion(fps_scale, scene, context, deps) -> Dictionary` 를 `viper_skill_runtime.gd:511` 옆에 추가하고, `ball_frame_motion_controller.gd:266` 월영참 블록 뒤에 같은 `has_method` 패턴으로 호출한다. `viper_skill_visibility_query.gd:133 needs_ball_motion_update` 에 `or not runtime.ricochet_slash_state.projectiles.is_empty()` 를 추가한다.
- 볼 패스 `motion_context` 에는 `ball_pos/ball_vel/ball_active/width/height/boss_pos/boss_paddle_size`(`:242, :526-529`) 가 있다. **검기 이동·벽 반사·공 판정·보스 판정 전부 이 한 곳에서 한 프레임에 처리**한다(원본 `pingfighter.py:55815-55960` 과 같은 순서: 이동 → 수명 → 벽 → 공 → 보스).
- 결과 병합은 `_apply_viper_motion_result`(`ball_frame_motion_controller.gd:326`, 키: `ball_vel`, `player_collision_cooldown`, `ball_impact_boost`, `runtime_perk_gold`, `skill_gold_award`). 공 타격 결과는 `{"ball_vel": dir × target_speed, "player_collision_cooldown": max(6.0, scene 값)}`.
- 플레이어 타격 등록: `deps.ball_intensity.register_hit("player")` (`smasher_wheel_state.gd:988` 선례). 월영참은 이걸 부르지 않으니 그쪽을 흉내내지 마라.
- 공 속도 기준 `BALL_BASE_SPEED = 7.65`(`ball/ball_speed_policy.gd:3`, px/frame). `target = max(|ball_vel|×1.05, 7.65×1.10)`. 공 속도 상한은 건드리지 않는다(`blade_hit_speed_cap_active` 미사용).
- 기력 +30 은 결과 `special_gauge` 로 돌려줄 수 없는 패스이므로 `viper_skill_runtime` 의 기존 게이지 보상 경로를 찾아 쓰되, 없으면 `runtime_action_router` 에 `award_special_gauge(deps, amount)` 를 추가하고 owner `special_gauge` 를 **볼 패스 결과 딕셔너리**로 돌려준다(GRT-049: 충돌 중 `owner.set` 금지). `_apply_viper_motion_result` 에 `special_gauge` 키 병합을 추가해야 하면 같은 커밋에서.
- 검기-공 재충돌: 공이 검기 방향으로 같이 날아가므로 몇 프레임 겹친다. **검기당 `ball_hit_cooldown_frames = 12`** 를 두고 그 안에는 재판정하지 않는다(원본은 매 프레임 재설정했지만 방향이 같아 무해했다. Godot 은 `player_collision_cooldown` 과 얽히므로 명시 쿨).

### 보스 넉백·스턴 = 상태 시스템 (위치 스크립팅 아님)

- `deps.status_effect_state.apply_status("boss", "stun", 18.0, {"knockback_vel": ±12.0, "knockback_frames": 18.0, "knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, "ricochet_slash")` — 월담야습 폭발 `_apply_blast_stun`(`viper_skill_wall_leap_runtime.gd:1128-1141`) 과 같은 호출. 상태 시스템이 `status_effect_state.gd:348-357` 에서 보스 AI 컨텍스트로 넉백을 내보낸다. GRT-025/026 의 위치 스크립팅 패턴을 쓰지 마라.
- 보스 판정 rect: `Rect2(boss_pos, boss_paddle_size)` 와 검기 원 rect(28×28) 겹침. 적중 프레임에 검기 소멸 + 폭발 피드백(`runtime_action_router.trigger_feedback(deps, 0.20, 6.0)`, 월담야습 값).

### 등록 표면 (`wall_leap_raid` footprint `b5596b24a` 준용)

| 파일 | 할 일 |
| --- | --- |
| `characters/viper_skill_config.gd` | `SKILL_COSTS["ricochet_slash"] = 180.0`, `SKILL_COLORS`(강철빛 `Color(0.78, 0.86, 0.96)`), `COOLDOWN_SECONDS = 22.0`, `SKILL_DATA` 엔트리(아래), 다국어 오버라이드 블록(`:401-457` 형태)에 EN 임시 문구 |
| `characters/viper_skill_ricochet_slash_runtime.gd` (신규) | 더블탭·0.4초 창·반동·검기 배열·볼 패스 적용·draw·reset·snapshot·`get_actor_draw_context` |
| `characters/viper_skill_runtime.gd` | `ricochet_slash_state` 인스턴스(`:170` 옆), `apply_ricochet_slash_ball_motion`, snapshot/draw context merge(`:426, :435`), `has_visible_effects` 계열 |
| `characters/viper_skill_activation_runtime.gd:24` 뒤 | 활성/발동 호출(위 순서) |
| `characters/viper_skill_visibility_query.gd:133` | `needs_ball_motion_update` 확장 |
| `characters/viper_skill_reset_runtime.gd:6` 옆 | `reset()` |
| `characters/viper_skill_draw_runtime.gd:26` 옆 | `draw_effects(canvas, shake_offset, node_fx_layout)` + perf 라벨 `viper.skill.ricochet_slash` |
| `ball/ball_frame_motion_controller.gd:266` 뒤 | 볼 패스 호출 |
| `characters/runtime_perk_catalog.gd:454` 옆 | `unlock_ricochet_slash` 비급(`tree: "viper_unlock"`, `character_restriction: "viper"`, `unlocks_skill: "ricochet_slash"`, `detail` 은 조작 설명만) |
| `hud/runtime_perk_icon_renderer.gd:270,302,324` | 오브·비급 아이콘 경로 + `"unlock_ricochet_slash": "ricochet_slash"` 별칭 |
| `resources/battle_skill_icon_paths.gd:32` | `"ricochet_slash": "res://assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v1.png"` |
| `hud/smasher_skill_orb_tooltip_renderer.gd:88 VIPER_CONTROL_ROWS` | `[["key","A"],["slash","/"],["key","D"],["accent","더블탭 발동"],["dim","기력 180 소모"]]`, `[["text","검기 적중"],["dim","보스 기절 0.3초 · 넉백"]]`, `[["text","발사 반동"],["dim","0.4초 경직 · 뒤로 밀림"]]` |
| `hud/skill_orb_tooltip_effect_preview_renderer.gd:31,64,173` | 미리보기 플래그·`["sequence", "A,A / D,D"]`·`_draw_viper_ricochet_slash_preview`(절차 드로우: 지그재그 궤적 3점 + 검기 호) |
| `core/language_settings_data.gd` | `wall_leap_raid` 가 등장하는 **18곳 전부**에 대응 항목(로케일별 이름·설명·how_to_use·motion_hint·비급 이름). 이름은 임시(§0 가정) |
| `hud/skill_cutin_overlay_host.gd` | 컷인 **없음**. 상수 추가하지 마라 |
| `tests/viper_ricochet_slash_smoke.gd` (신규) | §3 씰 |

`SKILL_DATA["ricochet_slash"]`:

```
"name": "ricochet_slash", "korean": "반탄검기(가칭)", "cost": 180.0, "cooldown": 22.0,
"description": "칼을 휘둘러 검기를 비스듬히 쏘아 올립니다.\n검기는 벽에 튕기며 날아가 공을 쳐 내고,\n적에게 닿으면 밀쳐 내며 잠시 기절시킵니다.\n발사 반동으로 세린이 뒤로 밀려납니다.",
"description_max_lines": 6,
"how_to_use": "A 또는 D 를 빠르게 두 번 눌러 그 방향으로 발사, 공중에서도 가능",
"motion_hint": "참격 모션으로 검기를 40도 위로 발사하고 반동으로 뒤로 밀림",
"effect_type": "ricochet_slash",
```

한국어 엠대시 금지, 존댓말. `description_max_lines` 는 300px 패널 실측 랩으로 확정.

## 2. 상태 기계 계약 (`viper_skill_ricochet_slash_runtime.gd`)

```
IDLE → (A 또는 D 상승 에지, 직전 같은 키 에지와 간격 ≤ 250ms, 발동 후 200ms 지남,
        장착, 기력 ≥ 180, 쿨 아님, ball_active, 컨트롤 락 아님, 서브 대기 아님,
        활주 busy 아님, _has_viper_attack_motion_active() 아님, chaos_state != "startup",
        월담야습 비활성, 반대 키 미눌림)
SWING(0.4s) → handled. facing = 탭 방향. player_hit_* 컨텍스트(0~0.256s).
      t ≥ 0.096s 첫 프레임: 검기 1발 스폰(플레이어 중심 + facing×52, y 중심−10), 버스트, 참격 사운드,
        반동 시작(v0 = 2×96/0.30 px/s, 선형 감속, 0.30s 에 0), 기력 −180, 쿨 22s 등록.
      매 프레임 current_pos.x += 반동, 클램프. current_pos.y 불변.
      t ≥ 0.4s → IDLE(조작 복귀). 검기는 볼 패스에서 독립적으로 계속 산다.
```

- 검기 배열 엔트리: `{pos, vel, life_frames(96), ball_hit_cooldown, boss_hit(false), trail[]}`. 최대 2발(초과 시 가장 오래된 것 제거).
- 볼 패스 `apply_ricochet_slash_ball_motion` 한 프레임 순서: 이동(`vel × fps_scale`) → `life -= fps_scale` → 좌우 벽(x ≤ 8 → x=8, vx=|vx|; x ≥ width−8 → 대칭) → 공 판정(활성이고 쿨 0) → 보스 판정(미적중일 때) → 소멸 정리(life ≤ 0 또는 y < −40 또는 boss_hit).
- 벽 반사 횟수 제한 없음. **천장 반사 없음**(원본 성격).
- `reset()`: 상태·검기·반동 전부 제거. 라운드 리셋·서브 대기·모달·F5 직접 진입 경로에서 `viper_skill_reset_runtime` 이 이미 `reset` 을 부른다(월담야습과 같은 자리). 검기가 라운드를 넘어 살아남지 않아야 한다(레그 11).
- 통제불능 창 중 다른 초식 입력(W 월영참, S 선풍각, 우클릭 월담야습)은 **버린다**(GRT-050: 미루지 않는다). 창이 끝난 프레임에 남은 에지가 터지면 안 된다.
- 온라인/연습/F5 직접 진입 모드 게이트 없음. 스냅샷(`get_snapshot`) 에 `ricochet_slash_state`, 검기 `pos/vel` 배열, `swing_elapsed` 를 싣는다(월담야습 `get_snapshot :387` 형태).
- RNG: 각도는 고정 40°라 난수 없음. 그 외 표현 난수는 독립 `RandomNumberGenerator`.

## 3. 씰 (`tests/viper_ricochet_slash_smoke.gd`)

값으로 관측한다. 불리언만으로 때우지 마라. 픽스처는 `wall_leap_test_support.gd` 의 deps 빌더를 재사용한다.

1. **더블탭 발동**: D 에지 → 200ms 뒤 D 에지 → SWING, `special_gauge` 500 → 320(스폰 프레임 이후). 300ms 간격 → 발동 없음, 기력 불변. A-D(교대) → 발동 없음이고 쌍영분신 버퍼 길이는 그대로.
2. **동시키 거부**: 두 번째 탭 프레임에 A·D 둘 다 눌림 → 발동 없음.
3. **통제불능**: SWING 0.1~0.39초 사이 좌우 입력·W 에지·S 에지 → `player_pos.x` 는 반동 궤적만 따르고 월영참·선풍각 미발동. 0.4초 직후 프레임에 지연 발동 없음(GRT-050 반증).
4. **반동 궤적**: 발동 x=300, D 탭 → 0.4초 뒤 `player_pos.x == 204 ± 1`(왼쪽으로 96). A 탭 → 396. x=20 에서 A 탭 → 오른쪽 116. x=600(폭 155)에서 D 탭 → 클램프 `x ≥ 0` 유지·`x == 504`. x=5 에서 D 탭 → 0 에서 멈춤.
5. **고도 유지**: 제트팩 offset 120 상태에서 발동 → 0.4초 동안 `player_pos.y` 가 매 프레임 동일, 창 종료 다음 프레임에도 제트팩이 그 offset 에서 이어진다(급락·순간이동 없음).
6. **검기 기하**: 스폰 위치 `(player_center.x + 52·facing, player_center.y − 10)`, `vel ≈ (±11.49, −9.64)` (±0.05), 반경 14 rect 28×28.
7. **벽 반사 무제한**: x=700 에서 D → 1회 반사 뒤 vx 음수, 이후 왼쪽 벽에서 2회째 반사, 두 번 다 `|vx|` 불변·`vy` 불변. y < −40 에서 제거. 96프레임 뒤 미제거 검기 0.
8. **공 타격**: 공을 검기 경로에 두면 적중 프레임에 `ball_vel == normalize(vel) × max(|v|×1.05, 8.415)` (±0.01), `ball_intensity.get_last_hit_by() == "player"`, `player_collision_cooldown ≥ 6`, 기력 +30 은 **1회만**(같은 검기가 12프레임 뒤 다시 겹쳐도 기력 불변). 검기는 소멸하지 않는다.
9. **보스 타격**: 보스 rect 에 검기 → 그 프레임에 검기 제거, `status_effect_state.get_status("boss","stun")` 가 `duration 18`, `knockback_vel` 부호 == vx 부호·크기 12. 같은 검기로 2회 스턴 없음.
10. **비용·쿨**: 발동 시 쿨 22.0 등록, 쿨 중 더블탭 → 무시(버림), 기력 179 → 무시.
11. **리셋**: 검기 비행 중 `reset()`/라운드 리셋 → 검기 0, 상태 IDLE, `player_hit_active` 미출력.
12. **게이트**: 활주 busy·컨트롤 락·서브 대기·월담야습 활성·월영참 모션 중 각각 더블탭 → 미발동(반대 레그: 조건 해제 시 발동).
13. **툴팁 예산**: 300px 패널 랩 줄 수 ≤ `description_max_lines`.
14. **RNG 차분 시드**: 발동·비행·반사·타격이 전역 게임플레이 RNG 를 한 번도 전진시키지 않는다.
15. **모션 컨텍스트**: SWING 0.05초 → `player_hit_frame 1`, `player_hit_side == facing`, `player_hit_lunge_x == 0`; 0.3초 → `player_hit_active` 없음(모션 종료)이지만 SWING 유지.

**반증 (각각 RED 를 실제로 확인하고 로그 인용)**

1. 더블탭 창을 0 → 레그 1 RED
2. 반동을 `player_hit_lunge_x` 로만 바꾸면 → 레그 4 RED
3. handled 창에서 `allow_jetpack_overlay` 를 켜면 → 레그 5 RED
4. 벽 반사에 `bounced` 1회 플래그(원본 방식)를 넣으면 → 레그 7 RED
5. 보스 적중 시 검기를 남기면 → 레그 9 RED
6. 창 종료 시 버퍼를 안 비우면 → 레그 3 RED
7. `needs_ball_motion_update` 확장을 빼면 → 레그 7·8 RED(검기가 움직이지 않음)

## 4. 표현 (런타임 스파인 = Codex, 절차 FX = Claude 후속)

Codex 가 이번 배치에서 하는 표현:

- 베기 모션: `player_hit_*` 컨텍스트(자동). 발사 버스트: 월담야습 `BLADE_BURST_*` 재사용.
- 검기 본체 **임시 최소 표현**: 월담야습 `BLADE_TRAIL_TEXTURE_PATH` 를 진행 방향으로 회전한 `draw_primitive` 4점 쿼드(GRT-066, `draw_colored_polygon` 금지) + 궤적 최근 10점의 잔광. 새 비트맵 생성 금지. 반사 순간 작은 스파크는 `ImpactFlareTextureCache` 재사용.
- 보스 적중 폭발: 월담야습 `_draw_blast_vfx_fallback` 경로 재사용(호스트 생성 금지).
- 오브 아이콘 `viper_ricochet_slash_skill_orb_imagegen_v1.png` + 비급 `viper_ricochet_slash_manual_icon_imagegen_v1.png`: **imagegen 비트맵**(item-generation 스킬 오브 규칙, 기존 세린 오브와 같은 크기·테두리·마스크). 아트 디렉션: **지그재그로 꺾인 은빛 검기 호 하나**, 팔레트는 월영참 보라가 아니라 차가운 강철빛(`Color(0.78, 0.86, 0.96)`), 배경은 세린 오브 공통. 승인 전엔 경로만 등록하고 후보 PNG 는 `docs/art_candidates/viper_ricochet_slash/` 에 올려라.
- 오디오: 참격 사운드는 월담야습 `_play_slash_sound` 재사용, 벽 반사 큐는 기존 공 벽 반사 큐 재사용(신규 없음). 예산 225 확인.

Claude 후속 레인(착지 뒤 별도 handoff): 검기 본체 셰이더(강철 결·잔광), 반사 스파크 파티클, 반동 먼지. `get_actor_draw_context` 가 `swing_elapsed / facing / recoil_ratio / projectiles[{pos, vel, life_ratio}]` 를 안정적으로 내보내면 된다.

## 5. 함정

- ★**표시≠물리**: 반동은 `player_pos.x` 를 움직인다. 모션 lunge 는 0. 렌더 x 와 충돌 x 가 같은 프레임에 같은 값(레그 4).
- ★**두 패스 분리(GRT-018/053)**: 검기 이동·판정은 볼 패스 한 곳에서만. 플레이어 패스에서 검기를 움직이면 공 위치가 한 프레임 낡는다.
- **GRT-019**: 리더에 새 에지를 추가하지 마라. `input_state.left_edge/right_edge` 만 쓴다.
- **GRT-049**: 볼 패스에서 `owner.set("special_gauge", …)` 금지. 결과 딕셔너리로.
- **GRT-050**: 통제불능 창 안의 초식 입력은 버린다. 창 종료 프레임 지연 발동 금지.
- **GRT-037**: 반동 속도 0 근처는 `is_equal_approx` 로 잘라 잔여 없이 멈춘다.
- **GRT-025/026**: 보스는 상태 시스템 넉백만. 위치 직접 대입 금지.
- **GRT-062**: 검기·버스트는 score/serve/reset/cancel 에서 명시 정리.
- **GRT-066**: 검기 쿼드는 `draw_primitive`.
- **공허 GREEN**: 씰은 x·y·vel·기력·검기 수·상태 duration 같은 **결함이 끄는 축의 값**으로 단언한다.
- `git add -A` 금지. 경로 인자 커밋 금지. 후보는 반드시 브랜치에 커밋.

## 6. 게이트

`godot/` 에서:

1. 집중 스모크: `viper_ricochet_slash_smoke`(신규), `wall_leap_slash_facing_smoke`, `wall_leap_ball_passthrough_smoke`, `wall_leap_entry_gate_smoke`, `gaksital_vision_input_exclusivity_smoke`, `perk_fusion_character_skill_edge_smoke`, `runtime_perk_debug_picker_tabs_smoke`, `viper_manual_collection_rebrand_smoke`, 세린 월영참·핵플립·쌍영분신 씰 전수, RNG 차분 시드 씰, 프리웜 씰 전수
2. `./tools/run_headless_load_check.ps1`
3. `./tools/run_warning_scan.ps1 -Paths <접촉 파일>`
4. `git diff --cached --check`
5. **실창 캡처 6장**(760x750, `content_scale_mode` DISABLED): 베기 모션 2프레임째 / 검기 스폰+버스트 순간 / 반동 중(0.25초) / 첫 벽 반사 직후 / 공 타격 순간 / 보스 적중 스턴 별 표시
6. 씰을 추가했으면 `.github/workflows/godot-ci.yml` 과 `godot/tools/run_pre_push_checks.ps1` 을 같은 커밋에서 갱신하고 `comm` 으로 락스텝 증명

## 7. 보고 요구

- 기준 HEAD, 브랜치, 커밋 SHA, 파일별 변경 요약
- 각 반증의 RED 로그 인용
- §0 "관제탑 가정" 5건 중 구현이 다르게 간 것이 있으면 명시
- 기력 +30 을 볼 패스에서 돌려준 방식(어느 키·어느 병합 지점)
- 실창 캡처 6장 경로, 오브·비급 후보 PNG 경로
- 착지 보류/블록 항목은 명시적으로 분리

---

# RS-1 rev1 — 후보 `c0defc65f` 검수 회신 (2026-09-14)

후보 `c0defc65f`(브랜치 `codex/viper-ricochet-slash-20260914`) 위에 이어서 작업하고 새 SHA 를
보고하라. 격리 트리·격리 브랜치·본 트리 편집 금지·착지는 관제탑.

관제탑 독립 재실행(격리 트리, 표준 래퍼): `viper_ricochet_slash_smoke`(464 checks / 0 failures)·
월담야습 4종·비전 독점·비급 입력 감사 = PASS 7/7. 씰 15 레그가 x·y·vel·기력·검기 수·상태
duration 값으로 단언함을 확인. 반증 8건 로그 확인. 캡처 7장 육안 확인. 관제탑 가정 5건 그대로 구현.
기력 +30 경로(볼 패스 결과 → `_apply_viper_motion_result` → snapshot applier `owner.set`)는
GRT-049 준수. 코드는 **통과**. 반송 1건 + 부수 1건.

## R1. 반송: 미생성 아이콘 경로가 실물 없이 배선됨 (매 부팅 경고 2건)

`battle_skill_icon_paths.gd`·`runtime_perk_icon_renderer.gd` 에 등록한 두 경로의 PNG 가 없다.
`project_resource_loader.gd:282` 는 미존재 경로에 `_push_path_warning` 을 부르므로 **매 부팅
"Missing runtime perk icon" 경고 2건**이 난다(부팅 경고 게이트 RED). GRT-004 규칙: 미생성 경로를
배선하지 말고 아트를 같은 슬라이스에 착지시킨다.

**오브·비급 후보 v1 승인**(관제탑 판정: 월담야습 오브와 테두리·남색 바탕·비급 책 구조 일치, 강철빛
지그재그 검기 실루엣이 32px 에서 읽힘. 사용자가 뒤집으면 문자열이 아니라 PNG 만 교체).

- 월담야습 오브·비급과 **같은 규격**으로 납품: 256×256, 같은 마스크·테두리, 같은 이름의
  `_manifest.json`(`viper_wall_leap_raid_skill_orb_imagegen_v1_manifest.json` 형식, `dimensions [256,256]`,
  `runtime_path`, 생성·후처리 기록).
- 목적지는 **코드에 등록한 경로 그대로**: `godot/assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v1.png`,
  `godot/assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v1.png`.
  후보 README 의 비급 목적지(`skills/`)는 오기다. README 를 `perks/` 로 고쳐라.
- `.import` 는 **에디터 포커스 재임포트**로 물질화하고 헤드리스 `--import` 금지(AGENTS 규칙).
  `godot/assets/**/*.png` 는 LFS 라 커밋 블롭은 포인터여야 한다(`git lfs ls-files` 로 두 경로 확인).
- 씰(`viper_ricochet_slash_smoke` 레그 16 추가): 두 등록 경로 `FileAccess.file_exists == true`,
  `ProjectResourceLoader.load_texture` 결과 non-null 이고 `get_size() == (256, 256)`. 반증: 경로 하나를
  존재하지 않는 이름으로 바꾸면 RED.
- 게이트: 격리 트리 `./tools/run_headless_load_check.ps1` 로그에 `Missing runtime perk icon` 0건을
  grep 으로 증명(로그 인용).

## R2. 부수: 증거·후보 PNG 를 LFS 로

후보 커밋의 `docs/art_candidates/viper_ricochet_slash/*.png`(1254px 2장, 3.3MB)와
`docs/qa_evidence/ricochet_slash_20260914/*.png` 가 raw 블롭이다. 이전 배치 관례대로 `.gitattributes` 에

```
docs/qa_evidence/ricochet_slash_20260914/*.png filter=lfs diff=lfs merge=lfs -text
docs/art_candidates/viper_ricochet_slash/**/*.png filter=lfs diff=lfs merge=lfs -text
```

를 추가하고 해당 파일을 다시 add 해 포인터로 만든다(브랜치 이력 재작성 불필요, 새 커밋으로).

## R3. 착지 메모 (Codex 작업 아님, 관제탑이 처리)

- `viper_air_blade_venom_edge_fallback_smoke` RED 3건은 본 트리 기준선에서 같은 3오류로 재현했다.
  별건이며 착지 판단에서 제외.
- `battle_transition_texture_prewarm_controller_owner_smoke` 는 본 트리 GREEN. 격리 트리 환경(LFS
  미실물화) 원인으로 분류.
- 검기 임시 표현(`draw_line` 잔광, 월담야습 주황 폭발 폴백, 얇은 트레일 쿼드)은 지시문 §4 대로
  Claude 후속 레인이 셰이더·파티클로 교체한다. 사용자 실플레이 시각 판정은 그 뒤에 받는다.
- `_presentation = WallLeap.new()` 로 월담야습 비공개 멤버를 빌려 쓰는 결합은 착지 허용. 후속 레인에서
  표현 소유자를 분리할 때 정리.

## R4. 게이트·보고

rev1 접촉 파일 warning scan, `viper_ricochet_slash_smoke`(레그 16 포함)·`wall_leap_slash_facing_smoke`·
`perk_fusion_character_skill_edge_smoke`, 격리 트리 headless load(경고 0 grep 인용),
`git diff --cached --check`, `git lfs ls-files` 4경로 인용, 반증 RED 로그 1건 인용. 새 SHA 보고.

---

# RS-2 — 실플레이 1차 피드백 4건 (사용자 결정 2026-09-14, 착지 `21de85405` 뒤)

기준선: 본 트리 `15fec2517` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs2-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
기존 게이트 트리 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`(15fec2517, porcelain 0) 재사용.

## 사용자 결정 (확정값, §0 표를 덮어쓴다)

| 항목 | 이전 | 확정 |
| --- | --- | --- |
| 검기 속도 | 15 px/frame | **19.5 px/frame**(+30%). `vel = (±19.5cos40°, −19.5sin40°) ≈ (±14.94, −12.53)` |
| 쿨타임 | 22초 | **10초** |
| 기력 소모 | 180 | **120** |
| 검기 표현 | 강철빛, 트레일 쿼드 92×40 | **붉은 빛, 더 크게**(아래 임시 표현 규격) |

수명 96프레임·반경 14·반사·공/보스 판정·반동·0.4초 창은 **불변**.

## 1. 상수·등록 표면 (`viper_skill_ricochet_slash_runtime.gd` / `viper_skill_config.gd`)

- `PROJECTILE_SPEED := 19.5`.
- `viper_skill_config.gd`: `SKILL_COSTS["ricochet_slash"] = 120.0`, `COOLDOWN_SECONDS = 10.0`, `SKILL_DATA` 의 `cost 120.0`·`cooldown 10.0`.
- 툴팁 행 `smasher_skill_orb_tooltip_renderer.gd:94` 의 `["dim", "기력 180 소모"]` → `"기력 120 소모"`. 이 키는
  `language_settings_data.gd` 에 **없다**(180 만 6 로케일에 있음, `:2990/3719/4448/5177/6315/7004`). 같은 6곳 옆에
  `"기력 120 소모"` 항목을 추가하라(EN `Costs 120 Energy`, ZH `消耗120能量`, JA `気力120消費`, ES `Cuesta 120 de energía`,
  PT `Custa 120 de energia`, RU `Стоимость: 120 энергии`). 기존 180 항목은 월담야습이 쓰므로 지우지 마라.
- 비급 `unlock_ricochet_slash` detail·설명 문구에는 숫자가 없으니 손대지 마라.

## 2. 임시 표현 규격 (Codex 범위 = 기존 비트맵의 틴트·배율. 셰이더 검기는 Claude 후속 그대로)

`viper_skill_ricochet_slash_runtime.gd draw_effects`:

- 색 상수 `STEEL` 을 유지하되(오브 색·config `SKILL_COLORS` 는 그대로), 검기 본체 전용 `BLADE_TINT := Color(1.0, 0.34, 0.26)`
  와 잔광 전용 `TRAIL_TINT := Color(1.0, 0.22, 0.18)` 을 추가한다. 트레일 쿼드·버스트·스파크·잔광 선은 전부 이 붉은
  계열로 그린다. 오브·툴팁·`SKILL_COLORS` 는 바꾸지 마라(사용자 요청은 검기 자체).
- 트레일 쿼드 `along −76/+16, across ±20` → **`along −122/+26, across ±32`**(1.6배). 텍스처 소스 rect 는 그대로.
- 잔광 선 폭 3 → 5, 알파 0.35 → 0.5. 반사 스파크 반경 18 → 26.
- 발사 버스트 `lerpf(0.72, 1.12, ratio)` → `lerpf(0.9, 1.4, ratio)`.
- 판정 반경(`PROJECTILE_RADIUS 14`)은 **바꾸지 않는다**. 그림만 커진다.
- 캡처 3장: 스폰 버스트 / 첫 벽 반사 직후 / 공 타격 순간(760x750, content scale DISABLED). 기존 QA 도구
  `ricochet_slash_windowed_qa.gd` 의 프레임 그대로.

## 3. 씰 갱신 (`viper_ricochet_slash_smoke.gd`)

값이 바뀌는 레그를 새 확정값으로 다시 쓴다. 불리언으로 때우지 마라.

- 레그 1: 기력 500 → **380**(스폰 프레임 이후). 레그 10: `get_cooldown_total_seconds == 10.0`, 기력 **119** 거부·**120** 허용.
- 레그 6: `vel ≈ (±14.94, −12.53)` (±0.05).
- 레그 7: 첫 벽 x 752 유지, 반사 뒤 `vx == −14.94`, 두 번째 `+14.94`, `vy == −12.53` 불변. 수명 96프레임 소멸 유지.
- 레그 8: `ball_vel == normalize(vel) × max(|v|×1.05, 8.415)` 는 방향 벡터만 바뀌므로 기대값을 새 vel 로 재계산.
- 레그 12: 기력 게이트 경계 119/120.
- 반증 3건: `PROJECTILE_SPEED` 15 로 되돌리면 레그 6·7 RED / 비용 180 으로 되돌리면 레그 1 RED / 쿨 22 로 되돌리면 레그 10 RED.
- 툴팁 예산(레그 13)은 문구 길이 불변이라 그대로.

## 4. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`wall_leap_slash_facing_smoke`·`perk_fusion_character_skill_edge_smoke`·
`viper_manual_collection_rebrand_smoke`, `./tools/run_headless_load_check.ps1`, `git diff --cached --check`, 캡처 3장,
반증 RED 로그 3건 인용, 새 SHA 보고. 로케일 6곳 추가는 `git diff --numstat` 로 +6 만 증명.

---

# RS-3 — 실플레이 2차 피드백 4건 (사용자 결정 2026-09-14, 착지 `2ad92e548` 뒤)

기준선: 본 트리 `2ad92e548` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs3-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
게이트 트리 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`(2ad92e548, porcelain 0) 재사용.

## 사용자 결정 (확정값)

| 항목 | 이전 | 확정 |
| --- | --- | --- |
| 검기 속도 | 19.5 px/frame | **25.35 px/frame**(+30%). `vel ≈ (±19.42, −16.29)` |
| 쿨타임 | 10초 | **7초**(정정 2026-09-14, 최초 9초) |
| 기력 소모 | 120 | **90**(정정 2026-09-14, 최초 80) |
| 초식 오브 아이콘 | 강철빛 검기 v1 | **붉은 검기로 다시 그린다**(v2) |

수명 96·반경 14·반사·반동·0.4초 창·임시 검기 표현(RS-2 붉은 틴트) 불변.

## 1. 상수·툴팁

- `PROJECTILE_SPEED := 25.35`. `SKILL_COSTS 90.0`, `COOLDOWN_SECONDS 7.0`, `SKILL_DATA cost 90.0 / cooldown 7.0`.
- 툴팁 행 `["dim", "기력 120 소모"]` → `"기력 90 소모"`. 이 키도 `language_settings_data.gd` 에 **없다**. RS-2 에서 넣은
  `"기력 120 소모"` 6곳 옆에 `"기력 90 소모"` 를 추가(EN `Costs 90 Energy`, ZH `消耗90能量`, JA `気力90消費`,
  ES `Cuesta 90 de energía`, PT `Custa 90 de energia`, RU `Стоимость: 90 энергии`). 120 키는 이제 참조가 없어지므로
  **6곳 모두 제거**(RS-2 가 반탄 검기 전용으로 만든 키. `rg "기력 120 소모"` 가 0건임을 보고서에 인용).
- 벽 반사 클램프(margin 8)는 한 프레임 이동 19.42px 로도 터널링 없음(벽 판정은 위치 기준). 변경 없음.

## 2. 오브 아이콘 v2 (imagegen 비트맵 = Codex 레인)

- 생성: `.claude/skills/item-generation/SKILL.md` 오브 규칙. **v1 오브를 참조 이미지로 넣고 구도·테두리·남색 바탕·
  지그재그 궤적은 유지한 채 검기 색만 붉은 빛으로**(런타임 임시 표현 `BLADE_TINT (1.0, 0.34, 0.26)` 과 같은 계열,
  주홍~진홍 그라데이션, 바깥으로 붉은 발광). 보라·글자 금지, 바깥 투명. 32px 에서 붉은 지그재그가 읽혀야 한다.
- 비급 아이콘도 같은 문양을 쓰므로 **표지 문양만 같은 붉은 검기로 v2**(책 구조·금색 장정·빈 표찰 유지). 관제탑 가정:
  사용자는 "초식 아이콘" 만 말했지만 비급 표지가 강철빛으로 남으면 짝이 안 맞는다. 사용자가 거부하면 비급은 v1 유지.
- 납품: 새 파일 `viper_ricochet_slash_skill_orb_imagegen_v2.png` / `viper_ricochet_slash_manual_icon_imagegen_v2.png`
  (256×256, 같은 마스크·규격, `_manifest.json`, 에디터 포커스 재임포트 `.import`, LFS 포인터). **v1 파일·`.import`·manifest 는
  삭제**하고 등록 경로 5곳(`battle_skill_icon_paths.gd`, `runtime_perk_icon_renderer.gd` 2곳, `prepare_ricochet_slash_icons.ps1`,
  `ricochet_slash_editor_import/plugin.gd`, `run_ricochet_slash_editor_import.ps1`)을 v2 로. 실행 중 세션은 v1 을 들고 있을 수
  있으니 버전 파일 교체(제자리 덮어쓰기 금지).
- 후보 원본(1254px)은 `docs/art_candidates/viper_ricochet_slash/` 에 v2 이름으로 두고 README 갱신. 관제탑이 착지 전 육안
  승인한다(반송 가능).
- 씰 레그 16 은 등록 경로를 읽으므로 자동으로 v2 를 검사한다. `rg viper_ricochet_slash_.*_v1` 0건을 보고서에 인용.

## 3. 씰 갱신

레그 1: 기력 500 → **410**. 레그 10: 쿨 **7.0**, 기력 89 거부·90 허용. 레그 6: `vel ≈ (±19.42, −16.29)` (±0.05).
레그 7: 반사 뒤 `∓19.42`, `vy −16.29`. 레그 8: 기대 벡터 재계산. 레그 12: 89/90.
반증 3건: 속도 19.5 / 비용 120 / 쿨 10 으로 되돌리면 각각 RED.

## 4. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`wall_leap_slash_facing_smoke`·`perk_fusion_character_skill_edge_smoke`·
`runtime_perk_debug_picker_tabs_smoke`, `./tools/run_headless_load_check.ps1`(`Missing runtime perk icon` 0건 grep 인용),
`git diff --cached --check`, `git lfs ls-files` 로 v2 두 경로 포인터 확인, 아이콘 32/96px 비교 캡처 1장(v1 옆 v2), 반증 RED 로그 3건,
새 SHA 보고.

## 5. 정정 (2026-09-14, 사용자 결정 2차)

RS-3 발행 직후 사용자가 두 값을 바꿨다: **쿨타임 9초 → 7초, 기력 80 → 90**. 위 표·§1·§3 은 정정값으로 이미
고쳐 두었다. 이미 80/9 로 작업을 시작했다면 90/7 로 바꾸고 씰(레그 1 410·레그 10/12 89/90·쿨 7.0)과 툴팁 키
(`"기력 90 소모"` 6 로케일, 80 키를 만들었다면 제거)를 맞춘 뒤 커밋하라. 속도 25.35·아이콘 v2 는 그대로.

---

# RS-4 — 실플레이 3차 피드백 4건 (사용자 결정 2026-09-14, 착지 `1101d6764` 뒤)

기준선: 본 트리 `1101d6764` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs4-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
게이트 트리 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`(1101d6764, porcelain 0) 재사용.

## 사용자 결정 (확정값)

| 항목 | 이전 | 확정 |
| --- | --- | --- |
| 검기 속도 | 25.35 px/frame | **27.885 px/frame**(+10%). `vel ≈ (±21.36, −17.92)` |
| 공 타격 | 검기 진행 방향으로 속도 재설정(공이 검기보다 느려 검기가 앞서 나감) | **공이 검기에 딸려간다**: 접촉 뒤 일정 시간 검기 앞에 붙어 같이 밀려가다가 검기 속도로 풀려남 |
| 보스 넉백 | `knockback_vel 12` | **16.8**(+40%, 18프레임·감쇠 0.92·threshold 0.3 그대로 → 거리 +40%) |
| 보스 스턴 | 18프레임(0.3초) | **27프레임**(0.45초, +50%) |

## 1. 공 딸려가기(carry) 계약 (`viper_skill_ricochet_slash_runtime.gd apply_ball_motion`)

- 접촉 프레임(기존 판정: 원 반경 14 + 공 반경, `ball_hit_cooldown 0`)에 **carry 시작**: 검기 엔트리에
  `carry_frames_left := CARRY_FRAMES (18.0)`, `carrying := true` 를 캡처한다(GRT-018: 볼 패스에서만 캡처·감소).
- carry 중 매 볼 패스 프레임: 검기 이동·벽 반사를 먼저 처리한 뒤 **공 위치를 검기에 붙인다**:
  `ball_pos = projectile.pos + normalize(vel) × (PROJECTILE_RADIUS + ball_radius − 2)`,
  `ball_vel = projectile.vel`(px/frame, 검기와 동일). 결과에 `"ball_pos"`, `"ball_vel"`, `"skip_ball_motion_step": true`
  를 넣어 공의 자체 이동 스텝을 건너뛴다(혼천흑창 흑점이 쓰는 같은 플래그. `_apply_viper_motion_result` 가 `ball_pos`·
  `skip_ball_motion_step` 을 이미 병합한다). 검기가 벽에서 반사되면 공도 같이 방향을 바꾼다(공 자체 벽 판정은 skip 으로
  꺼지므로 검기 clamp 만이 위치를 정한다. 공 반경만큼 안쪽으로 clamp 해 공이 벽 밖으로 나가지 않게 한다).
- **해제 조건**(먼저 오는 것): `carry_frames_left ≤ 0` / 검기 소멸(수명·y<−40·보스 적중) / 보스 패들 rect 와 공 rect 가
  겹침(그 프레임엔 붙이지 않고 즉시 풀어 일반 보스 충돌이 처리하게 둔다) / `ball_active` false·라운드 리셋.
  해제 프레임: `ball_vel = normalize(vel) × min(|vel|, RELEASE_SPEED_CAP 30.0)`, `skip_ball_motion_step` 을 **같은 프레임에
  false 로 명시**해 다음 프레임부터 공이 스스로 간다(플래그를 남겨두면 공이 멈춘다. GRT-018/050 류).
- 해제 뒤 공 속도 상한: 기존 `runtime.blade_hit_speed_cap_active = 30.0` 을 세팅해 `_get_viper_blade_speed_cap` 레인을 탄다
  (월영참 40·혈영참 50 과 같은 경로, 패들 접촉 시 `clear_blade_hit_speed_cap` 으로 자연 해제). 일반 상한 26 보다 큰 값이라
  이 세팅이 없으면 첫 프레임에 26 으로 깎인다.
- carry 중 **한 번만** `ball_intensity.register_hit("player")`·`player_collision_cooldown ≥ 6`·기력 +30(기존 1회 규칙). carry 종료 뒤
  같은 검기가 다시 공과 겹치면 `ball_hit_cooldown 12` 규칙 그대로 재carry 가능(벽 반사 뒤 되돌아오는 공).
- 검기 하나가 공을 물고 있을 때 두 번째 검기는 그 공을 잡지 못한다(`carrying` 검기가 있으면 다른 검기의 공 판정 skip).
- 보스 적중은 carry 중에도 기존대로(검기 소멸 → 그 프레임 해제). 스턴·넉백 값은 §2.
- 표현: carry 중 공 뒤에 붉은 잔광이 이미 검기 트레일로 그려지므로 추가 표현 없음(Claude VFX 후속 범위).

## 2. 보스 상태 값

`apply_status("boss", "stun", 27.0, {"knockback_vel": ±16.8, "knockback_frames": 18.0, "knockback_decay_per_frame": 0.92,
"knockback_stop_threshold": 0.3, ...})`. 상수화: `BOSS_STUN_FRAMES := 27.0`, `BOSS_KNOCKBACK_VEL := 16.8`.

## 3. 씰 갱신·추가

- 레그 6/7: `vel ≈ (±21.36, −17.92)`(±0.05), 반사 뒤 `∓21.36`.
- 레그 8 재작성(carry): 접촉 프레임 → `ball_pos == proj.pos + dir×(14 + r − 2)`(±0.5), `ball_vel == proj.vel`, 결과
  `skip_ball_motion_step == true`, `last_hit_by == "player"`, 기력 +30 1회. 이후 17프레임 동안 매 프레임 공이 검기와 같은
  오프셋을 유지(벽 반사 1회 포함: 반사 프레임에 공 vx 부호도 바뀜, 공 x ∈ [r, width−r]). 18프레임째 해제:
  `ball_vel == normalize(vel)×min(|vel|, 30)`, `skip_ball_motion_step == false`, `runtime.get_blade_hit_speed_cap() == 30.0`,
  이후 프레임에 공이 스스로 이동(`ball_pos` 가 검기 오프셋에서 벗어남). 검기는 소멸하지 않음.
- 레그 8b: carry 중 보스 rect 겹침 → 그 프레임 해제(skip false)·공 위치 미보정. 레그 8c: carry 중 라운드 리셋 → 검기 0·
  skip 플래그 남지 않음(`scene`/스냅샷에 true 잔존 없음). 레그 8d: 두 검기 동시 존재 시 한 검기만 공을 문다.
- 레그 9: `duration 27`, `knockback_vel == ±16.8`.
- 반증 4건: 속도 25.35 로 → 6·7 RED / `skip_ball_motion_step` 을 안 넣으면 → 8 RED(공이 이중 이동) / 해제 프레임에 skip false 를
  안 쓰면 → 8 RED(공 정지) / 스턴 18·넉백 12 로 → 9 RED.
- 캡처 3장: carry 중(접촉 +8프레임) / carry 중 벽 반사 직후 / 해제 직후.

## 4. 함정

- **GRT-018**: carry 카운터는 볼 패스에서만 감소. 플레이어 패스(`try_update_or_activate`)에서 건드리지 마라.
- **GRT-049**: 공 위치·속도는 결과 딕셔너리로만. `owner.set` 금지.
- **GRT-050 류 플래그 잔존**: `skip_ball_motion_step` 은 해제 프레임에 false 를 **명시**한다. 혼천흑창 `chaos_ball_motion_owned`
  주석(`viper_skill_runtime.gd:253`)이 같은 함정을 기록하고 있다.
- 검기가 공을 물고 보스 라인까지 올라가면 사실상 확정 슈팅이다. 18프레임(≈0.3초, 상승 약 320px) 상한과 보스 rect 즉시 해제가
  그 균형 장치이니 상수만 바꾸고 조건은 빼지 마라.

## 5. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`viper_chaos_spear_*` 씰(같은 skip 플래그 공유)·`wall_leap_slash_facing_smoke`·
`perk_fusion_character_skill_edge_smoke`, `./tools/run_headless_load_check.ps1`, `git diff --cached --check`, 캡처 3장, 반증 RED 4건,
새 SHA 보고.

---

# RS-5 — 공 딸려가기를 "물리적 밀기" 로 (사용자 결정 2026-09-14, 착지 `4667a1a04` 뒤)

기준선: 본 트리 `4667a1a04` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs5-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
게이트 트리 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`(4667a1a04, porcelain 0) 재사용.

## 사용자 결정

검기파가 공을 **100% 붙잡아 끌고 가지 않는다.** 공은 검기에 **밀려서** 가고, 물리적으로 살짝 어긋나면
(비스듬히 맞았거나 벽 반사에서 엇갈리면) **중간에 이탈**할 수 있어야 한다. 정면으로 정확히 맞은 공은 지금처럼
끝까지 밀려가고, 빗맞은 공은 옆으로 미끄러지다 검기 앞면을 벗어나면 그 순간 속도로 튀어 나간다.

## 1. 모델 교체: 고정 부착(RS-4) → 접촉 밀기(push contact)

`viper_skill_ricochet_slash_runtime.gd apply_ball_motion` 의 carry 블록을 다음으로 바꾼다. **`skip_ball_motion_step`
은 더 이상 쓰지 않는다**(공은 자기 스텝으로 움직이고, 검기는 매 프레임 겹침만 밀어낸다).

- 볼 패스 순서(실측): `apply_viper_chaos_spear`(우리 훅, `ball_update_controller.gd:81`) → `apply_ball_speed_limits`(`:146`)
  → `step_motion`(`:153`, 공 이동·벽·패들). 즉 훅에서 정한 `ball_pos/ball_vel` 은 상한 적용 뒤 공 스텝으로 움직인다.
- 접촉(capture) 조건은 RS-4 그대로(원 반경 14 + 공 반경, `ball_hit_cooldown 0`, 다른 검기가 밀고 있지 않음). capture 프레임에
  `register_hit("player")`·`player_collision_cooldown ≥ 6`·기력 +30(1회)·`runtime.blade_hit_speed_cap_active = 30.0`
  (**capture 시점에 세팅**. 상한이 훅 뒤·스텝 앞에서 적용되므로 release 때 세팅하면 밀리는 동안 26 으로 깎여 검기가 공을 앞지른다).
- 밀기 프레임(`carrying` 이고 `carry_frames_left > 0`):
  ```
  n = normalize(ball_pos - proj.pos)          # 접촉 법선(검기 중심 → 공 중심)
  d = normalize(proj.vel)                     # 검기 진행 방향
  if dot(n, d) < cos(70°) or |ball_pos - proj.pos| > R + r + 6:   # 앞면을 벗어났거나 접촉이 끊김
      release (공 속도 그대로, 덮어쓰지 않음)                     # = 이탈
  else:
      t = n.orthogonal()
      v_n = max(dot(ball_vel, n), dot(proj.vel, n))               # 법선 방향은 검기가 밀어 준다
      v_t = dot(ball_vel, t)                                       # 접선 방향은 공이 가진 것을 보존(미끄러짐의 원천)
      ball_vel = n * v_n + t * v_t
      ball_pos = proj.pos + n * (R + r)                            # 겹침만 밀어냄(법선 방향으로만 보정)
      결과: {"ball_pos", "ball_vel"}  (skip 플래그 없음)
  ```
  정면(n ≈ d, v_t ≈ 0)이면 공은 검기 앞에 그대로 머문다. 빗맞으면 n 이 d 에서 기울어 v_n 이 검기 속도보다 작아지고
  접선 성분이 남아 매 프레임 각도가 커지다가 70° 를 넘는 순간 이탈한다. 벽 반사에서 검기(`x` clamp 8)와 공(자기 벽 반사,
  반경 14)이 한 프레임 엇갈리면 같은 식으로 이탈할 수 있다. **이게 의도된 "가끔 이탈"이다. 보정 계수·자석 효과를 넣지 마라.**
- `carry_frames_left` 18 상한·보스 rect 접촉 시 해제·검기 소멸 시 해제·라운드 리셋 폐기는 RS-4 그대로. 만료/보스/소멸 해제는
  RS-4 처럼 `normalize(vel)×min(|vel|, 30)` 을 쓰고, **이탈 해제는 공 속도를 덮어쓰지 않는다**(그 순간 속도로 튀어 나감).
- RS-4 의 `_carry_release_pending`/`consume_ball_release`/조기 반환 경계 적용은 만료·보스·소멸 해제용으로 유지. 이탈은 훅
  안에서 즉시 끝나므로 pending 을 만들지 않는다. 혼천흑창 우선권·`is_ball_unavailable` 의 skip 우회는 skip 을 안 쓰게 되면
  제거하되, 흑점 보유 중 capture 금지는 유지.
- `ball_impact_boost 1.0` 결과 키 유지.

## 2. 씰 (`viper_ricochet_slash_smoke.gd` 레그 8 재작성)

- 8a **정면 밀기**: 공을 검기 진행선 위(접선 오프셋 0)에 두고 접촉 → 18프레임 동안 매 프레임 `|ball_pos − proj.pos| == 14 + r`(±0.5),
  `dot(normalize(ball_pos − proj.pos), d) ≥ 0.99`, `|ball_vel| ≤ 30`, `skip_ball_motion_step` 키 **없음**. 18프레임째 만료 해제
  `ball_vel == normalize(vel)×min(|vel|, 30)`. 스텝 뒤 공이 실제로 검기 앞을 유지(공 스텝이 돌아간 뒤 측정).
- 8b **빗맞음 이탈**: 공을 접선 방향 18px 오프셋으로 접촉 → 18프레임 이전에 `carrying == false` 가 되고, 그 프레임의 공 속도
  접선 성분 부호가 오프셋 부호와 같으며 `|ball_vel|` 이 해제 직전 프레임 값과 같다(덮어쓰기 없음). 이탈 프레임 번호를 로그에 인용.
- 8c **벽 엇갈림**: 검기가 우측 벽까지 4프레임 남은 지점에서 정면 접촉 → 반사 뒤 공 x ≥ r 이고 벽 안쪽에 있으며, 이탈하든 유지하든
  `carrying` 이 결정적(같은 입력 두 번 실행 시 같은 결과)이다. 어느 쪽인지 로그에 인용.
- 8d 보스 rect 접촉 해제·8e 라운드 리셋 폐기·8f 한 검기만 밀기·8g 상한 30 이 capture 프레임부터 활성(`get_blade_hit_speed_cap() == 30`
  이 capture 프레임에 이미 true). 8h 혼천흑창 흑점 보유 중 capture 금지.
- 반증 3건: 접선 보존을 빼고 `ball_vel = n × v_n` 만 쓰면 → 8b RED(영원히 안 이탈) / 상한 세팅을 release 로 옮기면 → 8a RED
  (밀리는 동안 26 으로 깎여 거리 조건 깨짐) / 70° 앞면 조건을 빼면 → 8b RED.
- 캡처 3장: 정면 밀기 +8프레임 / 빗맞음 이탈 직후 / 벽 반사 직후.

## 3. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`chaos_spear_hit_release_smoke`·`chaos_spear_port_smoke`·
`wall_leap_ball_passthrough_smoke`·`perk_fusion_character_skill_edge_smoke`, `./tools/run_headless_load_check.ps1`,
`git diff --cached --check`, 캡처 3장, 반증 RED 3건, `rg skip_ball_motion_step scripts/characters/viper_skill_ricochet_slash_runtime.gd`
0건 인용, 새 SHA 보고. 원장(`docs/godot_module_ownership_ledger.md`) RS-4 문단의 skip 설명을 밀기 모델로 고쳐라.

## 4. 추가 (2026-09-14, 사용자 결정 2차): 보스 넉백 거리 +50%

`BOSS_KNOCKBACK_VEL 16.8 → 25.2`(+50%). 18프레임·감쇠 0.92·threshold 0.3 은 그대로라 거리도 +50%
(감쇠 합 ≈ 9.7 → 약 163px → 244px, 벽 클램프는 상태 시스템이 처리). 스턴 27프레임 불변.
씰 레그 9: `knockback_vel == ±25.2`. 반증 +1: 16.8 로 되돌리면 레그 9 RED. 같은 커밋에 포함하라.


---

# RS-6 — 검기 판정을 그림에 맞춘다: 캡슐 판정 + 스윕 + 이탈 쿨 단축 (사용자 결정 2026-09-14, 착지 `b599abda6` 뒤)

기준선: 본 트리 `60513ec64` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs6-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
게이트 트리 `E:/claude_tmp/bosspong_sound_gate_db055c3e1`(b599abda6, porcelain 0) 를 기준 HEAD 로 옮겨 재사용.
RS-FX-1(Claude, `claude/viper-ricochet-slash-fx-20260914`)과 병행. 둘 다 `viper_skill_ricochet_slash_runtime.gd` 를
만지므로 이 배치는 **판정 블록(`apply_ball_motion` 의 capture·boss 판정)과 상수만** 접촉하고 `draw_effects`/컨텍스트는
건드리지 마라(관제탑이 3-way 로 합친다).

## 0. 증상과 원인 (관제탑 실측)

"검기와 공이 눈으로는 만났는데 안 맞는다."
1. 판정 = 검기 중심 반경 14 원(`:197`, 공 반경 합 약 28.3px). 그림 = 중심 기준 뒤 122·앞 26·좌우 ±32 쿼드(`:340`).
   보이는 칼날 148px 중 앞쪽 28px 만 판정이 있다(RS-2 에서 그림만 1.6배).
2. 터널링: 검기 27.885px/frame, 판정 지름 ≈ 28px. 공이 마주 오면 상대 이동 50px+/frame 이라 어느 프레임에도 원이 안 겹칠 수 있다.
   판정이 "이번 프레임 위치의 원" 1회뿐(스윕 없음).
3. 이탈 뒤 `ball_hit_cooldown 12`(`_end_push_contact :281`)라 빗맞아 1~2프레임에 빠진 공 위에 검기가 겹쳐 있어도 0.2초간 판정 없음.

## 1. 확정 계약

| 항목 | 이전 | 확정 |
| --- | --- | --- |
| 공 판정 형태 | 중심 원 r=14 | **캡슐**: 축 = 진행 방향 `d`, 앞끝 `pos + d×26`, 뒤끝 `pos − d×80`(그림 꼬리의 2/3), 반지름 **22** (+ 공 반경) |
| 스윕 | 없음 | 이전 프레임 캡슐과 현재 캡슐 사이를 **쓸어서** 검사(아래 §2) |
| 이탈 쿨 | 12프레임 | **4프레임**(`_end_push_contact`). capture 직후 쿨(같은 프레임 재포착 방지)은 유지 |
| 보스 판정 | 중심 28×28 rect | 같은 **캡슐**을 보스 rect 와 검사(캡슐 축 세그먼트-rect 거리 ≤ 22). 스윕 동일 |
| 접촉점/밀기 법선 | 검기 중심 기준 | **캡슐 축 위 최근접점** 기준(`closest = segment_closest_point(back, front, ball_pos)`, `normal = normalize(ball_pos − closest)`, 접촉 반경 = 22 + r). 밀기 수식(법선만 밀고 접선 보존, 70° 앞면, 거리 슬랙 6, 18프레임)은 그대로 |

수치가 후해지는 쪽이 의도다(원본은 반경 14 였지만 그림이 148px 이므로 그림 기준이 사용자 결정).

## 2. 스윕 규칙

- 검기 엔트리에 `prev_pos`(이동 전 위치)를 둔다(이미 `contact_pos` 로 들고 있다면 그것).
- capture 검사 = 다음 중 하나라도 참:
  (a) 현재 캡슐(`pos` 기준)과 공 원 겹침,
  (b) 이전 캡슐(`prev_pos` 기준)과 **공의 이전 위치**(`context.previous_ball_pos`, 없으면 `ball_pos − ball_vel×step`) 겹침,
  (c) 검기 축 앞끝의 이동 세그먼트 `[prev_pos + d×26, pos + d×26]` 와 공 이동 세그먼트 `[prev_ball, ball_pos]` 의
      최근접 거리 ≤ 22 + r (세그먼트-세그먼트 거리, 같은 프레임 시계).
  (a)/(b)/(c) 어느 것으로 잡혔든 밀기 시작은 **현재 프레임 위치**(RS-5 의 같은-시점 규칙)로 한다.
- 보스 스윕: 캡슐 축의 이동(이전 앞끝→현재 앞끝 세그먼트를 포함한 볼록 껍질 대신) = 이전 캡슐 ∪ 현재 캡슐 ∪ 앞끝 이동
  세그먼트(반경 22)와 보스 rect 검사. 벽 반사 프레임은 반사 전 위치까지만(clamp 뒤 위치를 `pos` 로).
- 벽 반사 프레임에 (c) 세그먼트가 벽을 관통하는 형태가 되지 않게 `prev_pos → 반사점 → pos` 두 세그먼트로 나눈다.

## 3. 씰 (`viper_ricochet_slash_smoke.gd`)

- 레그 6c **캡슐 꼬리 판정**: 공 중심을 검기 중심에서 `−d×70 + n×20`(꼬리 안, 반경 22+r 이내)에 두면 capture, `−d×100`(꼬리 밖)이면 미capture. `+d×30`(앞끝 밖 4px)이면 미capture, `+d×20` 이면 capture.
- 레그 6d **터널링**: 공을 검기 진행선 위 반대 방향 26px/frame 으로 마주 오게 놓고 두 원이 어느 프레임에도 안 겹치는 시작 위상(정수 프레임 사이에 교차)으로 배치 → RS-5 코드에서는 미capture 였음을 반증 로그로, 새 코드에서는 capture. 스윕 (c) 로 잡힌 프레임 번호 인용.
- 레그 6e **재포착**: 접선 18px 빗맞음 → 이탈 프레임 `f`; 공을 다시 캡슐 안에 두면 `f+4` 에 재capture(`f+3` 은 아님).
- 레그 9b **보스 캡슐**: 보스 rect 가 검기 중심에서 `−d×60` 꼬리에만 걸치는 배치 → boss_hit·스턴 27·넉백 ±25.2. `−d×100` 이면 미적중.
- 레그 8 (정면 유지·빗맞음 이탈·벽 엇갈림·상한·흑점)은 접촉점이 캡슐 최근접점으로 바뀌어도 **값이 그대로**여야 한다(정면 배치에서는 최근접점 = 앞끝 축이라 법선 동일). 바뀌면 이유를 보고서에 적어라.
- 반증 4: 캡슐을 원 r=14 로 되돌리면 6c RED / 스윕 (c) 제거 → 6d RED / 이탈 쿨 12 로 → 6e RED / 보스 판정을 28×28 rect 로 → 9b RED.
- 캡처 2장: 꼬리로 공을 잡는 순간 / 마주 오는 공을 스윕으로 잡은 프레임(이전·현재 캡슐 윤곽을 QA 오버레이로).

## 4. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`chaos_spear_hit_release_smoke`·`wall_leap_ball_passthrough_smoke`·
`perk_fusion_character_skill_edge_smoke`, `./tools/run_headless_load_check.ps1`, `git diff --cached --check`, 캡처 2장, 반증 RED 4건,
`draw_effects`·`get_actor_draw_context` 무변(`git diff` 헝크가 판정 블록·상수·`_end_push_contact`·QA 도구·씰에만 있음을 인용), 새 SHA 보고.

---

# RS-7 — 발동 게이트 완화 3건 + 옆면 접촉 튕김 (사용자 실플레이 4차, 2026-09-14, 착지 `42897f441` 뒤)

기준선: 본 트리 `6e0e9be34` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs7-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
경량 트리 `E:/codex_tmp/bosspong_ricochet_rs6_20260914`(HEAD 42897f441, porcelain 0) 를 기준 HEAD 로 옮겨 재사용.
RS-FX-2(Claude, 칼날 그림 롤백)와 병행. **이 배치는 `try_update_or_activate`/`_can_enter`/`is_ball_unavailable`/`apply_ball_motion`
의 capture 블록만 접촉**하고 `draw_effects`·`sync_fx_host`·`get_actor_draw_context`·FX 호스트는 건드리지 마라(관제탑 3-way).

## 사용자 결정

| # | 항목 | 확정 |
| --- | --- | --- |
| 1 | 활주 직후 후딜 중 발동 | **허용**(풍운천선무 준용). 활주 비행 중은 계속 금지 |
| 2 | 혼천흑창 흑점이 공을 물고 있는 동안 발동 | **허용**. 흑점 소유 중엔 공 capture 만 금지(보스 적중·이동·반사는 정상) |
| 3 | 월영참·혈영참 검기 발사 뒤 내려오는 동안 발동 | **허용**. 발사 전(회전·감속 phase 0/1)은 계속 금지 |
| 5 | 옆면·꼬리 접촉이 "닿았는데 안 튕김" | 접촉 법선이 앞면 70도 밖이면 밀기 대신 **즉시 튕김(flick)** |

## 1. 게이트 (현행 실측)

- `_can_enter`: `not query.is_dash_motion_busy(deps)` = `dash.active or dash.recovering`(`viper_skill_visibility_query.gd:404`).
  → **`recovering` 만이면 통과**, `active` 면 금지. 발동 프레임에 풍운천선무와 같이 후딜을 해제한다
  (`smasher_wheel_state.gd:869 _release_dash_recovery_for_activation`: `dash_state.clear_recovery()` + `audio.stop_dash_delay()`).
  같은 헬퍼를 `viper_skill_runtime_action_router` 에 `release_dash_recovery(deps)` 로 두고 호출.
- `_can_enter`: `not runtime._has_viper_attack_motion_active()`(`viper_skill_runtime.gd:557` = 선풍각 윈드업·핵플립·무영발·
  `blade_motion_active`·`blade_projectile_active`). → 조건을 풀어 쓴다: 선풍각 윈드업·핵플립·무영발은 그대로 금지,
  **`blade_motion_active and blade_motion_phase >= 2`**(발사 뒤 하강, `viper_skill_blade_motion_runtime.gd:133`)와
  `blade_projectile_active`(검기 비행 중)는 **허용**. phase 0/1 은 금지. 발동 프레임에 `_reset_blade_motion_only(deps)`
  (`viper_skill_runtime.gd:757`)로 월영참/혈영참 **몸 동작만** 끝내고 이미 날아간 검기(`blade_projectile_*`)와 후속 윈도우는
  그대로 둔다. 검기파 창 0.4초 동안 y 는 handled 결과로 고정되고 창이 끝나면 제트팩 낙하가 이어진다(레그 5 준용).
- `try_update_or_activate` 첫 줄 `if is_ball_unavailable(runtime, config, deps): reset(); return {}` 에서
  **혼천흑창 조건을 뺀다**: 활성화 가능 여부는 `wall_leap_state.is_ball_unavailable(config, deps)` 만 본다(서브 대기·정지·
  프리즈). `chaos_state == "startup"/"flying"/"impact"`(던지는 중·비행·충돌)은 `_can_enter` 에서 계속 금지, **`"blackhole"` 은 허용**.
  `apply_ball_motion` 의 같은 조기 반환도 wall_leap 조건만 쓰고, **흑점 소유(`chaos_state == "blackhole" or chaos_ball_motion_owned
  or chaos_release_pending`) 중엔 capture 분기만 건너뛴다**(검기 이동·반사·수명·보스 판정은 계속). 이미 밀고 있던 공이 흑점에
  잡히는 경우는 흑점이 이기므로 그 프레임 `_end_push_contact`(속도 덮어쓰기 없음).

## 2. 옆면 접촉 튕김 (flick)

capture 프레임(`_capsule_ball_contact` 가 0 이 아님)에 `normal = normalize(ball_pos - closest)`, `d = normalize(vel)`:
- `dot(normal, d) >= cos(70도)` → 기존 밀기 시작(무변).
- 그 외(옆면·꼬리) → **밀기 없이 즉시 튕김**: `ball_vel = normalize(d * 0.65 + normal * 0.35) * max(|ball_vel| * 1.05,
  BALL_BASE_SPEED * 1.10)`(원본 강화디바인스톤 검기의 "진행 방향으로 쏘아 올림"에 접촉 법선을 35% 섞어 옆으로 밀린 느낌),
  `ball_pos` 는 캡슐 밖으로 `closest + normal * (22 + r)` 보정, `register_hit("player")`·`player_collision_cooldown >= 6`·
  기력 +30(검기당 1회 규칙 공유)·`ball_hit_cooldown = BALL_HIT_COOLDOWN(12)`·`blade_hit_speed_cap_active = 30`. `carrying` 은
  세우지 않는다. 표시 전용 `released_frame`/`release_serial` 은 그 프레임 1회 세운다(불티 one-shot 이 튀도록; 컨텍스트 키는 무변).
- 스윕 (c) 로 잡힌 마주 오는 공도 법선이 앞면이면 밀기, 아니면 flick.

## 3. 씰

- 레그 12 확장: 활주 `recovering` 만 → 발동·`dash_state.clear_recovery` 호출 1회; `active` → 미발동. 흑점 `"blackhole"` → 발동,
  `"startup"`/`"flying"` → 미발동. 월영참 phase 2(하강)·검기 비행 중 → 발동하고 `blade_motion_active == false`,
  `blade_projectile_active` 는 유지; phase 0·1 → 미발동.
- 레그 8i 흑점 소유 중 검기: 검기가 공과 겹쳐도 capture 없음(`carrying false`, 기력 불변), 보스 적중은 정상.
- 레그 8j flick: 공을 캡슐 옆면(축 옆 `-d*40 + n*(22+r-2)`)에 두면 그 프레임 `ball_vel` 방향이 `normalize(d*0.65+n*0.35)`(+-0.02),
  크기 `max(1.05v, 8.415)`, `carrying false`, 기력 +30, `released_frame true`. 정면 배치는 여전히 밀기(레그 8a 값 불변).
- 반증 4: recovering 허용 제거 → 레그 12 RED / 흑점 허용 제거 → 12 RED / phase>=2 허용 제거 → 12 RED / flick 제거(옆면은 기존처럼
  등록 후 이탈) → 8j RED(속도 불변).
- 캡처 2장: 옆면 flick 직후 / 흑점 활성 중 발사.

## 4. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`viper_ricochet_slash_fx_smoke`(83 무변)·`chaos_spear_hit_release_smoke`·
`chaos_spear_port_smoke`·`chaos_spear_hover_combo_smoke`·월영참 씰(`viper_air_blade_*`, 기준선 RED `venom_edge_fallback` 은 분리)·
`perk_fusion_character_skill_edge_smoke`, headless load, `git diff --cached --check`, 반증 RED 4, 캡처 2, 새 SHA. 접촉 헝크가 게이트·
capture 블록·액션 라우터·씰·QA 도구에만 있음을 `git diff --stat` 로 인용.

---

# RS-8 — 공 판정 소폭 확대 + 밀기 유지 확률 상향 (사용자 실플레이 5차, 2026-09-14, 착지 `cb1145fe5` 뒤)

기준선: 본 트리 `cb1145fe5` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs8-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
경량 트리 `E:/codex_tmp/bosspong_ricochet_rs6_20260914`(HEAD cb1145fe5, porcelain 0) 재사용. 접촉 범위는 RS-7 과 같다
(`apply_ball_motion` 밀기/capture 블록·상수·씰·QA 도구). `draw_effects`/FX 호스트 무변.

## 사용자 결정

| 항목 | 이전 | 확정 |
| --- | --- | --- |
| 공 판정(캡슐) | 앞 26·뒤 80·반지름 22 | **앞 32·뒤 88·반지름 26**("조금만" 확대. 보스 판정도 같은 캡슐이라 같이 넓어진다) |
| 밀기 유지 | 접선 속도 = 공 것 그대로 보존(마찰 0) | **접선 마찰 0.8**: 공이 검기 접선 속도의 80% 를 매 프레임 넘겨받아 옆으로 밀리는 속도가 1/5 로 준다 |
| 앞면 이탈 각 | 70도 | **75도** |

## 1. 계약 (`viper_skill_ricochet_slash_runtime.gd`)

- 상수: `CAPSULE_FRONT 32.0`, `CAPSULE_BACK 88.0`, `PROJECTILE_RADIUS 26.0`, `PUSH_FRONT_COS = cos(75deg) = 0.2588190451`,
  `PUSH_TANGENT_FRICTION := 0.8` 신설.
- 밀기 프레임의 접선 성분(RS-5 `tangent_speed = ball_vel.dot(tangent)`)을
  `tangent_speed = lerp(ball_vel.dot(tangent), projectile.vel.dot(tangent), PUSH_TANGENT_FRICTION)` 로 바꾼다.
  법선 성분(`max(ball·n, blade·n)`)·겹침 해소·70→75도 이탈·거리 슬랙 6·18프레임 상한·보스/소멸/리셋 해제·이탈 시 속도
  비덮어쓰기·옆면 flick(RS-7)은 그대로. 자석·중심 복귀 항은 넣지 마라(마찰만).
- 해석: 정면 각 θ 로 물린 공의 옆 미끄러짐 속도 ≈ (1−0.8)·|v|·sinθ. 5도 이내는 18프레임 끝까지, 10도 안팎은 13~14프레임쯤
  이탈, 그 이상은 그보다 빨리. 아직 많이 빠지면 노브 = `PUSH_TANGENT_FRICTION`(0.9 까지) 또는 `CARRY_FRAMES`.
- 표시 전용 `contact_point = closest + normal * PROJECTILE_RADIUS` 는 상수 변경으로 자동 반영(FX 씰 레그 1 이 22 를 리터럴로
  박았으면 `Runtime.PROJECTILE_RADIUS` 참조로 바꿔라 — FX 씰 파일 접촉은 그 한 줄만 허용).

## 2. 씰 갱신

- 레그 6c/9b 경계값을 새 캡슐로 재계산(중심선 포함 범위 −(88+26+r) ~ +(32+26+r) 등)하고 이전 경계 예시를 miss/hit 로 뒤집어 인용.
- 레그 8a 정면: 거리 `26 + r` 로 18프레임 유지. 레그 8b 빗맞음(접선 18px): 이탈 프레임이 RS-6 의 2 → **더 늦어져야 한다**(실측
  프레임 인용, 6 이상이면 통과 기준으로 박아라). 새 레그 8k: 접선 6px(약 8도) 빗맞음 → **18프레임 끝까지 유지**(만료 해제).
- 반증 3: 마찰 0 으로 → 8b/8k RED / 반지름 22 로 → 6c RED / 75도를 70도로 → 8b 이탈 프레임 조기(RED).
- 캡처 2장: 접선 6px 빗맞음 +12프레임(아직 밀림) / 접선 18px 이탈 순간.

## 3. 게이트·보고

접촉 파일 warning scan, `viper_ricochet_slash_smoke`·`viper_ricochet_slash_fx_smoke`·`chaos_spear_hit_release_smoke`·
`perk_fusion_character_skill_edge_smoke`, headless load, `git diff --cached --check`, 반증 RED 3, 캡처 2, 새 SHA.

---

# RS-9 — 검기 발사 사운드 교체 (사용자 결정 2026-09-14, 착지 `af0425263` 뒤)

기준선: 본 트리 `af0425263` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs9-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
경량 트리 `E:/codex_tmp/bosspong_ricochet_rs6_20260914` 를 기준 HEAD 로 옮겨 재사용.

## 사용자 결정

검기파 **검기 발사 순간** 사운드를 사용자 제공 파일로 바꿔 본다:
`C:/Users/woduq/Downloads/ESM_Puzzle_Game_Item_Use_02_Cartoon_App_Mobile_FX_Collect_Buff_Touch.wav`
(관제탑 실측: 96kHz·24bit·스테레오·1.315초·771KB, 상용 라이브러리 원본).

## 1. 현행 (실측)

- 발사 사운드는 `viper_skill_ricochet_slash_runtime.gd:176` 이 월담야습 `_presentation._play_slash_sound(deps)` 를 빌려
  `game_audio.play_viper_venom_attack()`(`game_audio.gd:2151`, 스트림 `viper_skill_audio.gd:68 "venom_attack"` →
  `res://assets/sounds/venomattack.wav`, 44.1k·16bit·스테레오·0.572초, gain −4.4dB)을 울린다. **월담야습 참격도 같은
  소리를 쓰므로 그쪽은 건드리지 말고 검기파만 새 스트림으로 분기**한다.
- 오디오 예산: 고유 스트림 225(RS1 씰 레그 14 `unique_streams.size() <= 225`, `loading_i_budget_tripwire_smoke`
  `MAX_CONFIRM_AUDIO 225`). 새 스트림 1개 = **226**. 게임플레이 콘텐츠 증가분이므로 두 상한을 226 으로 재정렬하고
  커밋 메시지·씰 주석에 사유를 적는다(357/61 재정렬 선례).
- GRT-036: 상용 WAV 는 RIFF 크기 과대 선언·트레일링 청크로 매 로드 WARNING → 러너 RED. **인테이크에서 정규화**한다.

## 2. 계약

- 인테이크: ffmpeg 로 `-ar 44100 -ac 2 -sample_fmt s16 -map_metadata -1`(메타·트레일링 청크 제거) 변환 →
  `godot/assets/sounds/viper_ricochet_launch.wav`. 앞뒤 무음은 −60dBFS 기준으로 트림(발사 타이밍이 0.096초 스폰 프레임과
  붙어야 한다). 피크 정규화는 하지 말고 `gain_db` 로 맞춘다: `venomattack.wav`(−4.4dB 적용 후) 와 RMS 가 ±1dB 안이 되도록
  실측해 `gain_db` 결정. 길이 1.3초는 그대로 두되, 실플레이 뒤 꼬리가 길면 트림하는 노브임을 보고서에 적어라.
  `.import` 는 에디터 포커스 재임포트(헤드리스 --import 금지). LFS 여부는 `.gitattributes` 의 `godot/assets/**/*.wav` 규칙을
  따른다(`git check-attr`).
- `viper_skill_audio.gd`: `"ricochet_launch": {"player_name": "ViperRicochetLaunchSfx", "path": ".../viper_ricochet_launch.wav", "gain_db": <실측>}`.
- `game_audio.gd`: `var viper_ricochet_launch_sfx` 프로퍼티(venom_attack 과 같은 형태) + `func play_viper_ricochet_launch()`
  = `_play_with_pitch(viper_ricochet_launch_sfx, _core_match_feedback_randf_range(0.98, 1.02))`(오디오 전용 RNG).
- 런타임 `viper_skill_ricochet_slash_runtime.gd:176`: `_presentation._play_slash_sound(deps)` →
  `deps.audio.play_viper_ricochet_launch()`(has_method 가드). 월담야습 경로 무변.
- 예산: RS1 씰 레그 14 상한 226, `loading_i_budget_tripwire_smoke` `MAX_CONFIRM_AUDIO 226`(주석에 "검기파 발사 SFX +1").
  - ★관제탑 갱신(2026-09-14, 지시문 발행 뒤): 노드 경로 선택 공 접촉 큐 2종이 본 트리에 먼저 착지해 두 상한이
    이미 **227** 이다(HEAD 재스냅샷 시 확인). RS-9 는 226 이 아니라 **228** 로 재정렬한다.
- 오디오 설정 `viper_skill_audio` 프리웜/등록 목록에 새 키가 자동 포함되는지(테이블 순회) 확인.

## 3. 씰

- RS1 레그 14 확장: 발사 스폰 프레임에 `play_viper_ricochet_launch` 가 1회 호출되고 `play_viper_venom_attack` 은 0회
  (기록형 audio 픽스처), 실제 `GameAudio` 로 스트림 로드·재생·pitch 0.98~1.02·전역 RNG 불변. 월담야습 참격은 여전히 venom.
  고유 스트림 = 226.
- 파일 검사: `viper_ricochet_launch.wav` 가 44100Hz·16bit·2ch, RIFF 선언 크기 == 실제 크기 − 8(GRT-036 반증: 원본 파일을 그대로
  넣으면 로드 WARNING 이 나는 것을 로그로 인용).
- 반증 2: 런타임 호출을 venom 으로 되돌리면 레그 14 RED / 상한 225 로 두면 예산 RED.

## 4. 게이트·보고

`viper_ricochet_slash_smoke`·`loading_i_budget_tripwire_smoke`·월담야습 참격 씰(`wall_leap_slash_facing_smoke`)·오디오 예산/
프리웜 씰(있으면), 접촉 파일 warning scan, headless load(WAV 로드 WARNING 0 grep 인용), `git diff --cached --check`, 새 SHA.
청감은 관제탑/사용자 실플레이.

## 철회 (2026-09-14)

**RS-9 는 사용자 결정으로 철회됐다. 발사 사운드는 원래(월담야습 참격 `venomattack.wav` 공유) 그대로 둔다.** 이미 작업을 시작했다면
커밋하지 말고 브랜치를 버려라. 착지 대상 아님.

---

# RS-10 — 보스 적중 사운드 편입 (사용자 결정 2026-09-14, 착지 `af0425263` 뒤)

기준선: 본 트리 `cf9c53410` 이후 최신 HEAD(작업 시작 시 재스냅샷). **격리 트리·격리 브랜치
`codex/viper-ricochet-slash-rs10-20260914` 에 커밋해 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
경량 트리 `E:/codex_tmp/bosspong_ricochet_rs6_20260914` 를 기준 HEAD 로 옮겨 재사용. RS-9(발사 SFX)는 철회됐고 그 브랜치는
착지 대상이 아니다. 이 배치는 RS-9 의 인테이크·등록 절차만 재사용한다.

## 사용자 결정

검기파 검기가 **보스에 맞는 순간** `C:/Users/woduq/Downloads/knifehit.wav` 를 재생하고 에셋으로 편입한다.
(관제탑 실측: 44.1kHz·16bit·스테레오·0.612초·108KB.)

## 1. 현행 (실측)

- 보스 적중 = `viper_skill_ricochet_slash_runtime.gd:324` `projectile["boss_hit"] = true` → 상태 스턴/넉백 → `:329`
  `runtime.runtime_action_router.trigger_feedback(deps, 0.20, 6.0)`. **적중 사운드는 없다**(FX 파열만).
- 오디오 예산 고유 스트림 225(RS1 씰 레그 14, `loading_i_budget_tripwire_smoke` `MAX_CONFIRM_AUDIO 225`) → **226** 으로
  재정렬(콘텐츠 증가분, 357/61 선례). `godot/assets/**/*.wav` 는 LFS(`.gitattributes:21`).
- GRT-036: 인테이크에서 RIFF 선언 크기·트레일링 청크·메타를 정규화. 이미 44.1k/16bit 라 리샘플은 불필요하되
  `ffmpeg -map_metadata -1 -c:a pcm_s16le` 로 컨테이너를 다시 쓰고 앞뒤 무음(−60dBFS) 트림.

## 2. 계약

- 파일: `godot/assets/sounds/viper_ricochet_boss_hit.wav`(정규화본). `.import` 는 에디터 포커스 재임포트(헤드리스 --import 금지).
  LFS 포인터 커밋(`git lfs ls-files` 인용).
- `viper_skill_audio.gd` 테이블에 `"ricochet_boss_hit": {"player_name": "ViperRicochetBossHitSfx", "path": "res://assets/sounds/viper_ricochet_boss_hit.wav", "gain_db": <실측>}`.
  gain 은 월담야습 폭발 적중음(`_play_blast_sound` 가 쓰는 스트림) RMS ±1dB 로 실측해 정한다.
- `game_audio.gd`: `var viper_ricochet_boss_hit_sfx` 프로퍼티 + `func play_viper_ricochet_boss_hit()` =
  `_play_with_pitch(viper_ricochet_boss_hit_sfx, _core_match_feedback_randf_range(0.97, 1.03))`(오디오 전용 RNG).
- 런타임 `:329` 옆(보스 적중 프레임, 검기당 1회 = `boss_hit` 세팅과 같은 프레임): `deps.audio.play_viper_ricochet_boss_hit()`
  (`has_method` 가드). 발사음·반사음·월담야습 경로 무변.
- 예산 상한 226 재정렬(RS1 레그 14·트립와이어 주석 "검기파 보스 적중 SFX +1").

## 3. 씰

- RS1 레그 9 확장: 보스 적중 프레임에 기록형 audio 픽스처 `play_viper_ricochet_boss_hit` 1회, 같은 검기 재접촉·다음 프레임 0회,
  공 타격 프레임 0회. 실제 `GameAudio` 로 스트림 로드·재생·pitch 0.97~1.03·전역 RNG 불변. 고유 스트림 226.
- 파일 검사: 44100Hz·16bit·2ch·RIFF 선언 크기 == 실제 − 8·길이 ≤ 0.62초.
- 반증 2: 호출 제거 → 레그 9 RED / 상한 225 → 예산 RED.

## 4. 게이트·보고

`viper_ricochet_slash_smoke`·`loading_i_budget_tripwire_smoke`·`wall_leap_blast_status_smoke`, 접촉 파일 warning scan,
headless load(WAV WARNING 0 grep 인용), `git diff --cached --check`, 새 SHA. 청감은 사용자 실플레이.
