# 7층 묵선 스프라이트 계약 (호환 id `akamu_rigo`)

7층 보스 묵선(표창 흑의 자객)의 전투 시트 런타임 계약이다. 보스 기준은 `docs/art/art_direction.md` 의 "보스 캐릭터 기준"과 `docs/sprites/boss_sprite_runtime_contract.md` 의 "High-Frame Boss Standard" 이고, 생성·누끼 규칙은 `.claude/skills/sprite-generation/SKILL.md` 를 따른다. `akamu`·`Stage7Akamu*`·`stage7_akamu_*` 는 호환 식별자라 이름을 바꾸지 않는다.

- 렌더러: `godot/scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd`
- 포장 도구: `godot/tools/prepare_stage7_mukseon_highframe_sprites.py` (색 게이트 `godot/tools/boss_sheet_color_gate.py`)
- 기록부: `docs/art_candidates/mukseon_chibi_highframe_20261005/mukseon_chibi_highframe_runtime_manifest_v2.json`, 전 칸 보드 `mukseon_chibi_highframe_motion_contact_v2.png`
- 스모크: `godot/tests/stage7_akamu_sprite_runtime_smoke.gd`

## 시트 (칠한 치비 고프레임 v2, 2026-10-05)

2026-09-25 수채 실사 비율 시트(9장, 모션당 8칸)를 보스 기준에 맞춰 다시 만들었다. 얼굴은 게이트 B 의 "또렷한 눈"(붉은 홍채, 올라간 눈꼬리, 굵은 먹선)이다. 모든 시트는 `godot/assets/sprites/bosses/stage7_mukseon/` 에 있고 BPTC VRAM, 밉맵 없음이다. 칸은 AutoSprite 768px 카메라를 320px 로 줄인 것이다.

| 키 | 파일 | 격자 (열, 행, 칸) | 재생 |
| --- | --- | --- | --- |
| `idle` | `mukseon_idle_chibi_hf_v2_4x6.png` | 4, 6, 21 | 1.25초 반복 (숨 한 번, 길게 눈 감는 칸은 뺌) |
| `walk` | `mukseon_walk_chibi_hf_v2_5x5.png` | 5, 5, 25 | 0.84초 반복 (두 걸음, 좌우 공용 정면 걸음) |
| `hit` (공 받아치기) | `mukseon_hit_chibi_hf_v2_5x5.png` | 5, 5, 25 | 공유 공 접촉 진행도 또는 0.2초 공격 창 |
| `cast_shuriken` | `mukseon_cast_shuriken_chibi_hf_v2_5x6.png` | 5, 6, 29 | 시전 0.3초(0~12칸) + 던지는 창 0.2초(13칸부터) |
| `cast_clone` | `mukseon_cast_clone_chibi_hf_v2_5x6.png` | 5, 6, 29 | 분신 시전 진행도(0.5초), 구름장막 준비(0.4초) |
| `dash_left` | `mukseon_dash_left_chibi_hf_v2_5x5.png` | 5, 5, 25 | 돌진 진행도 (기울기 5 / 돌진 15 / 일어서기 5) |
| `dash_right` | `mukseon_dash_right_chibi_hf_v2_5x5.png` | 5, 5, 25 | 돌진 진행도 (기울기 6 / 돌진 13 / 일어서기 6) |
| `turn` | `mukseon_turn_chibi_hf_v2_4x5.png` | 4, 5, 19 | 0.08초 유지 뒤 0.48초 한 바퀴 |
| `stun` | `mukseon_stun_chibi_hf_v2_5x8.png` | 5, 8, 40 | 1.6초 반복 (X자 눈, 좌우로 휘청) |
| `victory` | `mukseon_victory_chibi_hf_v2_4x8.png` | 4, 8, 32 | 점수 땀: 1.44초 한 번 (발끝 들썩, 부채 촥) |
| `victory_loop` | `mukseon_victory_loop_chibi_hf_v2_6x8.png` | 6, 8, 46 | 이어서 1.6초 반복 (눈웃음, 부채질) |
| `defeat` | `mukseon_defeat_chibi_hf_v2_3x5.png` | 3, 5, 13 | 점수 잃음: 1.44초 한 번, 선 채로 (어깨 처짐, 눈물) |
| `defeat_slump` | `mukseon_defeat_slump_chibi_hf_v2_3x6.png` | 3, 6, 17 | 판 짐(전리품 단계) 1.8초 뒤 0.6초 주저앉기 |
| `defeat_loop` | `mukseon_defeat_loop_chibi_hf_v2_5x7.png` | 5, 7, 35 | 이어서 1.6초 반복 (무릎에 얼굴 묻고 훌쩍임) |
| 이어하기 포털 | `mukseon_victory_portal_chibi_hf_v2_4x2.png` | 4, 2, 8 (384px 칸) | 이어하기 화면이 4x2 로 자른다 (`boss_victory_sheet`) |

격자는 렌더러 `MOTION_GRIDS` 와 기록부에 선언하고 텍스처 크기에서 추론하지 않는다. 칸은 왼쪽에서 오른쪽, 위에서 아래 순서이고 마지막 줄 뒤쪽은 비어 있을 수 있다. 전투 시트 14장은 381칸, BPTC 약 40.1MB 다(옛 9장 약 10.6MB).

## 원본

- 게이트 A(2026-10-05): 옛 수채 캐릭터 `cmufv35us0009zfclrvmwrncg` 에 `generate_pose` 칠한 치비 변환 두 안(복면 유지·복면 내림)을 7층 실제 바닥 게임 배율 보드로 보이고 사용자가 "A 복면 유지"를 골랐다.
- 게이트 B(2026-10-05): 첫 치비(v1, 착지하지 않음)는 몸 비율만 치비였고 얼굴·머리는 옛 수채 그림체(작은 아몬드형 눈, 쌍꺼풀·속눈썹 묘사, 회색 홍채, 가는 머리카락 결, 윤곽선 없음)였다. 사용자 "근데 얼굴이 좀 너무 사실적이지 않나" 뒤, 그 캐릭터 `cmuutkd4f0006wzq1kvrsh3qj` 에 얼굴·머리 그림체만 바꾼 두 안(둥근 큰 눈 / 붉은 홍채에 눈꼬리가 올라간 큰 눈)을 기준 3인과 같은 런타임 해상도 얼굴 보드·게임 배율 보드로 보이고 사용자가 "B2 또렷한 눈"을 골랐다(`cmuuyfi2g0013kwxyau8phb7n`).
- B2 누끼를 v1 과 같은 배치(1024 흰 바탕, 키 655px, 가로 중앙, 발 y 859)로 올린 캐릭터가 `cmuv0eu08000712ep5rwjwri5` 이고, 업로드 그림인 "Original" 자세 `cmuv0eu10000912eptn2aixs3` 가 정면 한발 기준 자세다. 같은 배치라 AutoSprite 카메라의 발선(644)이 v1 과 같다.
- 핵심 자세(각 3크레딧): 스턴 "Dizzy X Stun" `cmuv0fnnh0003ly856w24mzdv`(복면 위 X자 눈), 승리 "Victory Laugh" `cmuv0fojl0003fljs35n9osrw`, 패배 "Defeat Sulk" `cmuv0fpaw0007fljsvk0qt5fz`.
- 모션은 turbo `first_frame` + `raw_prompt` 로 기준 자세(또는 핵심 자세)에서 출발하고, 반복 모션은 같은 자세를 첫·끝 프레임으로 준다. 지시문은 v1 최종 지시문에 화풍 유지 문구를 더했다: 표정이 그대로인 모션은 "Keep the big glossy eyes and bold ink outlines", 표정이 바뀌는 모션(스턴·승리·패배)은 "Keep the chibi style and bold ink outlines"(큰 눈 문구를 넣으면 X자·초승달 눈과 충돌한다).
- 프레임은 `regenerate_spritesheet`·`regenerate_single_spritesheet`(frameSize MAX, maxFrames MAX, compression none, **removeBg ultra**)로 받은 native 768px 56프레임 RGBA 에서만 고른다. 기본 내보내기(P 모드)는 쓰지 않는다.
  - v1 에서 다시 뽑았던 세 모션(공 받아치기: 흰 궤적 대신 먹빛 초승달·기준 자세로 복귀, 표창: 부채를 끝까지 쥠, 패배: 같은 자리·같은 크기)은 처음부터 고친 지시문으로 뽑았다.
  - 분신 시전 첫 take 는 회흑색 먹 연기가 커지며 카메라 가장자리에서 잘리고 하얗게 변해 연기 없는 take(`clone_seal_v2`, 끝 = 기준 자세)로 다시 뽑았다. 분신 연출은 게임 쪽 먹 그림자가 그린다.
- take 별 재내보내기 시트 id, 원본 영상 id, native 프레임 번호는 기록부 `takes`·`sheets[*].segments` 에 있다. `raw_native/` 는 올리지 않으니 같은 설정으로 다시 받아 `--raw` 로 도구를 돌린다.
- 모델이 같은 프레임을 두 번 낸 자리(직전에 남긴 프레임과 평균 RGBA 차 1.0 미만)는 뺀다.

## 그리기 계약

- 몸 사각형은 그대로다: `get_visual_rect` 는 128x128, 중심은 기하 소유자 `Stage7AkamuGeometryState.body_center` 다. 바람 방어막·각성 고리·상태 표시·분신은 이 사각형을 그대로 쓴다.
- 모든 칸을 한 배율(320px 칸 → 144 캔버스 px)과 한 발 앵커(칸 좌표 159.583, 268.333 = 카메라 383, 644)로 그린다. 앵커는 몸 중심 아래 55px(옛 시트의 0.93 발선)에 놓는다. 기준 자세 몸 키(포니테일 끝에서 발바닥까지 칸 205px)는 약 92px(보스 기준 86~96px) 이고 머리 끝은 몸 중심 위 37px 로 옛 시트(49.5px)보다 낮다. 난쟁이 축소는 칸 크기와 발 오프셋을 함께 줄인다.
- 칸별 알파 상자 재정렬을 하지 않는다. 좌우 반전을 하지 않는다(걷기는 정면 한 장, 돌진만 좌우 전용).
- 앉은 자세는 기준 카메라보다 높게 잡혀(발 616 대 644) 도구가 발선으로 내린다: 판 짐 주저앉기 `per_frame`, 삐침 반복 `fixed`. 표창을 던진 뒤 웅크리는 것과 돌진 중 발선이 2px 안쪽으로 오르내리는 것은 원본 그대로다.
- 분신·잔상 프레임(`get_shadow_clone_frame_spec`)은 지금 칸에서 몸 사각형(128)이 차지하는 정사각 영역(칸 좌표 약 17.4, 3.9, 284.4)을 넘긴다. 플레이필드가 이 영역을 분신·잔상 크기 사각형에 그린다.
- 텍스처는 `ProjectResourceLoader.load_imported_texture` 로만 읽고, 프리웜은 부트·스테이지 진입 경로에서 한 단계에 한 장이다. 선언 격자와 크기가 다르면 `push_error` 한다.

## 선택 우선순위와 시계

패배 > 승리 > 스턴 > 돌진 > 분신 시전·구름장막 준비 > 표창 > 공 받아치기 > 회전 > 걷기 > 정지.

- 결과: `boss_result_elapsed` 가 있으면 그것, 없으면 결과가 바뀔 때 0부터 재는 렌더러 시계. 점수를 따면 1.44초 들썩임·부채 뒤 웃음 반복, 점수를 잃으면 선 채로 어깨가 처지고 눈물이 고인 채 끝나고, 판을 진 전리품 단계만 `SCOREBOARD_TOTAL_DURATION + 0.05`(1.8초) 뒤 주저앉아 훌쩍인다.
- 스턴: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·`boss_electric_stun_active` 중 하나면 고르고, 스턴이 시작될 때 0번 칸부터 휘청인다. 복면이라 입 표정은 없고 X자 눈이 기절을 알린다(게이트 A 사용자 선택).
- 돌진: 탈출은 `stage7_akamu_escape_progress`, 구름장막 하강은 진행도의 앞 절반·상승은 뒤 절반, 공유 AI 돌진은 `boss_dash_progress` 를 쓴다. 진행도가 없는 극정호신 돌진은 낮은 돌진 구간을 0.48초 주기로 돈다. 방향은 극정호신 방향 → 선언된 `boss_facing` → 렌더러 facing 순이다.
- 표창: `stage7_akamu_shuriken_casting` 동안 렌더러 시계로 부채 방패를 펴고 웅크리는 0~12칸, 표창이 날아가는 공격 창(출처 `shuriken`, 0.2초) 동안 13~28칸(손끝 섬광과 함께 던지고 웅크렸다가 기준 자세로 일어섬).
- 공 받아치기: 공유 상태의 `boss_hit_progress` 가 있으면 그것, 없으면 공유 단계 번호 + 단계 안 렌더러 시계, 공유 상태가 없으면 7층 공격 창 진행도. 앞으로 휘두른 뒤 되받아치는 먹빛 초승달(10칸)에 이어 웅크린 타격 자세(12칸)가 진행도 0.5 다.
- 걷기·정지: 렌더러 자체 시계. 공유 `boss_sprite_frame`·`boss_idle_frame` 은 쓰지 않는다.
- 회전: 이동 방향이 0.08초 넘게 바뀌면 0.48초 회전(부채를 펼쳐 휘두르며 한 바퀴) 뒤 얼굴 방향을 바꾼다. 스턴·결과·돌진·시전·공 받아치기 중에 바뀐 방향은 회전 없이 조용히 바꾼다.

## 검증

- 스모크 `stage7_akamu_sprite_runtime_smoke`: 14개 경로·`.import`, 선언 격자, 텍스처 크기 = 격자 x 320, `ImageTexture` 아님(임포트된 BPTC), 발 앵커(몸 중심 아래 55px)·한 크기 144px·난쟁이 축소, 공 받아치기·표창 구간·돌진 진행도·구름 하강→상승 이음, 우선순위, 분신 몸 영역, 정지 반복 시계, 회전(유지 시간·바쁜 동안 조용히), 결과 반응(웃음 반복, 선 채로, 전리품 단계만 주저앉기, 렌더러 시계 재시작).
- 이어하기 포털: `battle_resources_boss_victory_result_specs_smoke` 의 `7:` 줄.
