# 6층 돌무지 장군 스프라이트 계약 (호환 id `tetriser`)

6층 보스 돌무지 장군(서낭당 돌탑 요괴)의 전투 시트 런타임 계약이다. 보스 기준은 `docs/art/art_direction.md` 의 "보스 캐릭터 기준"과 `docs/sprites/boss_sprite_runtime_contract.md` 의 "High-Frame Boss Standard" 이고, 생성·누끼 규칙은 `.claude/skills/sprite-generation/SKILL.md` 를 따른다. `tetriser`·`Stage6Tetriser*`·`stage6_tetriser_*` 는 호환 식별자라 이름을 바꾸지 않는다.

- 렌더러: `godot/scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd`
- 포장 도구: `godot/tools/prepare_stage6_dolmuji_highframe_sprites.py` (색 게이트 `godot/tools/boss_sheet_color_gate.py`)
- 기록부: `docs/art_candidates/dolmuji_chibi_highframe_20261005/dolmuji_chibi_highframe_runtime_manifest_v2.json`, 전 칸 보드 `dolmuji_chibi_highframe_motion_contact_v2.png`
- 스모크: `godot/tests/stage6_dolmuji_sprite_runtime_smoke.gd`
- 실창 QA: `godot/tools/run_stage6_dolmuji_sprite_visual_qa.ps1`

## 시트 (칠한 치비 고프레임 v2, 2026-10-05)

2026-09-25 수채 시트(눈 틈만 있는 돌탑 골렘, 4x2 8칸 7장)를 보스 기준에 맞춰 다시 만들었다. 몸은 굵은 먹선의 칠한 치비이고, 얼굴은 옛 돌무지처럼 눈·눈썹·이가 없는 돌 머리다: 삐죽한 머릿돌 아래 틈에서 호박빛이 새는 눈 틈과 그 아래 희미하게 빛나는 금 입(게이트 B "B 눈 틈+금 입"). 표정은 눈 틈 빛(타오름·깜빡임·꺼져 가는 불씨)과 금 입(갈라져 벌어짐·이빨 같은 금)과 몸짓으로 연기한다. 모든 시트는 `godot/assets/sprites/bosses/stage6_dolmuji/` 에 있고 BPTC VRAM, 밉맵 없음이다. 칸은 AutoSprite 768px 카메라를 320px 로 줄인 것이다.

| 키 | 파일 | 격자 (열, 행, 칸) | 재생 |
| --- | --- | --- | --- |
| `idle` | `dolmuji_idle_chibi_hf_v2_5x7.png` | 5, 7, 35 | 1.6초 반복 (숨 한 번, 눈 틈 빛이 맥박처럼) |
| `walk` | `dolmuji_walk_chibi_hf_v2_4x6.png` | 4, 6, 23 | 0.96초 반복 (두 걸음, 좌우 공용 정면 걸음) |
| `hit` (공 받아치기) | `dolmuji_hit_chibi_hf_v2_4x6.png` | 4, 6, 21 | 공유 공 접촉 진행도 (주먹을 당겼다 가로지르는 한 방, 진행도 0.5 = 10칸 = 뻗은 주먹) |
| `cast_summon` | `dolmuji_cast_summon_chibi_hf_v2_5x6.png` | 5, 6, 29 | 돌방패·낙석이 조립되는 1.0초에 한 번 (두 주먹 들어 눈 틈이 타오르고 내려찍어 빛이 터짐) |
| `cast_roar` | `dolmuji_cast_roar_chibi_hf_v2_4x8.png` | 4, 8, 31 | 천하대장군 등장 0.6초, 수정 방패 형성 진행도 1.8초 (머릿돌이 들리며 금 입이 이빨 같은 금으로 벌어져 포효) |
| `cast_beam` | `dolmuji_cast_beam_chibi_hf_v2_6x6.png` | 6, 6, 36 | 레이저 충전 0.8초(0~10칸, 눈 틈이 위로 치솟고 가슴 핵에 빛) + 발사 1.2초(11칸부터, 앞으로 웅크려 타오름 뒤 일어섬) |
| `dash_left` | `dolmuji_dash_left_chibi_hf_v2_4x7.png` | 4, 7, 28 | 돌진 진행도 (기울기 4 / 어깨 돌진 20 / 일어서기 4) |
| `dash_right` | `dolmuji_dash_right_chibi_hf_v2_4x6.png` | 4, 6, 22 | 돌진 진행도 (기울기 3 / 어깨 돌진 16 / 일어서기 3) |
| `turn` | `dolmuji_turn_chibi_hf_v2_6x6.png` | 6, 6, 36 | 0.08초 유지 뒤 0.7초 맷돌 회전(발은 박은 채 머릿돌부터 돌 고리가 하나씩 갈리며 돌고 눈 틈이 한 바퀴 쓸고 정면으로) |
| `stun` | `dolmuji_stun_chibi_hf_v2_5x8.png` | 5, 8, 40 | 1.9초 반복 (머릿돌이 비뚤어지고 눈 틈이 지직거리며 휘청) |
| `victory` | `dolmuji_victory_chibi_hf_v2_6x6.png` | 6, 6, 36 | 점수 땀: 1.44초 한 번 (두 번 들썩, 두 주먹 힘자랑에 눈 틈·금 입이 타오름) |
| `victory_loop` | `dolmuji_victory_loop_chibi_hf_v2_6x7.png` | 6, 7, 42 | 이어서 1.9초 반복 (벌어진 금 입이 웃음처럼 빛남) |
| `defeat` | `dolmuji_defeat_chibi_hf_v2_4x6.png` | 4, 6, 23 | 점수 잃음: 1.44초 한 번, 선 채로 (눈 틈이 흐려지고 금 입이 일그러지며 어깨에서 자갈이 떨어짐) |
| `defeat_slump` | `dolmuji_defeat_slump_chibi_hf_v2_3x4.png` | 3, 4, 11 | 판 짐(전리품 단계) 1.8초 뒤 0.6초 무너지듯 주저앉기 |
| `defeat_loop` | `dolmuji_defeat_loop_chibi_hf_v2_6x7.png` | 6, 7, 41 | 이어서 1.7초 반복 (무릎 안고 꺼져 가는 눈 틈을 문지름) |
| 이어하기 포털 | `dolmuji_victory_portal_chibi_hf_v2_4x2.png` | 4, 2, 8 (384px 칸) | 이어하기 화면이 4x2 로 자른다 (`boss_victory_sheet`) |

격자는 렌더러 `MOTION_GRIDS` 와 기록부에 선언하고 텍스처 크기에서 추론하지 않는다. 칸은 왼쪽에서 오른쪽, 위에서 아래 순서이고 마지막 줄 뒤쪽은 비어 있을 수 있다. 전투 시트 15장은 454칸, BPTC 약 45.4MiB 다(옛 7장 약 7.9MiB). 6층 진입 단계 프리웜에서 한 단계에 한 장씩 읽는다.

## 원본

- 게이트 A(2026-10-05): 옛 수채 캐릭터 `cmufv34650005zfclo3ngw4ds` 에 얼굴부터 치비 그림체로 바꾼 두 안을 보이고 사용자가 "A 장승 얼굴"(큰 호박색 눈·돌 눈썹·이 드러낸 웃음)을 골랐다. 그 v1(캐릭터 `cmuv4qpth002crize3cylh9tq`, 15모션)은 끝까지 만들어 본 트리에 연결했으나 사용자가 "지금 얼굴은눈이커서 너무귀여움. 얼굴은 이전스타일이 낫다 몬스터같고" 라고 해 착지하지 않았다.
- 게이트 B(2026-10-05): v1 몸에 얼굴만 옛 스타일로 되돌린 두 안(A 눈 틈만 `cmuv7pkru000379al71xxopzl`, B 눈 틈+금 입 `cmuv7pl3g000779al6mvr37as`)을 같은 보드로 보이고 사용자가 "B 눈 틈+금 입"을 골랐다.
- B 누끼를 1024 흰 바탕(키 655px, 가로 중앙 512, 발 y 859)으로 올린 캐릭터가 `cmuv7ug510001140u57uxh7ko` 다. 정면 한발 기준 자세 "Front Step" `cmuv7v9yj001k140ui6pevwzx` 에서 모든 모션이 출발한다. AutoSprite 카메라에서 기준 자세 발선은 645, 가로 중심은 383 이다.
- 핵심 자세(각 3크레딧): 스턴 "Dizzy Slit Stun" `cmuv7va90000315jl46jfiw5p`(비뚤어진 머릿돌, 지직거리는 눈 틈), 승리 "Victory Blaze" `cmuv7vcg6001o140uilb67tyi`(타오르는 눈 틈, 벌어져 빛나는 금 입), 패배 "Defeat Ember Sulk" `cmuv7vbny001013j6vb2ied75`(꺼져 가는 불씨 눈 틈).
- 모션은 turbo `first_frame` + `raw_prompt` 로 기준 자세(또는 핵심 자세)에서 출발하고, 반복 모션은 같은 자세를 첫·끝 프레임으로 준다. 모든 지시문에 "faceless stone head with the glowing amber eye slit and thin crack mouth ... No round eyes" 를 넣었다.
- 프레임은 `regenerate_spritesheet`·`regenerate_single_spritesheet`(frameSize MAX, maxFrames MAX, compression none, **removeBg ultra**)로 받은 native 768px 56프레임 RGBA 에서만 고른다. 기본 내보내기(P 모드)는 쓰지 않는다.
  - 공 받아치기 첫 take 는 주먹 뒤 먼지 구름이 카메라 끝까지 번져 회복 칸이 없었다 → 먼지 없이 가운데서 치고 천천히 거두는 `fist_smash_v2`.
  - 방향 전환은 처음에 몸 전체가 빠르게 도는 take(`twirl_turn`)였다. 착지 뒤 사용자가 "돌무지는 방향전환을 새로운 모션으로 바꾸자" 해서 두 안(A 맷돌 회전 `turn_millstone`, B 쿵 디딤 비틀기 `turn_stomp_twist`)을 움직이는 미리보기로 보이고 "A 맷돌 회전"을 골랐다. B 는 늘 같은 쪽으로 비틀려 좌우 전용 take 가 하나 더 필요했다.
  - 돌 부르기는 29번 뒤 먼지가 카메라 끝에 닿아 웅크림에서 기준 자세(50, 먼지가 걷힌 첫 칸)로 바로 일어선다.
- take 별 재내보내기 시트 id, 원본 영상 id, native 프레임 번호는 기록부 `takes`·`sheets[*].segments` 에 있다. `raw_native/` 는 올리지 않으니 같은 설정으로 다시 받아 `--raw` 로 도구를 돌린다.
- 모델이 같은 프레임을 두 번 낸 자리(직전에 남긴 프레임과 평균 RGBA 차 1.0 미만)는 뺀다. 고른 454개 원본 프레임은 저장소 잘림 게이트의 바깥 2px 알파 0 검사(`tools/sprite_sheet_edge_cuts.py` 의 `EDGE_BAND`)를 모두 통과한다. 카메라 끝에 닿는 원본 프레임(먼지·불티)은 고른 구간 밖이다.

## 그리기 계약

- 몸 사각형은 그대로다: `get_visual_rect` 는 128x128 x 천하대장군 배율(1~2), 중심은 히트박스 중심 아래 16px 이고 와이드 전장에서는 위 띠 아래로 내린다. 상태 표시·와이드 배치·`stage6_wide_grid_smoke` 계약이 이 사각형을 쓴다.
- 모든 칸을 한 배율(320px 칸 → 140 캔버스 px)과 한 발 앵커(칸 좌표 159.583, 268.75 = 카메라 383, 645)로 그린다. 앵커는 몸 중심 아래 55px(옛 시트의 발선 54.5px)에 놓는다. 기준 자세 몸 키(머릿돌 위에서 발바닥까지 칸 214px)는 약 94px(보스 기준 86~96px, 옛 시트 104.5px)이고 머리 끝은 몸 중심 위 약 39px 로 몸 사각형 안이다. 천하대장군 배율은 칸 크기와 발 거리를 함께 키운다(2배면 칸 280px, 발 110px 아래).
- 칸별 알파 상자 재정렬을 하지 않는다. 좌우 반전을 하지 않는다(걷기는 정면 한 장, 돌진만 좌우 전용).
- 앉은 자세는 기준 카메라보다 낮게 잡혀(발 653 대 645) 도구가 발선으로 올린다: 판 짐 주저앉기 `per_frame`, 삐침 반복 `fixed`(8px). 레이저 발사·돌 부르기의 웅크림은 몸이 카메라 쪽으로 숙여 조금 커 보이는 것이 원본 그대로다.
- 텍스처는 `ProjectResourceLoader.load_imported_texture` 로만 읽고, 프리웜은 6층 진입 단계 경로에서 한 단계에 한 장이다(`STATE_ORDER` 순서, 셸 프리웜 씰이 이 목록을 센다). 선언 격자와 크기가 다르면 `push_error` 한다. 탑 분노 몸통 붉은 기운(`BossEnragedVisual.draw_body_region`)과 피격 섬광은 그리기 한 곳에서 그대로 받는다.

## 선택 우선순위와 시계

패배 > 승리 > 스턴 > 돌진 > 레이저 > 포효(천하대장군 등장·수정 방패 형성) > 돌 부르기(돌방패·낙석 조립) > 공 받아치기 > 회전 > 걷기 > 정지.

- 결과: `boss_result_elapsed` 가 있으면 그것, 없으면 결과가 바뀔 때 0부터 재는 렌더러 시계. 점수를 따면 1.44초 들썩임·힘자랑 뒤 웃음 반복, 점수를 잃으면 선 채로 눈 틈이 흐려진 채 끝나고, 판을 진 전리품 단계만 `SCOREBOARD_TOTAL_DURATION + 0.05`(1.8초) 뒤 주저앉아 삐친다.
- 스턴: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·`boss_electric_stun_active` 중 하나면 고르고(옛 렌더러는 `active_item_boss_stun_active`·`ragnarok_hammer_boss_stun_active` 둘만 봤다), 스턴이 시작될 때 0번 칸부터 휘청인다.
- 돌진: 공유 AI 돌진의 `boss_dash_progress` 로 기울기 → 어깨 돌진 → 일어서기를 고른다. 진행도가 없으면 어깨 돌진 구간을 0.48초 주기로 돈다. 방향은 선언된 `boss_facing` → 렌더러 facing 순이다.
- 레이저: `stage6_tetriser_laser` 의 `state`(`charging` 0.8초 / `firing` 1.2초)와 `progress` 로 충전 구간(0~10칸)과 발사 구간(11~35칸)을 고른다. 빈 사전이면 레이저 자세가 아니다.
- 포효: `stage6_tetriser_super_intro` 동안 렌더러 시계(`SuperState.INTRO_SEC` 0.6초), 수정 방패 `stage6_tetriser_crystal_shield_phase == "forming"` 동안 `stage6_tetriser_crystal_shield_progress`(1.8초).
- 돌 부르기: `stage6_tetriser_guard_blocks`·`stage6_tetriser_tetrominoes` 중 하나라도 `state == "assembling"` 이면 렌더러 시계로 `GuardState.ASSEMBLY_TOTAL_SEC`(1.0초, 낙석도 같음) 동안 한 번 친다. 조립이 그보다 오래 이어지면(겹친 낙석) 마지막 칸에 멈추지 않고 다른 자세로 돌아가고, 조립이 끝나면 시계를 0 으로 되돌린다.
- 공 받아치기: 공유 상태의 `boss_hit_progress` 가 있으면 그것, 없으면 공유 단계 번호 + 단계 안 렌더러 시계(8단계 x 0.075초).
- 걷기·정지: 렌더러 자체 시계.
- 회전: 이동 방향이 0.08초 넘게 바뀌면 0.7초 맷돌 회전 뒤 얼굴 방향을 바꾼다. 다른 보스의 0.48초 몸 전체 회전 대신 돌무지만 무거운 돌탑에 맞는 동작을 쓴다(사용자 2026-10-06 "A 맷돌 회전"). 스턴·결과·돌진·시전·공 받아치기 중에 바뀐 방향은 회전 없이 조용히 바꾼다.

## 검증

- 스모크 `stage6_dolmuji_sprite_runtime_smoke`: 15개 경로·`.import`, `STATE_ORDER` = 시트 목록, 선언 격자, 텍스처 크기 = 격자 x 320, `ImageTexture` 아님(임포트된 BPTC), 발 앵커(몸 중심 아래 55px)·한 크기·천하대장군 2배, 기준 자세 몸 키 86~96px, 단계 프리웜 한 장씩·액터 체인, 우선순위(스턴 원천 넷), 레이저 충전·발사 구간, 포효(등장 시계·수정 방패 진행도), 돌 부르기(돌방패·낙석, 1.0초 뒤 풀림, 시계 시작·초기화), 공 접촉 진행도·단계 번호, 돌진 구간·진행도 없는 돌진, 정지 반복 시계, 회전(유지 시간·바쁜 동안 조용히), 결과 반응(웃음 반복, 선 채로, 전리품 단계만 주저앉기, 렌더러 시계 재시작), 그리기 영역 = 선언 칸, 분노 몸통·피격 섬광 줄, 이어하기 포털 경로.
- 이어하기 포털: `battle_resources_boss_victory_result_specs_smoke` 의 `6:` 줄.
