# NR-1 — 한미량 신규 초식 「근두운비행」(`nimbus_ride`): S 더블탭 자유비행 (Codex 지시문, 2026-09-14)

기준선: 본 트리 `5f2543583` 이후 최신 HEAD(작업 시작 시 재스냅샷하고 보고서에 명시).
**격리 워크트리·격리 브랜치 `codex/smasher-nimbus-ride-20260914` 에서 작업하고 커밋해
SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**
★새 완전시딩 워크트리를 만들지 마라(트리당 39GB). 잠기지 않고 `git status --porcelain`
이 0 인 기존 게이트 트리(예: `C:/codex_gate_trees/mi_e_bf763d0_20260910`)를 기준 HEAD 로
옮겨 재사용하라. 0 이 아니면 손대지 말고 보고하라.

## 0. 사용자 결정 (2026-09-14, 확정)

| 항목 | 확정값 |
| --- | --- |
| 이름 / id | **근두운비행** / `nimbus_ride` (한미량 전용, 5슬롯 초식) |
| 발동 | **S(↓) 더블탭**(두 탭 간격 ≤ 0.25초). 좌클릭 홀드 중이면 무시(허공환영 커맨드 소유) |
| 설명 문구 | "한미량이 자유롭게 구름을 타고 이동합니다." |
| 도움닫기 | 발동 후 **0.8초** 구름 도움닫기 점프 연출. **조작 불가**, 좌우 고정, **판정도 함께 상승**(표시≠물리 금지) |
| 비행 조작 | W=상승, S=하강, A/D 좌우. **최대 높이 350px**(바닥 기준 offset) |
| 착지 | 비행 중 **S 더블탭** → 낙하. 낙하 중 좌우 조작 유지(조작 불가 없음). 착지 후 **0.3초 재이륙 불가** |
| 이동 | 이동속도 **+80%**, 좌우 방향전환 딜레이 **+30%** |
| 기력 | **초당 30 소모**(도움닫기 0.8초 포함, NR-5 개정). 기력이 0 이 되면 강제 착지. 비행 중(LAUNCH/FLY/LAND) 패들·잔상 접촉으로 기력을 얻지 못한다 |
| 봉인 | 근두운비행 **장착 시** 한령탄(`plasma`, W 홀드)·건곤환문(`warp_gate`, S 홀드)은 **비활성**. 슬롯은 그대로 차지, 툴팁에 잠금 표시 |
| 구름 잔상 | 비행 이동 궤적 뒤에 짧은 구름 잔상. **공에 닿으면 반사**(타격 판정). 건곤환문 환문잔영보다 짧고 길이도 짧다 |
| 활주 | (관제탑 가정) **비행 중 활주 불가**(풍운천선무 준용). 이로써 경신보(활주 후딜 중 W) 충돌이 사라진다 |
| 청심결 | 비행 중 W 는 상승이면서 상태이상 중이면 청심결도 **동시 발동** |

### 관제탑 가정 (사용자 미확정, 착지 전 확인 대상)

- 발동 최소 기력 **80**(2초분). 별도 발동 비용 없음, 소모는 초당 40 드레인만.
- 잔상은 **반사 1회 후 전체 소멸**(건곤환문 환문잔영 `_hit_available` 준용). 잔상 반사도 일반
  플레이어 반사와 같은 경로라 기력 50 을 얻는다(환문잔영과 동일).
- 착지 쿨타임 **6초**(착지 시점부터). `COOLDOWN_SECONDS["nimbus_ride"] = 6.0`.
- 이름 다국어: EN `Nimbus Ride`, ZH `筋斗云飞行`, JA `筋斗雲飛行`, ES `Vuelo en Nimbo`,
  PT `Voo na Nuvem`, RU `Полёт на облаке`. 사용자가 바꾸면 문자열만 교체.

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지)

### 세로 이동은 컨트롤러가 `player_pos` 로 돌려주면 된다

- 스매셔 컨트롤러 `characters/smasher_player_controller.gd update()` 는 `player_pos` 를 통째로
  결과에 돌려주고, 수평은 `player_movement_state.update_horizontal` 이 x 만 만진다. **y 는 아무도
  안 건드린다.** 세린은 `viper_player_controller.gd:68` 에서 `viper_jetpack_state.update` 결과의
  `player_pos.y` 를 그대로 흘려보낸다. 같은 형태로 새 상태가 y 를 소유한다.
- 충돌 rect 는 `ball/ball_motion_collision_detector.gd:59-65` 가 `player_pos` 와 패들 크기로 매 프레임
  만들므로 y 를 올리면 판정이 따라온다. 렌더러 `stages/stage1/stage1_player_actor_renderer.gd:515`
  도 `context.player_pos` 기준이라 스프라이트도 따라온다.
- 패들 크기 변경 적용부 `core/battle_scene_actor_update_result_applier.gd:176` 은 `bottom_y = player_pos.y
  + height` 를 보존하므로 공중에서 크기가 바뀌어도 발이 유지된다.
- 라운드 리셋 경로 `core/battle_scene_player_control_config_builder.gd:243` / `core/battle_scene_api.gd:337`
  이 `player_pos.y = 750 - height` 로 바닥에 못 박는다 → 새 상태는 이 경로에서 **반드시 `force_land`**.
- 바닥 y = `player_floor_y = 750 - paddle_height`(기본 700). **최대 높이 350 은 y ≥ 350 클램프.**
  근거: 세린 제트팩 `MAX_HEIGHT 200`, 암야 점프 320. 500 은 보스 패들(상단 50~100) 코앞이라 거부됨.

### 수평 이동에는 이미 관성·방향전환 감속 노브가 있다

`characters/player_movement_state.gd:100-150 update_horizontal`: `paddle_max_speed`(6.0),
`paddle_accel`(0.5/frame), `paddle_turn_decel`(1.0/frame, 역방향일 때 추가 감속),
`paddle_max_speed_multiplier`. 풍운천선무가 `smasher_wheel_state.apply_movement_config` 로
`motion_config` 를 덮어쓰는 선례가 있고, 컨트롤러 `:232-237` 이 그걸 호출한다.

- 이동속도 +10% = `paddle_max_speed_multiplier *= 1.10` (곱, 다른 보너스와 합성).
- 방향전환 딜레이 +30% = **역방향 구간의** `paddle_turn_decel` 과 `paddle_accel` 을 `1/1.3`(≈0.77)
  배. 기본 역전(+6→-6)은 4프레임 감속 + 12프레임 가속 = 16프레임인데 이걸 약 21프레임으로.
  정방향 가속·정지 감속(`paddle_decel`)은 건드리지 않는다.

### 입력

- `characters/smasher_input_reader.gd get_snapshot()`: `down_pressed`, `up_pressed`, `mouse_left_pressed`,
  `left_pressed`/`right_pressed`. **`down_just_pressed` 에지는 없다** → 새 상태가 이전 프레임값을
  들고 에지를 직접 만든다. 같은 프레임 다중 소비자 규칙(GRT-019)은 스냅샷이 프레임 키로 캐시돼
  이미 지켜진다. 리더에 새 에지를 추가하지 마라.
- 컨트롤러 초식 입력 순서(`smasher_player_controller.gd:144-258`): 경신보 → 청심결 → 벽력유성(무장) →
  건곤환문 → 풍운천선무 → 한령탄 → 흡인장. 건곤환문 `update_input` 은 `down_pressed` 를 보고
  `_is_void_phantom_command_claimed` 로 허공환영 소유권을 먼저 양보한다(`smasher_warp_gate_state.gd:148`).
  근두운의 S 더블탭도 **같은 양보 규칙**을 쓴다(좌클릭 홀드 중 = 허공환영 소유).
- 조작 불가 선례: 컨트롤러 `:24-28` `player_control_locked = 아이템 락 or 공유 스턴 or
  _is_void_phantom_charge_control_locked(deps)`. 도움닫기 0.8초는 여기에 `_is_nimbus_launch_control_locked`
  를 OR 로 붙인다(락 중에도 `drive_input_state.update_cooldowns` 는 돌아간다 — 기존 분기 그대로).

### 봉인(한령탄·건곤환문)

- 둘 다 `_is_skill_equipped(skill_config)` 로 장착 여부를 본다(`smasher_plasma_state.gd:314,759`,
  `smasher_warp_gate_state.gd:419,482`). `smasher_skill_config.gd` 에
  `is_skill_sealed_by_nimbus(skill_name) -> bool` (= `is_skill_equipped("nimbus_ride") and skill_name in
  ["plasma", "warp_gate"]`) 을 추가하고, 두 상태의 `_can_activate`/`_can_start_charge` 가 이걸 본다.
  **장착 여부 판정 자체를 바꾸지 마라**(슬롯 계수·툴팁 열거가 흔들린다).
- 툴팁: `hud/smasher_skill_orb_tooltip_renderer.gd` 가 초식별 컨트롤 행을 그린다. 봉인된 두 초식은
  첫 행을 `[["dim", "근두운비행 장착 중 사용 불가"]]` 로 바꾼다(기맥 교체 모달 잠금 칸 `a0adb9818` 과
  같은 "잠금 + 이유" 문법). 오브 아이콘도 회색 처리(기존 쿨타임 회색과 같은 셰이더 경로).

### 잔상 = 환문잔영 재사용

`characters/smasher_warp_gate_afterimage_state.gd` 가 이동 궤적 샘플(150ms 간격, 최소 5px 이동)을
충돌 rect 로 내보내고(`get_ball_collision_context` → `warp_gate_afterimage_rects`),
`ball/ball_motion_collision_detector.gd:145-155` 가 판정하며, `ball/ball_motion_event_processor.gd:530-546`
이 `_build_afterimage_bounce_deps`(초식 상태 제거·일반 반사만)로 반사시키고
`_consume_warp_gate_afterimage` 로 소비한다. `paddle_bounce_post_hit_handler.gd:142` 는 잔영 접촉을
천선무 접촉에서 제외한다.

- **상태 클래스를 복제하지 말고 파라미터화하라**: `ACTIVE_DURATION_MSEC`/`SAMPLE_LIFETIME_MSEC`/
  `MAX_SAMPLES`/`COLLISION_WIDTH_SCALE` 을 생성자 인자 또는 `configure(profile: Dictionary)` 로 받게
  하고, 건곤환문은 기존 기본값을 그대로 쓴다(씰 `warp_gate_afterimage_smoke` 무변).
- 근두운 프로파일: `active_duration 600ms`(비행 중에는 계속 갱신되므로 "마지막 이동 후 600ms"),
  `sample_lifetime 600ms`, `max_samples 4`, `sample_interval 120ms`, `width_scale 0.6`, `height_scale 0.5`.
- 충돌 컨텍스트 키는 **`warp_gate_afterimage_rects` 를 재사용**하되 엔트리에 `"source": "nimbus_ride"`
  를 넣고, 소비 루틴이 source 로 어느 상태의 `consume_afterimage_hit` 를 부를지 고른다.
  하이라이트 태그(`_resolve_highlight_skill_tag`)는 source 가 nimbus 면 `"nimbus_ride"`.
- 잔상은 **비행 중 이동할 때만** 샘플을 놓는다(정지 시 새 샘플 없음, 도움닫기·낙하 중에도 없음).

### 기력 드레인

한령탄 `smasher_plasma_state.gd:156-162` 가 프레임당 드레인 선례. 근두운은 `40.0 / 60.0 * fps_scale`
을 매 프레임 빼되 **GRT-037**(부동 잔여) 대로 0 근처는 `is_equal_approx` 로 잘라 0 을 찍고 강제 착지.
드레인은 `update_input` 결과 `special_gauge` 로 돌려준다(GRT-049: owner.set 금지).

### 등록 표면 (허공환영 `void_phantom` footprint 준용)

| 파일 | 할 일 |
| --- | --- |
| `characters/smasher_skill_config.gd` | `SKILL_COSTS["nimbus_ride"] = 0.0`(발동 비용 없음, 최소 기력 80 은 상태 상수), `SKILL_COLORS`(구름 흰빛 `Color(0.86, 0.94, 1.0)`), `COOLDOWN_SECONDS = 6.0`, `SKILL_DATA` 엔트리(아래 문구), `is_skill_sealed_by_nimbus` |
| `characters/smasher_nimbus_ride_state.gd` (신규) | 상태 기계·y 소유·드레인·잔상 프로파일·`get_actor_draw_context` |
| `characters/smasher_player_controller.gd` | 입력 순서에서 **건곤환문 앞**에 근두운 `update_input`; 락 OR; `apply_movement_config`; 비행 중 대시 컨트롤러 차단(천선무 `wheel_active` 와 같은 자리) |
| `characters/runtime_perk_catalog.gd:414-423` 옆 | `unlock_nimbus_ride` 비급 퍽(`tree: "smasher_unlock"`, `character_restriction: "smasher"`, `unlocks_skill: "nimbus_ride"`) |
| `hud/runtime_perk_icon_renderer.gd:267,333` | 오브 경로 + `"unlock_nimbus_ride": "nimbus_ride"` 별칭 |
| `resources/battle_skill_icon_paths.gd:21` | `"nimbus_ride": "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png"` |
| `hud/smasher_skill_orb_tooltip_renderer.gd:81` | 컨트롤 행: `[["key","S"],["slash","/"],["key","↓"],["accent","더블탭 발동"]]`, `[["key","W"],["slash","/"],["key","S"],["text","상승/하강"],["dim","기력 40/초"]]`, `[["key","S"],["text","더블탭 착지"]]` |
| `core/language_settings_data.gd` | `void_phantom`/`smasher_unlock_void_phantom`/`unlock_void_phantom` 이 등장하는 **18곳 전부**에 근두운 대응 항목(로케일별 이름·설명·how_to_use·motion_hint·비급 이름) |
| `hud/skill_cutin_overlay_host.gd:35` | 컷인 **없음**. 상수 추가하지 마라(도움닫기 연출이 컷인 역할) |
| `core/battle_scene_bootstrap.gd` 등 registry | `smasher_nimbus_ride_state` 등록·`reset_round`·`force_land` 배선. 등록 지점은 `smasher_void_phantom_state` 가 등록되는 곳과 같은 파일 |
| `tests/smasher_nimbus_ride_smoke.gd` (신규) | §3 씰 |

`SKILL_DATA["nimbus_ride"]`:

```
"name": "nimbus_ride", "korean": "근두운비행", "cost": 0.0, "cooldown": 6.0,
"description": "한미량이 자유롭게 구름을 타고 이동합니다.\nW/S 로 상승·하강하며 초당 기력 40을 소모합니다.\n이동속도 +10%, 방향전환이 30% 느려집니다.\n비행 궤적에 남는 구름 잔상이 공을 한 번 받아냅니다.\n장착 중에는 한령탄·건곤환문을 쓸 수 없습니다.",
"description_max_lines": 7,
"how_to_use": "S 또는 ↓ 를 빠르게 두 번 눌러 발동, 비행 중 다시 두 번 누르면 착지",
"motion_hint": "구름을 딛고 도약해 자유롭게 비행",
"effect_type": "nimbus_cloud",
```

한국어 엠대시 금지, 존댓말. `description_max_lines` 는 300px 패널 실측 랩으로 확정(천선무 주석 참조).

## 2. 상태 기계 계약 (`smasher_nimbus_ride_state.gd`)

```
IDLE → (S 더블탭, 장착, 기력 ≥ 80, 쿨 아님, 재이륙 금지 아님, 좌클릭 미홀드, 활주 중 아님, 컨트롤 락 아님)
LAUNCH(0.8s) → 조작 불가. offset 0 → 160 ease-out. 드레인 진행. 잔상 없음.
FLY → W/S 로 offset 을 4px/frame(fps_scale 곱) 증감, [0, 350] 클램프. 드레인. 잔상 샘플링.
      S 더블탭 → LAND. 기력 0 → LAND(강제). 라운드 경계/스턴/아이템 락 → force_land.
LAND → 10px/frame 낙하, 좌우 조작 유지, 잔상 없음. offset 0 도달 → IDLE + 쿨 6s + 재이륙 금지 0.3s.
```

- `offset_y ≥ 0`(위로 양수)로 들고, 결과 `player_pos.y = player_floor_y - offset_y`. 한 소유자만
  y 를 쓴다. `player_pos.y` 직접 대입 금지, 결과 딕셔너리로만.
- `is_player_control_locked()`(LAUNCH 만 true), `is_airborne()`(LAUNCH/FLY/LAND), `is_flying()`(FLY),
  `apply_movement_config(config, player_speed, direction)`(FLY/LAND 에서 +10%·역방향 0.77),
  `get_actor_draw_context()`(state, offset, launch_t, trail samples, cloud anchor) 를 노출.
- 청심결 동시 발동: 근두운은 W 를 **소비하지 않는다**(에지를 잡지 않고 `up_pressed` 홀드만 본다).
  청심결이 먼저 돌아 `cleanse_activated` 가 true 여도 근두운 `update_input` 은 계속 호출된다
  (컨트롤러의 `not cleanse_activated` 게이트에 근두운을 넣지 마라).
- 더블탭 판정: `down_pressed` 상승 에지 시각을 보관, 두 에지 간격 ≤ 250ms 이면 발동. 첫 탭이 잡힌
  프레임에 좌클릭이 눌려 있으면 탭을 버린다. LAND 중 더블탭은 무시.
- 비행 중 활주(`dash_controller`) 차단: 컨트롤러에서 `wheel_active` 와 같은 자리에 `nimbus_airborne`
  를 OR. 대시 토큰은 소모되지 않아야 한다.
- 잔상 소비 = 전체 소멸 + 연기(환문잔영 `consume_hit` 그대로).
- 온라인/연습/F5 직접 진입에서도 동작(모드 게이트 없음). 온라인 스냅샷에 `offset_y`·state 가
  실려야 상대 화면에서 떠 있게 보인다: `battle_snapshot` 직렬화 표면에 세린 제트팩 `offset_y` 가
  어떻게 실리는지 확인하고 같은 방식으로 실어라.

## 3. 씰 (`tests/smasher_nimbus_ride_smoke.gd`)

값으로 관측한다. 불리언만으로 때우지 마라.

1. **더블탭 발동**: 200ms 간격 S 두 탭 → LAUNCH, 기력 500 → 0.8초 뒤 468(±0.5). 300ms 간격 → 발동 없음.
2. **허공환영 양보**: 좌클릭 홀드 + S 두 탭 → 발동 없음, `smasher_void_phantom_state` 의 커맨드 무장 상태는 유지.
3. **최소 기력**: 79 → 발동 없음, 80 → 발동.
4. **도움닫기 락·판정 동반**: LAUNCH 중 좌우 입력에도 `player_pos.x` 불변, `player_pos.y` 는 700 → 540 으로 단조 감소, 0.8초 뒤 `is_player_control_locked() == false`. 충돌 컨텍스트 `player_pos.y` 가 같은 값(표시≠물리 반증).
5. **높이 클램프**: W 홀드 5초 → `offset_y == 350`, `player_pos.y == 350`. S 홀드 → 0 에서 멈춤(착지 아님, FLY 유지).
6. **이동 노브**: FLY 에서 `apply_movement_config` 결과 `paddle_max_speed_multiplier` 가 기본의 1.10 배, 역방향 `paddle_turn_decel`/`paddle_accel` 이 0.77 배, 정방향 accel 불변. IDLE 에서는 config 불변.
7. **드레인 정밀**: 60fps 120프레임 → 정확히 80 소모(누적 오차 < 0.01). 기력 3 에서 5프레임 → 0 이 되고 LAND 진입. 잔여 음수·`-0.0` 없음(GRT-037).
8. **착지**: FLY 350 에서 S 더블탭 → LAND, 낙하 중 좌우 입력이 `player_pos.x` 를 움직임, 35프레임 이내 IDLE, 쿨 6.0 등록, 0.3초 안 더블탭 → 무시, 0.3초 뒤 → 발동.
9. **봉인**: 근두운 장착 시 한령탄 W 홀드 1초 → 충전 시작 없음·기력 불변; 건곤환문 S 홀드 0.6초 → 미발동. 근두운 미장착이면 둘 다 정상(반대 레그).
10. **잔상**: FLY 에서 x 를 60px 이동 → 샘플 ≥ 2, 각 rect 폭 = 155×0.6(±1), 마지막 이동 후 700ms 뒤 샘플 0. 정지 상태·LAUNCH·LAND 에서는 샘플 0. 공 rect 가 샘플과 겹치면 `warp_gate_afterimage_hit == true`, `source == "nimbus_ride"`, 반사 뒤 샘플 0(전체 소멸). 건곤환문 프로파일 기본값 불변(`ACTIVE_DURATION_MSEC == 2000` 등).
11. **라운드 경계**: FLY 중 `reset_round` → IDLE, `player_pos.y == 700`, 샘플 0, 쿨 미등록.
12. **활주 차단**: FLY 중 활주 입력 → 대시 미발동, 토큰 불변.
13. **청심결 동시**: 둔화 상태 + FLY + W → 청심결 발동 **그리고** offset 증가.
14. **툴팁 예산**: 300px 패널 랩 결과 줄 수 ≤ `description_max_lines`(천선무 씰 형태).
15. **RNG 차분 시드**: 비행·잔상·착지가 전역 게임플레이 RNG 를 한 번도 전진시키지 않는다.

**반증 (각각 RED 를 실제로 확인하고 로그 인용)**

1. 더블탭 창을 0 으로 → 레그 1 RED
2. 좌클릭 양보 제거 → 레그 2 RED
3. LAUNCH 에서 y 를 안 올리고 표시만 올리게 바꾸면 → 레그 4 RED
4. 클램프 제거 → 레그 5 RED
5. 드레인을 `int` 로 바꾸면 → 레그 7 RED
6. `is_skill_sealed_by_nimbus` 가 항상 false → 레그 9 RED
7. 잔상 프로파일을 건곤환문 기본값으로 → 레그 10 RED(폭·수명)

## 4. 표현 (런타임 스파인 = Codex, 절차 FX = Claude 후속)

Codex 가 이번 배치에서 하는 표현:

- 패들 스프라이트가 `player_pos` 를 따라 떠오르는 것(자동).
- 발밑 구름: `smasher_wheel_cloud_fx_host.gd` 의 승인 텍스처
  `res://assets/sprites/skills/smasher_wheel_vfx/pungun_cloud_puff.png` 를 재사용해 패들 아래 중앙에
  `Sprite2D` 2~3장(폭 0.9×패들, 미세 부유 sin)을 놓는 **임시 최소 표현**. 새 비트맵 생성 금지.
- 잔상: 환문잔영 렌더 경로를 프로파일 그대로 태운다(색만 구름 흰빛).
- 오브 아이콘 `smasher_nimbus_ride_skill_orb.png`: **imagegen 비트맵**(item-generation 스킬 오브 규칙,
  기존 스매셔 오브와 같은 크기·테두리·마스크). 아트 디렉션: 흰 구름 위에 서 있는 실루엣이 아니라
  **소용돌이 구름 한 덩이 + 위로 튀는 두 줄기 바람**, 팔레트는 풍운천선무 오브의 하늘색 계열에서
  더 밝게. 승인 전엔 `smasher_wheel` 오브를 임시 참조하지 말고 자리표시 없이 경로만 등록한 채
  후보 PNG 를 `docs/art_candidates/smasher_nimbus_ride/` 에 올려라.
- 오디오: 도약 큐 1개(기존 천선무 구름 스윌 큐 재사용 가능), 비행 루프 없음(이번 배치). 예산 225 확인.

Claude 후속 레인(이 배치가 착지한 뒤 별도 handoff): 도움닫기 0.8초 구름 도약 연출(구름이 뭉쳤다
터지며 밀어 올림), 비행 중 발밑 구름의 절차 셰이더·파티클, 잔상의 구름 결. `get_actor_draw_context`
가 `state / offset_y / launch_t / trail_samples / cloud_anchor` 를 안정적으로 내보내면 된다.

## 5. 함정

- ★**표시≠물리**: 도움닫기·비행·낙하 전 구간에서 렌더 y 와 충돌 y 가 같은 프레임에 같은 값이어야
  한다(레그 4). 스프라이트 오프셋으로 때우지 마라.
- ★**두 소유자 y 충돌**: 라운드 리셋·패들 크기 변경·온라인 스냅샷 적용 경로가 y 를 쓴다.
  `force_land` 를 리셋 경로에 배선하지 않으면 다음 라운드에 공중에서 시작한다.
- **GRT-019**: 리더에 새 에지를 추가하지 마라. 상태가 이전값을 들고 에지를 만든다.
- **GRT-037**: 프레임 드레인 잔여. `is_equal_approx` 게이트.
- **GRT-049**: 충돌 중 `owner.set` 금지.
- **GRT-050**: 커맨드 버퍼 게이트. 막힌 더블탭이 미뤄졌다가 락 해제 직후 터지면 안 된다(탭 시각을
  버려라).
- **GRT-062**: 잔상/구름 FX 호스트는 score/serve/reset/cancel 에서 명시 정리.
- **HUD 앵커**: 콤보 세로 바·활주 충전 바가 패들 상대 좌표면 같이 떠오른다. 떠오르는 게 맞다(세린
  준용). 캡처로 확인만 하라.
- **공허 GREEN**: 씰은 `is_active` 류 불리언이 아니라 y·기력·샘플 수·폭 같은 **결함이 끄는 축의 값**
  으로 단언한다.
- `git add -A` 금지. 경로 인자 커밋 금지. 후보는 반드시 브랜치에 커밋.

## 6. 게이트

`godot/` 에서:

1. 집중 스모크: `smasher_nimbus_ride_smoke`(신규), `warp_gate_afterimage_smoke`,
   `smasher_warp_gate_presentation_smoke`, `smasher_plasma_parity_smoke`, `smasher_void_phantom_smoke`,
   `smasher_wheel_direction_lock_smoke`, `smasher_wheel_port_smoke`, RNG 차분 시드 씰, 프리웜 씰 전수
2. `./tools/run_headless_load_check.ps1`
3. `./tools/run_warning_scan.ps1 -Paths <접촉 파일>`
4. `git diff --cached --check`
5. **실창 캡처 6장**(760x750, `content_scale_mode` DISABLED): 도움닫기 중간(0.4초) / FLY 350 최고점
   / 잔상이 보이는 횡이동 / 잔상 반사 순간 / 낙하 중 / 한령탄·건곤환문 툴팁 잠금 표시
6. 씰을 추가했으면 `.github/workflows/godot-ci.yml` 과 `godot/tools/run_pre_push_checks.ps1` 을 같은
   커밋에서 갱신하고 `comm` 으로 락스텝 증명

## 7. 보고 요구

- 기준 HEAD, 브랜치, 커밋 SHA, 파일별 변경 요약
- 각 반증의 RED 로그 인용
- §0 "관제탑 가정" 4건 중 구현이 다르게 간 것이 있으면 명시
- 온라인 스냅샷에 y 를 실은 방식
- 실창 캡처 6장 경로, 오브 후보 PNG 경로
- 착지 보류/블록 항목은 명시적으로 분리

---

# NR-1 rev1 — 후보 `2d6c429f7` 검수 회신 (2026-09-14)

후보 `2d6c429f7`(브랜치 `codex/smasher-nimbus-ride-20260914`) 위에 이어서 작업하고 새 SHA 를
보고하라. 격리 트리·격리 브랜치·본 트리 편집 금지·착지는 관제탑. 씰 15·반증 7·캡처 6·툴팁 잠금·
관제탑 가정 4건 유지·환문잔영 기본값 불변은 **통과**. 반송 1건 + 사용자 결정 반영 3건.

## R1. 반송: 봉인 초식 이름을 기존 카탈로그 명칭으로 (6 로케일)

근두운 설명 마지막 줄("장착 중에는 한령탄·건곤환문을 쓸 수 없습니다")의 두 초식 이름이 같은 파일의
기존 `plasma`/`warp_gate` 항목과 어긋난다. **로케일별로 그 파일의 기존 `korean` 값을 그대로 복사**하라.

| 로케일 | 써야 하는 이름 (기존 항목) | 후보의 오기 |
| --- | --- | --- |
| EN (`smasher_skill_config._localize_skill_data`) | Cold Spirit Orb / Heaven-Earth Exchange Gate | Dimension Gate |
| ZH | 寒灵弹 / 乾坤换门 | 乾坤环门 |
| JA | 寒霊弾 / 乾坤換門 | 乾坤環門 |
| ES | Orbe de espíritu gélido / Puerta de Intercambio Cielo-Tierra | Plasma / Puerta Dimensional |
| PT | Orbe do espírito gélido / Portal de Troca Céu-Terra | Plasma / Portal Dimensional |
| RU | Сфера холодного духа / Врата обмена Неба и Земли | Плазма / Врата измерений |

`unlock_nimbus_ride` 비급 detail 의 로케일 문구도 같은 이름을 쓴다. 씰: 각 로케일의 nimbus 설명
문자열이 같은 로케일의 `plasma`·`warp_gate` `korean` 값을 **부분 문자열로 포함**한다(7 로케일 루프,
한국어 포함). 반증: EN 을 "Dimension Gate" 로 되돌리면 RED.

## R2. 사용자 결정 (2026-09-14 확정)

1. **잔상 재생성**: 반사로 소멸한 뒤 **1초** 지나면 같은 비행에서 다시 생긴다. `_trail_consumed` 를
   `_trail_regen_at_msec = current_msec + 1000` 로 바꾸고, `finalize_position` 에서 시각이 지나면
   `afterimage.reset()` 후 `update_trail` 재개. 씰(NR-10 확장): 반사 직후 600ms 동안 60px 이동해도
   샘플 0 → 1000ms 뒤 60px 이동하면 샘플 ≥ 1. 반증: 재생성 시각을 무한대로 → RED.
2. **서브 대기 중 이륙 불가**: 현행 유지(변경 없음).
3. **비행 중 풍운천선무 허용**: 컨트롤러 천선무 `update_input` 게이트에서 `not nimbus_airborne` 를
   **제거**한다. 이륙 중(LAUNCH)은 컨트롤 락이라 자연히 막히고, 천선무 발동 중 이륙(`_can_launch` 의
   wheel 거부)은 유지. 이동 config 는 근두운(1.10·0.77) 뒤에 천선무(0.85·0.18)가 곱해지는 현행 순서
   그대로. 씰: FLY offset 200 에서 A→W→D 입력 → 천선무 `is_active()` true, 공 접촉 시
   `smasher_wheel_hit` true 이고 반격 공 y 가 패들 y(≈500) 근처에서 출발. 커맨드의 W 탭이 상승
   4px/frame 을 일으키는 것은 허용(씰에서 offset 이 200 이상임을 함께 단언). 반증: 게이트 복원 → RED.
4. **공중 외부 락(스턴·아이템 락·허공환영 락) = 빠른 낙하**: 즉시 바닥 스냅 대신 `LAND` 로 진입하되
   `LAND_FAST_SPEED := 24.0`(px/frame, 350px ≈ 15프레임)으로 떨어진다. 락 중에는 좌우 입력이 원래
   없으므로 조작 여부는 무관. 바닥 도달 시 기존과 같이 IDLE + 쿨 6초 + 재이륙 0.3초. 라운드 경계·
   미장착·`ball_active` false 는 **현행 즉시 `force_land` 유지**(스냅). 컨트롤러 락 경로에서
   `nimbus_external_control_locked` 를 받으면 `force_land` 가 아니라 `_begin_land(true)` 를 부르고
   LAND 진행은 락 경로에서도 매 프레임 돌아야 한다. 씰: FLY 350 에서 공유 스턴 → 다음 프레임
   state == LAND, y 가 단조 증가, 16프레임 이내 700, 쿨 등록. 라운드 리셋 레그(NR-11)는 스냅 유지.
   반증: 락 경로를 `force_land` 로 되돌리면 "다음 프레임 y == 700" 이라 RED.

## R3. 착지 메모 (Codex 작업 아님, 관제탑이 처리)

- 미추적 테스트 3종은 NR-1 착지에서 제외한다. 후보에서 지울 필요는 없다.
- `loading_i_budget_tripwire` 351/59 는 HEAD 기준선 RED(356/60). 착지 뒤 357/61 로 관제탑이 재정렬.
- 오브 후보 v1 승인. 512×512 정규화(풍운천선무 오브와 같은 규격·마스크)를 이번 rev1 에 포함해
  `assets/sprites/skills/smasher_nimbus_ride_skill_orb.png` 로 넣고, 미승인-아트 로드 생략 분기
  3곳(`battle_resources`·`runtime_perk_icon_renderer`·`smasher_skill_orb_symbol_renderer`)을 걷어내라.
  `.import` 는 에디터 포커스 재임포트로 물질화하고 헤드리스 `--import` 금지.

## R4. 게이트·보고

rev1 접촉 파일 warning scan, `smasher_nimbus_ride_smoke`(확장 씰 포함)·`smasher_wheel_port_smoke`·
`smasher_wheel_rebound_smoke`·`warp_gate_afterimage_smoke`, headless load, `git diff --cached --check`,
실창 캡처 2장 추가(공중 천선무 발동 / 공중 스턴 낙하 중). 반증 RED 로그 4건 인용. 새 SHA 보고.
