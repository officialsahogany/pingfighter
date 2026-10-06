# 지굴왕 비전 · 땅굴파기 — 비전초식 5번째 구현 계약

스테이지2 지굴왕(두더지왕, 변형 id `molewang`)의 보스 스킬 **땅굴파기**(내부 id
`tunnel_raid`)를 모든 캐릭터가 쓰는 플레이어 비전초식으로 옮긴다. 달지 연환팽이,
각시탈 부채던지기, 청린귀 지맥진동, 연묘 봉혼궤에 이은 5번째이며, **플레이어가
자기 골문을 비우는 첫 비전초식**이다.

정본은 이 문서다. 🔶 표시 값은 실플레이 뒤 사용자가 확정할 기본안이며, 바꿀 때는
`common_skill_catalog.gd` 상수와 `molewang_vision_chosik_state.gd` 상수만 고친다.

## 0. 사용자 결정 (2026-10-05)

- "비전초식 만들자" → 보스 스킬 고르기에서 **"두더지왕 - 땅굴파기"**.
- 동작 방식 세 안(원본 그대로 잠행 / 흙길 기습 / 땅굴 이동) 중 **"원본 그대로 잠행"**:
  내 캐릭터가 직접 땅을 파고 보스 발밑에서 솟아 들이받는다(보스 기절·넉백). 비운
  골문은 원본처럼 판 자리에서 튀는 바위가 잠깐 막는다.

## 1. 원본 땅굴파기 (보스판, `stage2_molewang_boss_state.gd`)

| 단계 | 길이 | 하는 일 |
|---|---|---|
| dig | 0.50초 | 제자리에서 가라앉는다. 판 자리에서 바위벽(8개, 5초 유지 뒤 하나씩 무너짐)이 자기 줄에 튄다. |
| travel | 0.67초 | 흙더미 자국 10개를 남기며 땅속으로 플레이어 발밑까지 간다. |
| emerge | 0.50초 | 솟으며 플레이어와 겹치면 기절 60프레임 + 넉백 14px/프레임(18프레임, 감쇠 0.90). 한 번만. |
| return | 0.83초 | 땅속으로 제자리에 돌아간다. 이 동안 보스는 공을 치지 못한다. |

## 1-1. 이미 있는 보스 연출 (재사용 판정)

이 표의 판정은 2026-10-05 조사 결과다.

| 대상 | 판정 |
|---|---|
| 바위벽 (`spawn_tunnel_burst_rocks`) | 2층 배경 소유이고 2층에서만 충돌하며 보스 줄 Y에 고정돼 있다. 생성기 `Stage2TunnelBurstRockPayloadFactory`는 층 검사가 없어 내 줄 높이를 넘겨 쓴다. |
| 바위 충돌·그림 | 청린귀 비전 지맥진동 바위의 상태(사전형 바위, 보스가 친 공만 반응)와 그림(`Stage2PillarObstacleVisualRenderer.draw_rock`, 지맥 바위 아틀라스)을 본뜬다. |
| 흙더미·먼지 그림 | 2층 보스 렌더러의 비공개 함수라 공용 렌더러를 새로 쓴다. 지굴왕 흙더미 텍스처(`assets/sprites/stage2/molewang/`)는 git 미추적이라 쓰지 않고, 흙 둔덕과 둥근 먼지 조각을 프리웜에서 절차적으로 굽는다. |
| 효과음 | `play_stage2_molewang_tunnel_spike`·`_impact`, `Stage2AudioRouter` 바위 소리는 모든 층에서 로드된다. 그대로 쓴다. 지굴왕 울음(`_tunnel_start`, cry.wav)은 보스 목소리라 쓰지 않는다. |
| 컷인 | 보스 전용 그림이고 다른 비전초식에도 컷인이 없다. 쓰지 않는다. |

## 2. 식별자 (확정, 개명 금지)

| 항목 | 값 |
|---|---|
| 스킬 id | `molewang_vision_tunnel_raid` |
| 비급(해금 퍽) id | `unlock_molewang_vision_tunnel_raid` |
| `boss_id` | `molewang` (상태 키 `molewang_vision_chosik_state`, 씰이 `"%s_vision_chosik_state" % boss_id` 로 강제) |
| 상태 / 렌더러 | `scripts/characters/molewang_vision_chosik_state.gd` / `molewang_vision_chosik_renderer.gd` |
| 탑 보스 슬롯 | `floor_02_molewang` |
| 표시 이름 | 지굴왕 비전 · 땅굴파기 (비급: 지굴왕 비전 · 땅굴파기 비급) |
| 색 | 보스 카드 흙색 `b86e33` 계열 `Color(0.72, 0.43, 0.20)` |

## 3. 수치 계약

| 항목 | 값 |
|---|---|
| 발동 | Shift를 누른 채 Space (또는 마우스 좌클릭). `vision_modifier` + `action_just_pressed`. |
| 기력 / 재사용 | 🔶 180 / 🔶 30초. 쿨은 발동 순간부터 흐른다. |
| dig | 🔶 0.30초 |
| travel | 0.385초 (기본 0.50초 길의 1.3배 속도, 사용자 2026-10-06 "전진속도 30%증가") |
| emerge | 🔶 0.40초 |
| return | 0.385초 (기본 0.50초 길의 1.3배 속도, 사용자 2026-10-06 "후진속도 30%증가") |
| surface | 🔶 0.20초 (제자리에서 다시 솟는 시간) |
| 보스 기절 | 60프레임 + 넉백 14px/프레임, 18프레임, 감쇠 0.90 (원본이 플레이어에게 거는 값 그대로) |
| 바위벽 | 10개(원본 8개의 30% 증가 10.4 를 반올림, 사용자 2026-10-06 "바위 생성량 30%증가". 원본과 같은 생성기, 전장 폭 비례 배치), 골문 앞 띠 `player_floor_y − 160 … player_floor_y − 130` |
| 바위 유지 | 🔶 dig 시작부터 1.97초(잠행 1.67초 + 0.3초) 유지, 뒤로 하나씩 0.15~0.3초 간격으로 무너짐 |
| 솟는 지면선 | 🔶 보스 히트박스 아래 변 + 170. 박자에 맞춰 몸을 위로 🔶 22 치솟게 한다(그림만) |

## 4. 동작 계약

### 4.1 발동 조건

모두 참일 때만 발동하고 기력·쿨을 쓴다. 하나라도 거짓이면 아무것도 쓰지 않는다.

- 단계가 idle, 쿨 0, 장착, 기력 ≥ 180.
- `config.ball_active` (승리 전리품·하이라이트 창에서는 거짓).
- `player_skill_input_locked` 아님.
- 벼리 토르 방패를 들고 있지 않음. 방패 판정은 플레이어 위치를 따라가며 막기 불가 플래그를
  읽지 않으므로, 든 채로 잠행하면 빈 골문을 방패가 혼자 막는다.
- 세린 월담야습 잠입 중이 아니고 제트팩 공중이 아님. 한미량 근두운 공중이 아님.
- 플레이어 기절 중이 아니고, 수호령 탑승 중이 아님.

진행 중인 활주는 발동을 막지 않는다. 발동 프레임에 활주를 끊고 회복도 지운다(달지 비전 선례).

### 4.2 잠행 중 플레이어 계약

- **위치는 발동 자리 그대로다.** `player_pos` 를 옮기지 않는다(월담야습과 다른 점).
  플레이어는 땅속에 있으므로 물리 자리가 없고, 그림만 경로를 따라간다. 수호령·HUD 바·
  게이지처럼 `player_pos` 를 읽는 모든 소비자가 그대로 맞는다. 귀환 X = 발동 X.
- **막기 불가.** dig 시작부터 return 끝까지 `player_guard_available=false`. 공 경로의
  두 합류 지점(`ball_update_controller._build_frame_context`, `ball_motion_event_processor`
  스텝 문맥)에서 맨 끝에 AND 로 얹는다. 세린 문맥이 쉬는 동안 `true` 를 마지막에 덮어쓰므로
  덮어쓰기가 아니라 거짓만 싣는다. 기본 패들 rect 만 꺼지고 쌍영분신·토르 방패 분기는
  그대로다.
- 수호령 링크포트·몸통 접촉과 귀환광보도 막기 불가를 읽는다
  (`lingpet_companion_player_runtime_resolver.is_player_guard_available`,
  `runtime_perk_fusion_runtime_state` 귀환광보 분기).
- **입력 차단.** 잠행 내내 캐릭터 컨트롤러에 빈 입력 리더를 넘긴다(본 입력·활주 두 줄 모두).
  진짜 키는 비전 입력 프록시가 프레임마다 한 번 읽으므로 엣지가 어긋나지 않는다(GRT-019).
  이동 잠금(`is_movement_locked`)으로 위치를 발동 자리에 묶는다. 발동 프레임에 진행 중인
  활주는 `cancel_active_without_recovery()`, 이동 상태는 `reset()`.
- surface 가 시작되면 다시 막을 수 있고, surface 가 끝나면 이동·입력이 풀린다.

### 4.3 dig → travel → emerge → return → surface

- **지면선:** 서 있을 때 보이는 발끝이다. 액터 렌더러가 본체 rect 아랫변에서 시트 칸 아래 투명 여백
  (GRT-059 세로 실측 `SHEET_VERTICAL_INSET_RATIOS`, 표에 없으면 0)만큼 올린 선이고, 호버 높이도
  따른다. 스프라이트 깔때기(`_draw_texture_region`)가 이 선 아래를 잘라 내고, 액터 렌더러가 같은
  선에 흙 둔덕을 덮는다. 처음에는 rect 아랫변을 지면선으로 썼는데, 한미량 구름 시트는 아래 여백이
  0.1875 라 몸이 땅이 아니라 화면 밖으로 미끄러져 보였다(실창 캡처 10/05).
- **dig:** 캐릭터가 발밑 지면선 아래로 잘리며 가라앉는다(본체 스프라이트를 지면선에서 자른다.
  덧그림이 아니라 몸 자체가 들어간다). 판 자리에 흙더미·먼지. 시작 프레임에 바위벽이 튄다.
- **travel:** 몸은 보이지 않는다. 땅속 흙더미(흙더미 텍스처 + 뒤따르는 흙덩이)가 발동 자리에서
  보스 발밑으로 간다. 목표 X 는 매 프레임 보스 가운데를 따라간다(보스 AI 는 일부러 피하지
  않으므로 고정 목표는 운으로만 빗나간다). 이동하며 흙 자국 8개와 땅울림 소리.
- **emerge:** 보스 발밑 지면선(보스 히트박스 아래 변 + 🔶 170)에서 몸이 솟는다. 보스 히트박스는
  머리 높이이고 몸은 그 아래로 내려와 나중에 그려지므로, + 90 이면 솟은 몸이 통째로 보스 뒤에
  숨었다(실창 캡처 10/05). 박자에 맞춰 몸을 위로 짧게 치솟게 해(그림만, 🔶 22) 보스·캐릭터 몸
  키가 달라도 머리로 들이받는 동작으로 읽히게 한다. 솟는 동안 매
  프레임 보스와 가로로 겹치는지 보고, 처음 겹친 프레임에 한 번 기절·넉백을 건다
  (넉백 방향 = 보스 가운데 − 내 가운데의 부호, 같으면 오른쪽). 큰 흙 터짐, 화면 흔들림,
  타격음. 보스 상태이상 면역(2층 용린호체 등)이면 연출만 나고 기절은 없다.
- **return:** 다시 가라앉아 땅속 흙더미가 발동 자리로 돌아간다.
- **surface:** 발동 자리에서 몸이 솟아 원래대로 선다.

### 4.4 바위벽

- 발동 프레임에 판 자리에서 튀어 골문 앞 띠(패들 위 변에서 130~160 앞)에 떨어진다. 원본 생성기의
  포물선을 쓴다. 원본은 보스 줄에 겹쳐 떨어지지만, 내 줄에 두면 복귀한 몸 아랫단을 바위가 덮어
  내 캐릭터가 안 보였다(실창 캡처 10/05).
- **보스가 친 공이 내려올 때만** 튕긴다(`last_hit_by == "boss"`, `ball_vel.y > 0`).
  판정은 스윕(이전 위치 → 이번 위치 선분과 바위 원)이라 빠른 공도 사이로 빠지지 않는다.
  튕긴 공은 위로 반사하고, 맞은 바위는 부서진다(한 번). 내가 친 공은 지나간다.
- 유지 시간이 지나면 하나씩 무너진다. 라운드 경계에서 모두 지운다.

### 4.5 끝내기

- 라운드 리셋·득점·취소·매치 리셋: 단계 idle, 흙더미·바위 지움(위치는 원래 그대로라
  되돌릴 것이 없다).
- 잠행 중 공이 비활성(서브 대기 등)이 되면 곧바로 idle 로 끝낸다.
- 모달·히트스톱처럼 플레이어 갱신 자체가 멈춘 프레임에는 잠행 시계도 멈춘다.

## 5. 등재 자리

봉혼궤 배선 지도(2026-10-05 조사)를 그대로 따른다.

- 카탈로그: `common_skill_catalog.gd` 상수·7개 언어 문구·`get_skill_data`·`get_unlock_perk_data`·
  열거 10곳, `runtime_perk_catalog.gd` 퍽 주입·F4 디버그 항목.
- 보상: `tower_ascent_boss_reward_catalog.gd` `floor_02_molewang`, 옛 경로의 2층 변형 분기,
  `tower_ascent_chest_context_builder.gd` 소유 판정 표, 체크포인트 스키마
  (`tower_combat_owner_checkpoint.gd`).
- 입력·갱신: `battle_scene_actor_update_driver.gd` 비전 목록과 잠행 입력 차단,
  `vision_input_exclusive_policy.gd`, `battle_update_player_control_deps_builder.gd`,
  `battle_update_match_player_skill_deps_builder.gd`, `gameplay_actor_module_catalog.gd`,
  `ball_dependency_context.gd` 세 목록.
- 공 경로: `ball_update_controller.gd` 바위 반사 + 막기 불가, `ball_motion_event_processor.gd`
  막기 불가.
- 그리기: `battle_playfield_effects_drawer.gd`, `battle_playfield_scene_drawer.gd`,
  `battle_draw_actor_context.gd`(모든 캐릭터), `stage1_player_actor_renderer.gd`(숨김·그림 자리),
  `stage1_player_sprite_renderer.gd`(지면선 자르기).
- 프리웜: `battle_scene_update_prewarm_key_sets.gd` 두 목록, `battle_scene_update_prewarm_plan.gd`,
  `battle_scene_update_prewarm_driver.gd`, `battle_boot_warmup_controller.gd`.
- 정리: `ball_round_cleanup.gd`, `match_score_event_controller.gd`, `match_reset_controller.gd`,
  쿨 조작 4곳(`runtime_perk_instant_rewards.gd`, 모닥불, 재생 물약, 무지개털 장갑).
- HUD·툴팁: `stage1_pillar_hud_scene_drawer.gd` `VISION_STATE_KEYS`, 툴팁 조작 줄,
  툴팁 미리보기, 구슬 문양 대체 그림(`smasher_skill_orb_symbol_renderer.gd`).
- 수호령·융합: `lingpet_companion_player_runtime_resolver.gd`, `runtime_perk_fusion_runtime_state.gd`.

## 6. 아이콘 (Codex 몫)

초식구슬 수채 아이콘과 비급 표지는 비트맵이라 Codex 가 만든다(CLAUDE.md 분담).
판 색은 보스 쪽(먹·주홍 번짐 + 놋쇠), 붓 채색은 기존 비전 아이콘 4장과 같게.
아이콘이 착지하기 전에는 아이콘 경로 표에 넣지 않는다(없는 파일을 매 프레임 찾는
GRT-004). 그동안 구슬은 절차적 문양 대체 그림으로 그린다.

## 7. 씰 계획

`tests/molewang_vision_tunnel_raid_smoke.gd` 하나에 다리를 나눈다. 픽스처 주입이 아니라
실제 생산 경로(드라이버 → 상태, 실제 공 스텝)를 관통한다.

1. 카탈로그·열거 10곳·7개 언어 3줄 수용·탑 보스 슬롯.
2. 발동 조건과 반대 다리(쿨·기력·공 비활성·활주·토르 방패·입력 잠금), 실패 시 기력·쿨 불변.
3. 단계 시계(합 1.67초, travel·return 이 0.50초 길의 1.3배 속도)와 이동 잠금·입력 차단(활주 입력이 활주를 못 시작함).
4. 막기 불가: 실제 공 스텝에서 잠행 중 공이 기본 패들을 지나가고, surface 뒤에는 막힌다.
   세린 선택 상태에서도 거짓이 유지된다(덮어쓰기 반대 다리).
5. 솟구침: 보스 기절·넉백 1회, 보스가 옆으로 비켜 있으면 없음, 면역이면 없음.
6. 바위벽: 보스가 친 공만 튕김, 내가 친 공은 통과, 한 번에 부서짐, 빠른 공 스윕.
7. 끝내기: 라운드 리셋·서브 대기·매치 리셋에서 idle, 쿨 조작 4곳 반영.
8. 그리기: 숨김 단계에 본체 미그림, dig·emerge 지면선 자르기, 프리웜 뒤 첫 프레임 무할당.
9. 수호령 막기 판정 소비자, 귀환광보 소비자.

실창 Vulkan 캡처: 1920×1080 1층·2층(넓은 전장 1334), dig·travel·emerge·surface 네 장면.

## 8. 검증 기록 (2026-10-05)

- 씰 `tests/molewang_vision_tunnel_raid_smoke.gd` 10다리 GREEN.
- 반증: 생산 파일에서 계약 하나씩 뺀 스크래치 변형 13종이 모두 의도한 단언에서 RED, 같은 방식으로
  바꾸지 않은 소스를 주입한 대조군은 GREEN(스텝 문맥 AND, 프레임 문맥 AND, 공 갱신 훅, 드라이버 빈
  입력 리더, 드라이버 비전 목록, 지면선 자르기, 수호령 판정, 막기 가능 구간, 보스 기절, 스윕, 보스
  공만 반응, 라운드 정리, 공 사라짐 종료).
- 비전초식을 하드코딩으로 열거하는 형제 씰 12종과 형제 비전 씰 4종: 고정 목록 3곳(쿨다운 계약 발동
  입력, 융합 감사 공용 목록·총 경로 수 47, 진행 동치 단일 레벨 제외 목록)을 늘린 뒤 모두 GREEN.
- 실창 Vulkan 실전투 캡처 `godot/tools/run_molewang_vision_tunnel_raid_battle_visual_qa.ps1`
  (실제 main.tscn, 1920x1080): 1층 한미량, 2층 세린 통과. 캡처는 `godot/.tmp/molewang_tunnel_battle_qa/`.
