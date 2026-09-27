# 3층 환묘 연묘 스프라이트 계약 (호환 id `menhera`)

3층 기본 보스 환묘 연묘의 전투 시트 런타임 계약이다. 공통 어휘는 `docs/sprites/boss_sprite_runtime_contract.md`, 생성·누끼 규칙은 `.claude/skills/sprite-generation/SKILL.md` 를 따른다. `menhera`·`MENHERA`·`Stage3Menhera*` 는 호환 식별자라 이름을 바꾸지 않는다.

- 렌더러: `godot/scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd`
- 포장 도구: `godot/tools/prepare_stage3_yeonmyo_highframe_sprites.py` (색 게이트 `godot/tools/boss_sheet_color_gate.py`)
- 기록부: `docs/art_candidates/yeonmyo_highframe_20260927/yeonmyo_highframe_runtime_manifest_v1.json`, 전 칸 보드 `yeonmyo_highframe_motion_contact_v1.png`
- 스모크: `godot/tests/stage3_yeonmyo_highframe_sprite_smoke.gd`

## 시트 (고프레임 v1, 2026-09-27)

모든 시트는 `godot/assets/sprites/stage3/yeonmyo/` 에 있고 BPTC VRAM, 밉맵 없음이다. 칸은 AutoSprite 512px 카메라를 320px 로 줄인 것이다.

| 키 | 파일 | 격자 (열, 행, 칸) | 재생 |
| --- | --- | --- | --- |
| `walk_right` | `stage3_yeonmyo_walk_right_highframe_v1_4x6.png` | 4, 6, 23 | 0.40초 반복 (한 보폭) |
| `walk_left` | `stage3_yeonmyo_walk_left_highframe_v1_4x6.png` | 4, 6, 24 | 0.40초 반복 |
| `idle` | `stage3_yeonmyo_idle_highframe_v1_3x5.png` | 3, 5, 14 | 26/24초 반복 (한 숨) |
| `tearfall_cast` | `stage3_yeonmyo_tearfall_cast_highframe_v1_6x7.png` | 6, 7, 41 | 눈물비 시전 진행도 (0.8초) |
| `curse_chest_throw` | `stage3_yeonmyo_curse_chest_throw_highframe_v1_5x7.png` | 5, 7, 33 | 저주 상자 진행도 (0.6초, 구간 셋) |
| `attack` (공 접촉) | `stage3_yeonmyo_attack_highframe_v1_4x7.png` | 4, 7, 27 | 공유 8단계 × 0.075초 (구간 셋) |
| `dash_right` | `stage3_yeonmyo_dash_right_highframe_v1_5x5.png` | 5, 5, 25 | `boss_dash_progress` |
| `dash_left` | `stage3_yeonmyo_dash_left_highframe_v1_4x7.png` | 4, 7, 27 | `boss_dash_progress` |
| `turn` | `stage3_yeonmyo_turn_highframe_v1_4x5.png` | 4, 5, 20 | 0.08초 유지 뒤 0.385초 |
| `stun` | `stage3_yeonmyo_stun_highframe_v1_6x8.png` | 6, 8, 47 | 49/24초 반복 (좌우로 두 번 휘청) |
| `victory` | `stage3_yeonmyo_victory_highframe_v1_6x8.png` | 6, 8, 48 | 1.47초 한 번, 끝 칸 유지 |
| `defeat` | `stage3_yeonmyo_defeat_highframe_v1_4x6.png` | 4, 6, 21 | 0.66초 한 번, 선 채로 유지 |
| `defeat_slump` | `stage3_yeonmyo_defeat_slump_highframe_v1_4x4.png` | 4, 4, 16 | 전리품 단계 1.8초 뒤 0.54초, 앉은 칸 유지 |
| 이어하기 포털 | `stage3_yeonmyo_victory_portal_highframe_v1_4x2.png` | 4, 2, 8 (384px 칸) | 이어하기 화면이 4x2 로 자른다 |

격자는 렌더러 `MOTION_GRIDS` 와 기록부에 선언하고 텍스처 크기에서 추론하지 않는다. 칸은 왼쪽에서 오른쪽, 위에서 아래 순서이고 마지막 줄 뒤쪽은 비어 있을 수 있다.

## 원본

- AutoSprite 캐릭터 `cmsa7ivsp001ow1fhja72fok5`, 기준 자세 "Front Step Anchor" `cmsa7xhbk004p29xkt5gyqs86`, 스턴 자세 "Dizzy X Stun" `cmujk5wuj000312iddzwr5yk8`(X자 눈, 벌린 입과 내민 혀).
- 프레임은 `regenerate_single_spritesheet`(frameSize 512, MAX frames, compression none, **removeBg ultra**)로 받은 native RGBA 에서만 고른다. 8월 take 는 49프레임, 9/27 스턴·정지 take 는 56프레임(24fps)이다.
  - 채택된 8칸 시트는 ultra 재내보내기의 native `6×i` 번 프레임과 모두 일치한다(128px 비교 차 0.2 안팎). 기본 배경 제거는 승리 고리 뒤 어두운 원판과 눈물비 시전의 회색 구체를 남기므로 원본으로 쓰지 않는다.
  - 기본 32프레임 내보내기(P 모드 256색)도 원본으로 쓰지 않는다. 색 게이트가 원본 PNG 가 RGBA 인지, 고른 원본 프레임과 결과 칸마다 고유색이 2,000 이상인지 검사한다(결과 칸 7,268~24,129색).
- take 별 ultra 재내보내기 시트 id, 원본 영상 id, native 프레임 번호는 기록부 `takes`·`sheets[*].segments` 에 있다. `raw_native/` 는 올리지 않으니 같은 설정으로 다시 받아 도구를 돌린다.
- 로컬 보간·옛 8칸·절차 그림을 섞지 않는다. 프레임 선택은 모델의 첫 프레임 반복, 눈 감김, 번짐, 카메라 밖으로 잘린 프레임만 뺀다(도구 `ROLES` 주석).

## 그리기 계약

- 모든 칸을 한 배율(320px 칸 → 137 캔버스 px, 옛 걷기 상자 329px 를 88px 로 그리던 배율)과 한 발 앵커(칸 좌표 160, 262.5 = 카메라 256, 420)로 그린다. 칸별 알파 상자 재정렬을 하지 않는다. 걸음의 뜀과 회전의 도약이 그대로 보인다.
- 발은 보스 시각 중심(`boss_pos.y + 판 높이/2 + 41`) 아래 44px 이다. 옛 8칸 배치(중심 +31)보다 10px 낮다. 1920x1080 전면 배치에서 윗 점수판이 가운데 레인을 `boss_pos.y + 13` 까지 덮어, 옛 배치는 걸음 도약마다 왕관이 5.7~7.1px(공 접촉 정점은 몸이 튀어 24px) 가렸다. 지금은 몸이 있는 모든 포즈가 모든 칸에서 점수판 아래에 있고(여유 1.9px 이상, 스모크 점수판 레그), 승리·눈물비 부적 고리 끝만 2.4~5.4px 걸친다.
- 기준 카메라에서 벗어난 take 는 도구가 발선으로 옮긴다: 스턴 `fixed`(+22px), 눈물비 시전 `fixed_first`(+7px), 저주 상자 `per_frame`(시작 -13px, 던진 뒤 카메라가 위로 흘러 칸마다 맞춤). 스모크 발선 레그가 칸 사용 영역 하단 263~269px 를 봉인한다.
- 좌우 반전을 하지 않는다. 걷기·돌진은 좌우 전용 시트다.
- overdrive 잔상·붉은 덧그리기·soul snapshot 은 같은 `_draw_pose` 와 같은 칸을 쓴다. 잔상 중심은 `Stage3PsychoballState` 가 옛 +31 로 기록하므로 `_overdrive_trail_feet` 가 같은 10px 를 더해 실제 몸 발 위치에 맞춘다.

## 선택 우선순위와 시계

패배 > 승리 > 스턴 > 돌진 > 저주 상자 > 눈물비 > 공 접촉 > 회전 > 걷기 > 정지.

- 스턴: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·`ElectricStunVisual.is_active` 중 하나면 고른다. 스턴이 시작될 때 0번 칸부터 휘청인다. 감전 떨림·색과 스턴 별은 그 위에 그대로 얹힌다.
- 걷기: 렌더러 자체 시계(움직이는 동안만, 멈추면 처음부터). 공유 `boss_sprite_frame` 은 쓰지 않는다. 멈추면 걷기 0번 칸에 서 있지 않고 정지 숨쉬기를 돈다.
- 방향: 이동 방향이 0.08초 넘게 바뀌면 0.385초 회전 뒤 얼굴 방향을 바꾸고(연묘 고유 계약), 0.12초 멈춤 해제를 둔다. 스턴·결과·돌진·눈물비·저주 상자·공 접촉 중에 바뀐 방향은 회전 없이 조용히 바꾸고, 그 사이에 끊긴 회전은 새 방향으로 끝난다(홍련 v3 와 같이 늦은 회전이 남지 않는다).
- 공 접촉: `boss_hit_progress` 가 있으면 그것, 없으면 공유 단계 번호 + 단계 안 렌더러 시계. 진행도 0~0.5(0~3단계)는 거대 봉인 발바닥이 자라는 17칸, 0.5~0.625(4단계, 접촉 정점)는 다 자란 칸 하나를 유지, 0.625~1(5~7단계)은 회복 9칸이다(`ATTACK_APEX_CELL` 17, `ATTACK_RECOVER_CELL` 18).
- 저주 상자: 0~0.5(0.3초)는 상자를 든 준비 16칸, 0.5~5/6 은 휘둘러 던져 상자가 화면 밖으로 나가는 11칸, 5/6(0.5초 준비 만료, `Stage3CurseChestState` 가 투사체를 놓는 순간)부터 빈 손 6칸이다(`CURSE_CHEST_THROW_SWING_CELL` 16, `CURSE_CHEST_THROW_RELEASE_CELL` 27).
- 눈물비 시전: 진행도를 41칸에 그대로 대응한다.
- 돌진: 공유 AI 의 연속 `boss_dash_progress`(4단계 `boss_dash_frame` 은 칸을 건너뛴다).
- 결과: `boss_result_elapsed` 가 있으면 그것, 없으면 결과가 시작될 때 0이 되는 렌더러 시계. 옛 8칸 속도(공유 결과 0.18초 단계에 native 6프레임)를 유지한다.
  - 점수 땀: 부적 고리 폭발 한 번(1.47초, 점수판 1.75초 안에 끝남).
  - 점수 잃음: 부적이 떨어지고 선 채로 끝난다. 점수마다 주저앉지 않는다.
  - 판을 져 전리품 단계로 넘어갈 때만 `SCOREBOARD_TOTAL_DURATION + 0.05`(1.8초) 뒤 주저앉고 앉은 칸을 유지한다.

## 공유 경로와 함정

`godot/scripts/resources/battle_boss_sprite_paths.gd` 의 3층 5줄(`STAGE3_MENHERA_BOSS_*`)이 전투 리소스 키를 채운다.

| 상수 | 키 | 시트 | 이유 |
| --- | --- | --- | --- |
| `WALK_PATH` | `boss_sprite_sheet` | 오른쪽 걷기 | 공유 걷기 카운터를 켠다(존재 여부만 쓴다) |
| `ATTACK_PATH` | `boss_attack_sheet`, `boss_hit_sprite_sheet` | 공 접촉 4x7 (1280x2240) | 정사각이 아니어야 공용 공 접촉이 8 × 0.075초로 남는다 |
| `DASH_PATH` | `boss_dash_sheet` | 오른쪽 돌진 | 3층 렌더러는 자기 시트를 쓴다 |
| `VICTORY_PATH` | `boss_victory_sheet` | 이어하기 포털 4x2 (1536x768) | `defeat_continue_visual_projection.gd` 가 1·3층을 4x2 로 자른다 |
| `DEFEAT_PATH` | `boss_defeat_sheet` | 점수 잃음 | 3층 소비자 없음 |

- ★공 접촉 시계 추론 함정: `battle_update_effects_sprite_context_builder.gd` 는 `boss_attack_sheet` 가 정사각·512 이상이면 공용 공 접촉을 16단계 × 0.045초로 바꾼다. 3층 공격 시트는 옥토선자(`alice`) 공 접촉 시계까지 결정한다. 공격 시트를 바꿀 때는 비정사각을 유지한다(도구 `NON_SQUARE_ROLES`, 스모크 역 레그).
- 결과 화면 연묘 Live2D(`stage3_yeonmyo_result_defeat_*`)와 상자 아트(`yeonmyo/chests/`)는 이 계약 밖이다.
- 옛 8칸 시트(`stage3_yeonmyo_*_8f_*_4x2.png`)와 옛 제작 기록부는 커밋된 적이 없고 런타임이 더는 가리키지 않는다.

## 검증

- `stage3_yeonmyo_highframe_sprite_smoke`: 격자, 발선, 점수판 여유(몸이 있는 모든 칸과 overdrive 잔상 발), 깨끗한 체크아웃 경로와 `.import`, 공유 경로, 공 접촉 시계 부류(정사각 역 레그), 이어하기 4x2, 우선순위, 걷기·정지·회전·스턴 시계, 공 접촉·상자·시전 구간, 돌진 진행도, 결과 반응, 1층→3층 전환 텍스처 프리웜 교체, 실제 `_draw`.
- 연묘 렌더러를 읽는 스모크: `stage3_map_port_smoke`, `stage3_shared_render_quality_lod_smoke`, `boss_hit_flash_visual_smoke`, `playfield_draw_transform_retention_pixel_smoke`, `active_item_boss_skill_cooldown_pause_smoke`, `battle_resources_boss_victory_result_specs_smoke`, `stage3_tearfall_cast_sprite_smoke`, `stage3_curse_chest_throw_sprite_smoke`.
- 시트를 바꿀 때: 도구를 다시 돌리고(`YEONMYO_HIGHFRAME_SHEETS_OK` 확인), `MOTION_GRIDS`·구간 상수·스모크 기대값을 기록부와 맞추고, 1920x1080 Vulkan 실창에서 점수판 가림을 대조한다.
