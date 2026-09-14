# 근두운비행 실플레이 2차 피드백 지시문 3건 (2026-09-14)

착지 기준: 본 트리 `f97507871` 이후 최신 HEAD 재스냅샷. 각각 격리 워크트리·격리 브랜치에서 작업하고
커밋해 SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑. 새 완전시딩
트리 금지(잠기지 않고 `status --porcelain` 0 인 기존 게이트 트리 재사용).

사용자 실플레이 결정 (2026-09-14):
1. **봉인은 "장착 중"이 아니라 "비행 중"에만.** 한령탄·건곤환문을 근두운비행과 같이 지니고 있어도
   평소(걷는 상태)에는 쓸 수 있어야 한다. 지금은 장착만 해도 막힌다(결함).
2. **발밑 구름은 따로 그리지 않는다.** 한미량 픽셀 시트 자체가 구름을 타고 있으므로 NR-1 의 임시
   발밑 구름 host(Sprite2D 3장)는 제거. 대신 **시트의 구름 자체를 더 풍성한 뭉게구름으로** 그린다.
3. 도약 연출(NR-FX-2 B)은 유지하되 시트의 구름 발치에 붙인다. NR-FX-2 A(발밑 구름 셰이더)는 폐기.

순서: **NR-3 착지 → NR-FX-2 rev1 시작.** NR-ART-1 은 독립 병렬.

---

## NR-3 (Codex 레인) — 비행 중에만 봉인 + 임시 발밑 구름 host 제거

브랜치 `codex/smasher-nimbus-seal-airborne-20260914`. 게이트 트리 `C:/codex_gate_trees/mi_e_bf763d0_20260910`
(detached `434fc85f3`, 캐시 시딩 완료) 재사용.

### 현행 (관제탑 실측)

- 봉인 술어 `smasher_skill_config.is_skill_sealed_by_nimbus(:311)` = `is_skill_equipped("nimbus_ride") and
  skill_name in ["plasma","warp_gate"]`. 소비자: `smasher_plasma_state._can_start_charge/_is_input_blocked`,
  `smasher_warp_gate_state.update_input/_can_activate`(둘 다 `deps.skill_config` 경유), 스냅샷
  `get_snapshot():244 nimbus_sealed_skills`(캐시, 장착 변경 시만 갱신), 툴팁 `:904` 잠금 첫 행,
  슬롯 렌더러 `smasher_skill_orb_slot_renderer.gd:287` 어둡게.
- 근두운 상태 `smasher_nimbus_ride_state.is_airborne()`(LAUNCH/FLY/LAND). 두 초식 상태의 `deps` 에
  `smasher_nimbus_ride_state` 가 이미 실려 있다(`ball_dependency_context`·`battle_update_*_deps_builder`).
- 발밑 구름 host: `smasher_nimbus_cloud_host.gd`(Sprite2D 3장), 상태 `:46 prewarm_assets` 가 생성,
  `:58 PREDELETE` free, `get_actor_draw_context():229 "cloud_host"`, 렌더러
  `stage1_player_actor_renderer.gd:640-643 sync_state`, `force_land()` 의 `clear()`.
- 문구: `smasher_skill_config.gd:63` 설명 마지막 줄 "장착 중에는 한령탄·건곤환문을 쓸 수 없습니다.",
  EN `:385~` "sealed while equipped", `language_settings_data.gd` 5 로케일, 비급 detail
  `runtime_perk_catalog.gd:417`, 툴팁 잠금 행 "잠금 · 근두운비행 장착 중 사용 불가".

### 할 일

1. 술어를 **상태 소유**로: `smasher_nimbus_ride_state.is_sealing_skill(skill_name) -> bool` =
   `is_airborne() and skill_name in ["plasma","warp_gate"]`. `skill_config.is_skill_sealed_by_nimbus` 는
   삭제하거나 `(skill_name, nimbus_state)` 위임형으로 바꿔 **장착만으로 true 가 되는 경로를 없앤다**.
   두 초식 상태는 `deps.smasher_nimbus_ride_state` 로 묻는다(`has_method` 가드, 없으면 false).
2. 툴팁·슬롯: 스냅샷 캐시(`nimbus_sealed_skills`)는 장착 변경 시만 갱신되므로 비행 여부를 담을 수
   없다 → 스냅샷에서 그 키를 **빼고**, 렌더러가 hover/actor 컨텍스트의 `nimbus_ride.airborne`(이미
   `battle_draw_actor_context` 가 싣는다)을 읽어 잠금 행·어둡게를 결정한다. 이륙 다음 프레임에 잠기고
   착지 다음 프레임에 풀린다. 잠금 행 문구 "잠금 · 근두운비행 비행 중 사용 불가".
3. 지상 S 홀드(건곤환문 0.5초)와 S 더블탭(근두운 250ms)이 이제 공존한다: 더블탭 두 번째 탭을 홀드해도
   근두운이 먼저 LAUNCH 로 들어가 `is_airborne()` 이 true 가 되므로 건곤환문은 막힌다 — 이 순서를 씰로
   못 박아라(같은 프레임에 둘 다 발동 금지). 허공환영 양보 규칙은 무변.
4. 문구 7 로케일: "장착 중에는" → "비행 중에는"(EN "while airborne", ZH 飞行时, JA 飛行中は,
   ES/PT/RU 대응). 비급 detail 도 같이. 초식 이름은 기존 명칭 그대로(rev1 R1).
5. **임시 발밑 구름 host 제거**: `smasher_nimbus_cloud_host.gd`(+.uid) 삭제, 상태의 `_cloud_host`·
   `prewarm_assets` 내용·PREDELETE·`clear()` 호출·컨텍스트 `cloud_host` 키 제거(8키 → 7키), 렌더러
   `:640-643` sync 호출 제거, `smasher_wheel_cloud_fx_host` 의 테스트용 load 카운터는 유지(NR-FX-1 씰).
   `prewarm_assets_step` 은 남기되 no-op 이 아니라 **상태 등록 자체를 부트 계획에서 빼라**(
   `battle_boot_warmup_plan.gd:225`, `battle_boot_resource_prewarm_controller.gd:1870`,
   `battle_scene_update_prewarm_key_sets.gd:63,127`, `battle_scene_update_prewarm_plan.gd:77` —
   프리웜할 자산이 없는 모듈을 계획에 두면 `loading_i_budget` scripts 계수만 차지한다). 계수가 356 으로
   내려가면 `loading_i_budget_tripwire_smoke` 상한을 **실측으로 내려 조여라**(ca7e458ea 선례).
   `smasher_nimbus_ride_windowed_qa.gd` 의 구름 host 관측 레그는 제거.

### 씰 (`smasher_nimbus_ride_smoke.gd` 개정)

- NR-09 개정: 장착만 → 한령탄 W 홀드 1초에 충전 시작·기력 소모, 건곤환문 S 0.6초 홀드 발동(지상 정상).
  FLY 350 → 둘 다 미발동. LAND 도 봉인. 착지 다음 프레임 → 다시 정상.
- NR-09b: S 더블탭 둘째 탭 홀드 유지 0.6초 → LAUNCH 진입, 건곤환문 미발동(같은 프레임 동시 발동 0).
- NR-16 개정: 7 로케일 설명이 "비행 중" 계열 문구를 포함하고 "장착 중" 계열 미포함.
- 툴팁: 실제 컨텍스트로 지상 → 잠금 행 없음, FLY → 잠금 행, 착지 → 없음(스냅샷 캐시 무관).
- 컨텍스트 키 집합 7키 고정, `cloud_host` 부재. 부트 계획에 `smasher_nimbus_ride_state` 없음.
- 반증: 술어를 `is_skill_equipped` 로 되돌리면 NR-09 지상 레그 RED / 툴팁을 스냅샷 키로 되돌리면
  툴팁 레그 RED / 계획에 상태 등록을 남기면 계수 레그 RED.

게이트: 위 씰 + `smasher_plasma_parity_smoke`·`warp_gate_afterimage_smoke`·`smasher_nimbus_cloud_trail_render_smoke`·
`loading_i_budget_tripwire_smoke`, 접촉 파일 warning scan, headless load, `git diff --cached --check`,
실창 캡처 2장(지상에서 한령탄 충전 중 툴팁 잠금 없음 / FLY 툴팁 잠금).

---

## NR-ART-1 (Codex 스프라이트 레인) — 한미량 픽셀 시트의 구름을 풍성한 뭉게구름으로

브랜치 `codex/smasher-pixel-cloud-fuller-20260914`. 라우팅: `.claude/skills/sprite-generation/SKILL.md`.

### 대상 (승인 픽셀 시트 5장, `scripts/resources/smasher_pixel_textures.gd:5-9`)

| 시트 | 그리드 | 셀 |
| --- | --- | --- |
| `assets/sprites/smasher/hanmiryang_pixel_idle_v1_4x2_160.png` | 4x2 | 8 |
| `hanmiryang_pixel_left_v1_4x2_160.png` | 4x2 | 8 |
| `hanmiryang_pixel_right_v1_4x2_160.png` | 4x2 | 8 |
| `hanmiryang_pixel_attack_left_v2_4x4_160.png` | 4x4 | 16 |
| `hanmiryang_pixel_attack_right_v3_4x4_160.png` | 4x4 | 16 |

각 셀 160px, 캐릭터 발밑에 납작한 크림색 구름(현재 폭 ≈ 셀의 45%, 높이 ≈ 셀의 12%). 그리드는
`(cols, rows, frames)` 를 시트별로 위 표대로 선언(이미지 크기로 추론 금지).

### 아트 디렉션 (Claude 지정)

- **캐릭터 픽셀은 1픽셀도 바꾸지 않는다.** 변경 마스크 = 구름 영역(캐릭터 알파 bbox 아래 + 구름 기존
  bbox 를 상하좌우로 확장한 영역)뿐. 씰: 캐릭터 bbox 내부 픽셀 diff 0.
- 구름: 현재의 얇은 띠 → 적운 덩이. 높이 ≈ 셀의 22~26%(약 2배), 폭 ≈ 셀의 55~60%, 위쪽에 둥근 봉우리
  3~4개(중앙이 가장 높고 좌우로 작아짐), 아래는 평평하게 다듬어 "타고 있는 발판" 감. 작은 꼬리
  소용돌이 1개는 유지해도 좋다. 발은 구름 윗면에 묻히지 않고 지금처럼 그 위에 선다.
- 팔레트: 기존 크림 3톤(하이라이트/본체/그늘)+테두리 톤 **그대로**, 새 색 금지. 픽셀 스케일 동일
  (1:1, 안티에일리어싱 없음, 나눔 필터 없음).
- 프레임 간 일관성: idle/walk 8프레임의 구름은 같은 형태에 상하 1~2px 부유만, attack 16프레임은 몸
  기울기에 따라 좌우 1~3px 밀림만. 프레임마다 형태가 달라지면 반려.
- 셀 여백: 구름 확장 후에도 셀 하단/좌우 여백 ≥ 4px(GRT-059: 여백이 패들 배율과 함께 커진다).
  구름 하단선은 현재와 같은 y(발판 앵커 유지, GRT-052).

### 산출과 런타임

- 신규 파일 `_v2` 로 저장(`hanmiryang_pixel_idle_v2_4x2_160.png` 등 5장). 원본 v1 은 삭제하지 않는다
  (실행 중 세션이 로드한 리소스 유지). 승인 전엔 `docs/art_candidates/smasher_pixel_cloud_v2/` 에
  후보 + 5장 확대 대조 시트(v1/v2 나란히, 4배 확대) + 각 시트 첫 프레임 diff 마스크 이미지.
- 승인 후: `smasher_pixel_textures.gd` 경로 5개 → v2, `player_sprite_body_insets.gd:102~` 해당 항목을
  **실측 재생성**(구름이 커지면 알파 bbox 가 바뀐다; 벽 슬라이드 인셋 표 재생성 도구가 있으면 그것으로),
  관련 manifest/프리웜 목록에 v2 등재, `.import` 는 에디터 포커스 재임포트(헤드리스 `--import` 금지).
  판정(패들 rect)은 무변임을 씰로(GRT-059 표시 전용).
- 씰: 5장 그리드·셀 크기·프레임 수 불변, 캐릭터 bbox diff 0, 구름 bbox 높이 ≥ 1.8×v1, 하단선 y 동일,
  팔레트 집합 ⊆ v1 팔레트, 셀 여백 ≥ 4px. 실창 캡처 2장(지상 idle / 비행 중, 760x750).

**후보는 관제탑 아트 검토(캐릭터 읽힘·구름 실루엣·팔레트) 뒤에만 승격한다.** 승인 전 런타임 경로 교체 금지.

---

## NR-FX-2 rev1 (Claude FX 레인) — A 폐기, B(도약 버스트)만

기존 `docs/smasher_nimbus_ride_fx2_claude_handoff_2026_09_14.md` 를 다음으로 개정한다. **NR-3 착지 뒤 시작**
(발밑 host 가 사라진 트리에서). 브랜치 `claude/smasher-nimbus-launch-fx-20260914`.

- §2.A(발밑 구름 셰이더·언더글로우·낙하 알갱이) **전부 폐기**. 발밑 구름은 시트가 그린다.
- §2.B 도약 3막은 유지하되 대상이 host 스프라이트가 아니라 **버스트 파티클만**: 0~0.25 는 발치에서
  작은 구름 알갱이가 모이는 흡입(GPUParticles2D, amount ≤ 16, 안쪽으로 향하는 속도, lifetime 0.25),
  0.25 첫 통과 프레임에 버스트 1회(amount 28, 아래쪽 반구, 풍운천선무 burst 머티리얼 재사용),
  0.5~0.8 잔여 낙하. 앵커 = `cloud_anchor`(패들 하단 중앙) 를 0~0.25 구간만 `+offset_y` 로 바닥 기준,
  이후 lerp 합류(원안 그대로).
- 신규 host `characters/smasher_nimbus_launch_fx_host.gd`(`battle_field_fx_host` 공통 부착 API,
  GRT-062 경계 정리, GRT-045 클립, GRT-039 보간 OFF). 상태 컨텍스트 스키마는 NR-3 뒤의 **7키** 그대로,
  새 키 금지. 부트 프리웜에 host 를 등록하고 `loading_i_budget` 상한을 실측으로 동반 조정.
- 씰 §3 에서 1·3·4 의 "구름 스프라이트 scale/stretch/squash" 레그는 삭제, 대신 흡입 파티클
  emitting 구간(0~0.25 만)·버스트 1회·force_land 정리·7키 불변·RNG 차분·머티리얼 인스턴스 고정 6레그.
  캡처 3장(흡입 0.15초 / 버스트 0.35초 / 잔여 0.7초). 프레임 비용 ≤ 0.10ms/frame(LAUNCH 중).

---

## NR-4 (Codex 레인) — 비행 중 지면 그림자를 바닥에 고정하고 높이에 따라 축소

사용자 확인 질문(2026-09-14): "그림자는 바닥에 붙어 있고 높이에 따라 커지고 작아지나?" → **현재 미구현.**
근두운 비행 중 그림자가 패들을 따라 떠오른다(캡처 `02_fly_350.png` 에서 구름 바로 밑 타원).

### 현행 (관제탑 실측)

`stage1_player_actor_renderer.gd:502-535` 지면 그림자는 이미 두 컨텍스트 키로 세린 제트팩을 지원한다:
`viper_jetpack_floor_y`(그림자 y, 없으면 `player_pos.y` = 패들 추종)와 `viper_jetpack_altitude_ratio`
(0→1 에서 크기 1.0→0.58, 알파 ×1.0→0.62). 생산자는 `viper_jetpack_state.gd:259,271,274` 의 컨텍스트와
`viper_skill_context_builder.gd:71,77,114`. 근두운은 이 키를 내지 않는다.

### 할 일

- `smasher_nimbus_ride_state.get_actor_draw_context()` 가 아니라 **actor 컨텍스트 빌더**
  (`battle_draw_actor_context.gd`, 근두운 `nimbus_ride` 딕셔너리를 싣는 자리)에서 스매셔이고 근두운이
  airborne 이면 `context["viper_jetpack_floor_y"] = player_floor_y`(= 750 − paddle_height, 이미 config 에
  있음)와 `context["viper_jetpack_altitude_ratio"] = clamp(offset_y / 350, 0, 1)` 을 설정한다. 키 이름은
  호환 식별자라 그대로 쓴다(개명 금지). 근두운 컨텍스트 7키는 불변(`offset_y` 로 계산 가능).
- LAND 낙하 중에도 같은 규칙(높이에 따라 자연히 커짐). IDLE 이면 키를 내지 않는다(패들 추종 = 현행).
- 세린과 충돌 없음(캐릭터 분기). 필러 컨텍스트 경로(`battle_draw_pillar_context`)는 그림자를 안 그리니
  무변.

### 씰 (`smasher_nimbus_ride_smoke.gd` 레그 추가)

- FLY offset 350 의 actor 컨텍스트: `viper_jetpack_floor_y == 700`, `altitude_ratio == 1.0`; offset 175 →
  0.5; IDLE → 두 키 부재. LAND 중간 → 0 < ratio < 1.
- 렌더러 관통: 기록형 canvas 로 `draw_soft_shadow_ellipse` rect 의 y 가 offset 350 에서도 바닥 기준
  (700 + paddle_h − 6)이고 폭이 IDLE 대비 0.58 배(±1px).
- 반증: 빌더에서 키 설정을 빼면 렌더러 레그 RED(rect y 가 350 대).
- 실창 캡처 1장(FLY 350, 그림자가 바닥에 작게).

게이트: 위 씰 + `viper_jetpack_port_smoke`(세린 무변), 접촉 파일 warning scan, headless load,
`git diff --cached --check`. 브랜치 `codex/smasher-nimbus-ground-shadow-20260914`, 게이트 트리
`mi_e_bf763d0`(detached `cf6275740`) 재사용, 기준은 본 트리 최신 HEAD 재스냅샷.

---

## NR-ART-2 (Codex 이미지 레인) — 근두운비행 비급 표지 아이콘

실플레이 3차(2026-09-14): 카드 선택에서 근두운비행 비급만 책 그림이 아니라 초식 오브가 나온다.
원인: `hud/runtime_perk_icon_renderer.gd:297 MANUAL_ICON_PATHS` 에 `unlock_nimbus_ride` 항목이 없어
`UNLOCK_ALIASES` 오브로 폴백(주석 그대로의 설계). 표지 아트가 없었기 때문.

- 산출: `assets/sprites/perks/smasher_nimbus_ride_manual_icon.png` 256×256 RGBA + 같은 이름
  `_manifest.json`(한령탄 `smasher_hanryeongtan_manual_icon_manifest.json` 스키마 그대로).
- 생성 레시피(한령탄 manifest 준용): 조선 선장본 무공 비급 — 낡은 남색·먹빛 한지 표지, 왼쪽 오침
  제본 노출, 오른쪽 세로 제목띠(글자 없음), 표지 중앙에 근두운비행 오브 인장(승인 오브
  `skills/smasher_nimbus_ride_skill_orb.png` 의 소용돌이 구름 + 바람 두 줄기 문양을 인장으로 단순화).
  가죽·금속 모서리·서양식 코덱스·읽히는 글자·UI 프레임·그림자 금지, 평면 마젠타 크로마 배경.
  `remove_chroma_key.py --auto-key border --soft-matte --transparent-threshold 12 --opaque-threshold 220
  --despill` → 256 Lanczos → 254 인셋 1px 패딩. 다른 스매셔 비급 12종과 같은 책 크기·기울기·명도.
- 등록: `MANUAL_ICON_PATHS["unlock_nimbus_ride"]` 추가. 프리웜 목록에 비급 표지가 열거돼 있으면 등재,
  `.import` 는 에디터 포커스 재임포트.
- 씰: `file_exists` + 256×256 RGBA + alpha bbox 가 다른 스매셔 비급 표지 범위(예: 한령탄 [29,13,234,240])
  ±12px 안, `MANUAL_ICON_PATHS` 의 스매셔 `unlock_*` 13종 전부 표지 보유(폴백 0) 레그. 실창 캡처 1장
  (카드 선택 화면에서 근두운비행 비급이 책으로).
- 승인: 후보 PNG 를 `docs/art_candidates/smasher_nimbus_ride/manual/` 에 올리고 관제탑 검토 뒤 승격.

---

## NR-5 (Codex 레인) — 실플레이 3차: 투척 중 강제 착지 결함 + 비행 중 기력 획득 차단 + 드레인 30/초

사용자 결정 (2026-09-14):
1. **결함**: 비행 중 투척류 아이템을 쓰면 즉시 바닥으로 내려간다.
2. 비행 중(LAUNCH/FLY/LAND)에는 패들이 공에 닿아도 **기력 획득 없음**(잔상 반사 포함).
3. 드레인 **40 → 30/초**.

### 현행 (관제탑 실측)

- 결함 경로: `smasher_player_controller.gd:535 _is_active_item_control_locked` = 아이템 런타임
  `is_player_control_locked()` = `active_item_runtime_context_facade.gd:10` **투척 포즈 락
  (`throw_controller.is_player_control_locked`) or 벽 설치 중**. 컨트롤러가 이를
  `nimbus_external_control_locked` 로 넘기고, 상태 `:95-103` 은 `blocked` 이면 `_begin_land(true)`
  (NR-3 rev 빠른 낙하). 즉 투척 포즈 0.3초 락이 스턴과 같은 취급을 받는다.
- 기력 획득: `ball/paddle_bounce_event_router.gd:57` `not _is_dash_gauge_gain_blocked(deps)` 게이트 —
  `:145` 가 `deps.dash_state` 의 active/recovering 을 본다. 잔상 반사도 같은 `register_player_hit`
  경로이며 `_build_afterimage_bounce_deps` 는 `smasher_nimbus_ride_state` 를 지우지 않는다.
- 드레인: `smasher_nimbus_ride_state.gd:8 DRAIN_PER_SECOND := 40.0`. 문구 "초당 기력 40"
  `smasher_skill_config.gd:63`, EN `:382`, `language_settings_data.gd:2691,2729,2767,2805,2843`,
  툴팁 dim "기력 40/초" `smasher_skill_orb_tooltip_renderer.gd:42`.

### 할 일

1. 외부 락을 두 등급으로 나눈다. **착지 락** = 공유 스턴(`_is_shared_player_stun_active`) +
   `player_skill_input_locked` + 허공환영 충전 락(현행 유지). **유지 락** = 아이템 런타임 락(투척
   포즈·벽 설치): 비행을 유지한 채 그 프레임의 W/S 상승·하강 입력만 무시하고(고도 유지), 드레인·
   잔상 갱신은 계속, 더블탭 버퍼는 버린다. 컨트롤러는 `nimbus_external_control_locked` 대신
   `nimbus_land_lock`/`nimbus_hold_lock` 두 키를 config 에 넣고 상태는 그걸로 분기.
2. `paddle_bounce_event_router.gd` 에 `_is_nimbus_gauge_gain_blocked(deps)` (=
   `deps.smasher_nimbus_ride_state.is_airborne()`, has_method 가드)를 `:57` 게이트에 AND 로 추가.
   콤보 `register_hit`·타격 연출·아이템 게이지 드레인 경로는 무변. 캐릭터 정보창의 획득 산식 표시
   (`character_info_overlay_stats_presenter.gd:1675 compute_gauge_gain_per_hit`)는 산식 자체가 아니라
   게이트라 무변이지만, 비행 중 값이 0 으로 보이길 원하면 별도 결정(이번엔 무변).
3. `DRAIN_PER_SECOND := 30.0`. 문구 7 로케일 "초당 기력 40" → 30, 툴팁 dim "기력 30/초". 설명에 한 줄
   추가(7 로케일): "비행 중에는 공을 받아쳐도 기력을 얻지 못합니다." (`description_max_lines` 7 안에서
   300px 랩 실측, 넘치면 기존 줄과 합쳐라). NR-1 지시문 §0 표 동기.

### 씰 (`smasher_nimbus_ride_smoke.gd`)

- NR-20 투척: FLY 350 에서 `active_item_runtime.is_player_control_locked()` 가 12프레임 true 인
  픽스처 → 12프레임 뒤에도 `state == FLY`, `offset_y == 350`, 그 동안 W 홀드해도 offset 불변, 기력은
  12프레임분 드레인(=6.0). 공유 스턴은 여전히 LAND(NR-18 유지). 반증: 유지 락을 착지 락으로 되돌리면 RED.
- NR-21 기력: FLY 에서 패들 접촉 → `special_gauge` 불변(지상 접촉은 +50), 잔상 반사도 불변, 콤보
  카운트는 +1. 반증: 게이트 제거 → RED.
- NR-07 개정: 120프레임 = 60 소모, 기력 3 → 6프레임 뒤 0. NR-01 개정: 0.8초 뒤 476(±0.5).
- NR-16 개정: 7 로케일 "30" 포함·"40" 미포함, 기력 획득 불가 문구 포함.

게이트: 위 씰 + `active_item_throw_*_smoke` 중 투척 락 관련 1종 + `smasher_plasma_parity_smoke` +
접촉 파일 warning scan + headless load + `git diff --cached --check`, 실창 캡처 1장(비행 중 투척 직후
고도 유지). 브랜치 `codex/smasher-nimbus-playtest3-20260914`, 게이트 트리 `mi_e_bf763d0`(detached
`f21614b93`) 재사용, 기준은 본 트리 최신 HEAD 재스냅샷.
