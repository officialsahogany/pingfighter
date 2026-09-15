# PW-3 — HUD 범퍼 페이로드: 상대 공 충전 규칙·아이템 뱅크샷·초식구슬 시계방향 회전+개별 쿨 초기화·보스 카드별 쿨 초기화·공속 +30%·히트스톱 훅 (Codex 지시문, 2026-09-15)

> **PW-7 변경(2026-09-16): 아이템 발동 항목 폐기.** 아래 결정 2 및 결정 7의
> 아이템 예외, §1 아이템 충돌 시 `use_slot` 호출, §2.1 아이템 페이로드,
> §2.4 씰 1의 양측 공 발동 기대, §3(iii)의 소모·발동 캡처 요구는 폐기한다.
> 누구 공이든 아이템 슬롯은 반사·기본 링 펄스·`wall_hit`만 유지하며 아이템은
> 소모되지 않는다. 사용 키 경로와 기력구슬 충전은 유지한다.
> 현재 계약: [PW-7 지시문](stage1_wide_feedback_pw7_codex_directive_2026_09_16.md).

기준선: **PW-2 배치 B 착지 커밋 이후 최신 HEAD**(관제탑이 착지 후 복붙 문구에 SHA 를 적어 통보한다. B 착지 전에는 시작하지 마라).
**격리 워크트리·격리 브랜치 `codex/stage1-hud-bumper-payload-20260915` 에서 작업하고 커밋해 SHA 를 보고하라.
본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** 기존 게이트 트리 재사용, 새 완전시딩 금지.
보고서: `docs/stage1_hud_bumper_payload_pw3_report_2026_09_15.md`.
배치 C(아트: 스킬 군집 프레임 비트맵 2장)는 별도 세션·별도 문구. 이 지시문의 A/B 는 런타임만.

## 0. 사용자 결정 (2026-09-15, 확정)

| # | 결정 |
| --- | --- |
| 1 | 기력구슬·플레이어 활주구슬·보스 활주구슬은 공에 맞으면 **구슬이 찌그러지며 공이 움푹 들어가는 연출**(→ Claude FX 레인, 이 지시문 밖) 후 **공속 +30%** 로 튕긴다 |
| 2 | 액티브 아이템 슬롯에 공이 맞고 그 슬롯에 아이템이 있으면 **그 아이템이 발동**(사용 키와 동일). **누가 친 공이든** 발동 |
| 3 | 보스 활주구슬에 공이 닿으면 보스 대시 토큰 **즉시 전부 충전** |
| 4 | 플레이어 활주구슬에 공이 닿으면 플레이어 대시 토큰 **즉시 전부 충전** |
| 5 | 플레이어 기력구슬에 공이 닿으면 기력 **즉시 만충** + 모든 초식 슬롯 쿨타임 **초기화** |
| 6 | 보스 스킬카드에 공이 닿으면 **맞은 카드의 스킬만** 쿨타임 즉시 초기화 |
| 7 | **충전·초기화(3·4·5·6·8)는 "상대가 친 공"에만 발동.** 자기 구슬 파밍 차단(왼쪽 끝 리턴이 자기 기력구슬을 맞히는 구조). 아이템(2)은 소모가 비용이라 예외 |
| 8 | 초식구슬(작은 스킬 오브)은 **군집을 시계방향으로 더 돌려** 1·2번째도 공이 닿기 쉽게 하고, **맞은 초식만** 쿨타임 초기화 |

### 관제탑 가정 (착지 전 확인)

- **A1 회전량 +40°**: 한미량 `base_angle 165 → 205`(33° 간격 유지), 세린 `155 → 195`(32° 유지). 화면 y-down 에서 각도 증가 = 시계방향. 결과 각도 205/238/271/304/337 — 좌상→상→우상, 전부 전장 쪽 반구. 실플레이로 수치 조정(상수 2개).
- **A2 공속 +30% 는 캡 안에서**: `ball_vel *= 1.3` 후 그 프레임 컨텍스트의 `max_ball_speed`(랠리 캡 보너스·리그·날씨 정책 적용값, 임팩트 부스트가 쓰는 같은 상한)로 클램프. 상한을 넘기지 않는다(36px/frame 반응 계약).
- **A3 +30%·찌그러짐·히트스톱은 누구 공이든 항상**(범퍼 샷은 기술로 남긴다). 페이로드만 결정 7.
- **A4 히트스톱 2프레임**: 큰 구슬 3종 접촉에만. 기존 히트스톱 채널(스매시/충격 계열 `battle_feedback_state`)을 재사용, 새 채널 금지. 작은 초식구슬·트레이·카드는 히트스톱 없음.
- **A5 디바운스 0.5초/장애물**: 같은 장애물 연속 접촉(반사 직후 재접촉)에 페이로드가 두 번 붙지 않게. 반사 자체는 매번.
- **A6 `last_hit_by` 가 비어 있으면(서브 직후·리셋) 페이로드 없음**, 반사만.
- **A7 빈 초식 소켓·빈 아이템 슬롯 = 반사만.** 잠긴 슬롯(봉인·잠금 표시)도 반사만.
- **A8 프레임 비트맵 부재 시 폴백**: 각도별 군집 프레임(`player_skill_gauge_full_frame_<base>_<step>_<slots>_hwangyeok_v2.png`)이 새 각도로 없으면 프레임 없이(null) 그린다 — `odins_eye`/`horn_strawberry` 렌더러가 이미 `cluster_frame_texture: null` 로 도는 경로. 배치 C 가 비트맵을 채운다.

## 1. ★현행 구조 (관제탑 실측 — 재조사 금지)

- 공은 마지막 타자를 안다: `ball/ball_frame_motion_controller.gd:600 motion_context["last_hit_by"]`, `ball/ball_update_controller.gd:222,274,839`(`ball_intensity.get_last_hit_by()`, 값 `"player"`/`"boss"`/빈 문자열).
- 아이템 발동 경로: `items/active_item_runtime.gd:619 use_slot(slot_index, owner, registry) -> bool`, 파사드 `items/active_item_runtime_use_facade.gd:6 use_slot(runtime, slot_index, owner, registry)`. 사용 키 입력이 타는 길과 같다 — **여기만 호출**(투척 방향·위치·소모·쿨·튜토리얼 힌트 전부 그 안).
- 초식 쿨: `characters/smasher_skill_state.gd:26 reset_cooldowns()`(전부), 개별은 `cooldowns` 딕셔너리(키 = skill_name) — `erase(skill_name)` 이 개별 초기화. 세린 `viper_skill_state.gd`, 다른 캐릭터 `commando_skill_state.gd`/`blacksmith_skill_state.gd` 도 같은 형태인지 확인해 공통 API `reset_slot_cooldown(skill_name)` 를 각 상태에 추가(있으면 재사용).
- 슬롯 → 스킬 이름: `hud/stage1_pillar_ui_layout.gd:build_skill_orb_context` 가 `skill_config` 스냅샷에서 슬롯별 스킬을 만든다(`skill_slots`/`slot_skills` 키는 실측해 보고). 장애물 id `skill_orb_<i>` 의 i 는 이 슬롯 순서와 같다(PW-2 §3.1).
- 대시 토큰: 플레이어 `characters/smasher_dash_state.gd:49 refill_tokens()`(캐릭터 공통인지 확인 — 세린/포수/대장장이 대시 상태 이름), 보스 `ai/boss_ai_state.gd:790 boss_dash_tokens = boss_dash_max_tokens`(리셋 함수 안) → `refill_dash_tokens()` 공개 메서드 추가.
- 기력: owner `special_gauge` / `special_gauge_max`(`battle_draw_pillar_context.gd:38-39`). 공 경로에서 owner 값을 만질 땐 **결과 dict 로 돌려주고 프레임 끝에 적용**(GRT-049: 충돌 중 `owner.set` 은 프레임 끝 스냅샷에 환불된다). `_process_*` 는 `scene` dict 에 `special_gauge` 를 쓰는 형태로.
- 보스 카드 쿨: `stages/stage1/stage1_{dalji,pododaejang,gaksital}_boss_skill_cooldown_state.gd` + 산적 `tower_sanjeok_combat_state`. 카드 순서는 `boss_skill_card_hud_spec` 트레이 스택 순서 = 각 상태의 스킬 목록 순서. PW-2 B 의 `boss_card_tray` 사각 장애물을 **카드별 `boss_card_<i>` 사각**으로 쪼갠다(트레이 캡 영역은 반사만).
- 궤도·프레임: `hud/stage1_pillar_ui_layout.gd:30-41 get_skill_orb_slot_layout` 이 캐릭터별 `base_angle/angle_step`, `hud/smasher_skill_orb_layout.gd` 가 슬롯 중심·`get_cluster_bounds`. 프레임 비트맵 경로 `resources/battle_core_texture_paths.gd:10-11`(파일명에 각도 인코딩). PSO 프리웜 `core/battle_pso_prewarmer.gd:1067-1071` 이 세린 프레임을 워밍.
- 속도 상한: `ball/ball_update_context.gd` 의 `_apply_league_speed_policy`/`_apply_weather_speed_policy`/`_apply_rally_speed_cap_bonus` 가 `max_ball_speed` 를 컨텍스트에 확정. `_process_hud_obstacle` 은 그 값으로 클램프.
- PW-2 B 가 만든 것(착지 후 확인): `check_hud_obstacles`, `EVENT_HUD_OBSTACLE`, `_process_hud_obstacle`, `hud_obstacle_hit_state`, `battle_hud_obstacle_layout.build_obstacles`, `get_field_anchors`.

## 2. 배치 A — 페이로드·규칙·속도·히트스톱

### 2.1 페이로드 해석기 (신설 `scripts/ball/hud_obstacle_payload_resolver.gd`)

`resolve(obstacle_id: String, last_hit_by: String, context, deps) -> Dictionary` 가 아래 표를 구현하고 `_process_hud_obstacle` 이 반사 직후 호출한다. 반환은 `scene` 에 합칠 결과 키(`special_gauge` 등)와 부수효과 호출 결과 로그(`applied: Array[String]`).

| 장애물 id | 조건 | 페이로드 | 속도 +30% | 히트스톱 |
| --- | --- | --- | --- | --- |
| `player_gauge` | `last_hit_by == "boss"` | `special_gauge = special_gauge_max`, 캐릭터 skill_state `reset_cooldowns()` | 항상 | 2f |
| `player_dash` | `"boss"` | 플레이어 dash_state `refill_tokens()` | 항상 | 2f |
| `boss_orb` | `"player"` | `boss_ai_state.refill_dash_tokens()` | 항상 | 2f |
| `skill_orb_<i>` | `"boss"` ∧ 슬롯 i 에 초식 있음 ∧ 잠김 아님 | 그 초식만 `reset_slot_cooldown(name)` | 없음 | 없음 |
| `item_slot_<i>`(트레이 사각을 슬롯별로 쪼갬) | 슬롯 i 에 아이템 있음(누구 공이든) | `use_slot(i, owner, registry)` — 반환 false 면 페이로드 없음으로 기록 | 없음 | 없음 |
| `boss_card_<i>` | `"player"` ∧ 카드 i 스킬 존재 | 그 보스 스킬 쿨 0 | 없음 | 없음 |
| 그 외(트레이 캡·빈 소켓·빈 슬롯) | — | 없음 | 없음 | 없음 |

- 디바운스(A5): `hud_obstacle_hit_state` 에 `last_payload_msec[id]`; 0.5초 안 재히트는 페이로드 생략(반사·펄스는 유지).
- 페이드백: 페이로드가 실제로 붙은 히트는 펄스 강도 1.0(기본 0.58), 사운드는 기존 큐 재사용 — 충전은 `play_gauge_full`류가 있으면 그것, 없으면 `play_wall_hit` 만. **새 오디오 자산 금지**(예산 227).
- 오버드라이브 반사 집합·황금 궤적 미지급은 PW-2 B 그대로.

### 2.2 속도·히트스톱

- `_process_hud_obstacle`: 큰 구슬 3종(`player_gauge`/`player_dash`/`boss_orb`)이면 반사 뒤 `ball_vel = ball_vel.normalized() * minf(ball_vel.length() * 1.3, max_ball_speed)`, `feedback.request_hitstop(2)`(기존 채널 이름은 실측). 작은 오브·사각은 반사만.

### 2.3 궤도 회전 (결정 8)

- `get_skill_orb_slot_layout`: 한미량 `base_angle 205`, 세린 `195`(A1). 상수는 캐릭터별 딕셔너리 그대로.
- 프레임 텍스처 키/경로: 파일명 각도를 새 값으로(`_205_33_5_`, `_195_32_5_`). **파일이 없으면 `_texture_spec` 이 null 을 주고 렌더러는 프레임 없이**(A8) — 로드 실패 경고가 나면 안 된다(존재 검사 후 spec 등록, 또는 spec 을 optional 로). PSO 프리웜 `:1067` 도 null 허용.
- 파생 소비자(툴팁 호버 rect·콤보 게이지 `build_combo_rect`·보스 카드 avoid rect·`get_cluster_bounds`·PW-2 `get_field_anchors.skill_orb_centers`)가 전부 궤도 함수에서 나오는지 확인. 각도 리터럴 165/155 를 다른 파일에서 쓰는 곳은 `rg -n "165\.0|155\.0|198\.0" godot/scripts/hud` 로 잡아 표로.

### 2.4 씰 (배치 A)

1. `hud_bumper_payload_resolver_smoke.gd`: 표의 7행 × (조건 충족 / 미충족) 전부. 특히 `player_gauge` 를 `"player"` 공이 맞히면 **아무 페이로드 없음**(결정 7), `item_slot_1` 은 `"player"`/`"boss"` 둘 다 발동, 빈 슬롯/빈 소켓 무시, 디바운스 0.5초, `last_hit_by == ""` 무시. `use_slot` 은 실제 `active_item_runtime` 로(페이크 금지) — 던지기 아이템 1종·즉발 1종.
2. `hud_bumper_speed_cap_smoke.gd`: 속도 20 → 26; 상한 30 에서 28 → 30(캡); 작은 오브는 불변.
3. `hud_bumper_gauge_refund_smoke.gd`(GRT-049 반증): 실제 프레임 드라이버로 한 프레임 돌려 프레임 끝 `owner.special_gauge == max` 이고 다음 프레임에도 유지(환불 없음).
4. `skill_orb_orbit_rotation_smoke.gd`: 한미량 5슬롯 각도 205..337, 모든 오브 중심이 게이지 중심보다 위(y 작음) 또는 오른쪽; 세린 195..323; `get_field_anchors.skill_orb_centers` 와 궤도 함수 일치; 프레임 텍스처 부재 시 경고 0·null 폴백.
5. `boss_card_per_slot_bumper_smoke.gd`: 카드 2장 트레이에서 위 카드 사각 히트 → 슬롯 0 만 쿨 0, 슬롯 1 유지; 캡 영역 히트 → 반사만.
6. PW-2 씰 전부 GREEN 유지(장애물 id 가 `boss_card_tray`/`item_tray` 에서 슬롯별로 바뀌므로 그 씰은 개정, 사유 표).

**반증**: (a) 결정 7 조건을 빼면 씰 1 RED, (b) 클램프를 빼면 씰 2 RED, (c) `owner.set` 직접 쓰기로 바꾸면 씰 3 RED(환불 재현), (d) 각도를 165 로 되돌리면 씰 4 RED.

## 3. 배치 B — 실창 검증

- Vulkan 래퍼(`-AllowDuringPlay`): 16:9 에서 (i) 보스 공이 기력구슬 히트 → 게이지 만충·초식 링 전부 준비·펄스, (ii) 플레이어 공이 보스 오브 히트 → 보스 토큰 2/2, (iii) 아이템 트레이 슬롯 히트 → 아이템 소모·발동 연출, (iv) 회전한 군집 캡처(프레임 없음 폴백 상태), (v) 히트스톱 프레임 로그(2f). 각 캡처 전후 owner 값 표.
- 게이트: headless·경고 스캔(-Paths)·diff --check·CI/pre-push 락스텝·기준선 RED 분리.

## 4. 배치 C — 아트 (별도 세션, Codex imagegen, `.claude/skills/ui-hud-generation/SKILL.md`)

- `player_skill_gauge_full_frame_205_33_5_hwangyeok_v2.png`, `player_skill_gauge_full_frame_195_32_5_hwangyeok_v2.png`: 기존 v2 프레임과 같은 레시피(게이지 링·상단 보석·금속 소켓·연결 사슬)를 새 각도로. 소스 공간 250x650, 게이지 중심 (141, 559) 유지 — 소켓만 새 각도. 관제탑(Claude)이 알파·소켓 중심 좌표 실측으로 승인 후 승격. **A1 각도가 실플레이로 확정된 뒤에만 시작.**

## 5. 금지·보고

- 밸런스 상수(패들·공 기본 속도·쿨 시간)·새 오디오·새 비트맵(배치 C 제외)·예측 AI·온라인·탑 비전투 무변. 찌그러짐 연출은 이 지시문 밖(Claude).
- 보고서: 기준 HEAD·tip·페이로드 표 실행 로그·`last_hit_by` 값이 나오는 경로 실측·각 캐릭터 dash/skill 상태 API 표·궤도 리터럴 감사 표·캡처·A1~A8 판정·미해결.
