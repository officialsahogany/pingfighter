# 1층 각시탈 스프라이트 계약 (변형 `gaksi`)

1층 보스 변형 각시탈(원본 코드명 `talkwangdae`, 변형 키 `gaksi`)의 전투 시트 런타임 계약이다. 보스 기준은 `docs/art/art_direction.md` 의 "보스 캐릭터 기준"과 `docs/sprites/boss_sprite_runtime_contract.md` 의 "High-Frame Boss Standard" 이고, 생성·누끼 규칙은 `.claude/skills/sprite-generation/SKILL.md` 를 따른다. `gaksi`·`gaksital`·`GAKSITAL_*` 는 호환 식별자라 이름을 바꾸지 않는다.

- 렌더러: `godot/scripts/stages/stage1/stage1_gaksital_highframe_renderer.gd` (1층 보스 렌더러 `stage1_boss_actor_renderer.gd` 가 변형 `gaksi` 일 때 넘긴다)
- 경로: `godot/scripts/resources/battle_boss_sprite_paths.gd` 의 `GAKSITAL_BOSS_*`, 단계 진입 사양: `battle_resources.gd` 의 `_get_stage1_gaksital_boss_texture_specs`
- 포장 도구: `godot/tools/prepare_stage1_gaksital_highframe_sprites.py` (색 게이트 `godot/tools/boss_sheet_color_gate.py`)
- 기록부: `docs/art_candidates/gaksital_chibi_highframe_20261007/gaksital_chibi_highframe_runtime_manifest_v1.json`, 전 칸 보드 `gaksital_chibi_highframe_motion_contact_v1.png`, 후보 기록 같은 폴더 `README.md`
- 스모크: `godot/tests/stage1_gaksital_highframe_sprite_smoke.gd`(렌더러), `godot/tests/stage1_gaksital_sprite_smoke.gd`(자원 연결)
- 실창 QA: `godot/tools/run_stage1_gaksital_sprite_visual_qa.ps1` (전 칸·실제 1층 보스 렌더러)

## 시트 (칠한 치비 고프레임 v1, 2026-10-07)

2026-07 시트(256px 칸, 8칸 3x3 여섯 장과 16칸 4x4 세 장, 256색 팔레트, 왼쪽 걷기는 오른쪽 걷기를 칸마다 뒤집은 것, 돌진은 한 장 반전)를 보스 기준에 맞춰 다시 만들었다. 사용자 "각시탈 시트도 현재 기준에 맞나?" → "시작하자." 뒤 게이트 A 에서 "B 칠한 각시탈"과 "부채 늘 손에 쥠"을 골랐다: 붉은 하회탈 모양 탈이 살아 있는 얼굴(초승달 눈, 굵은 눈썹, 이를 드러낸 웃음), 금 장식을 단 검은 상투, 붉은 매듭의 색동 저고리, 남색 띠, 흰 바지, 오른손(화면 왼쪽)에 늘 쥔 소나무·매화 그림 크림색 부채. 모든 시트는 `godot/assets/sprites/stage1/gaksital/` 에 있고 BPTC VRAM, 밉맵 없음이다. 칸은 AutoSprite 768px 카메라를 320px 로 줄인 것이다.

| 키 | 파일 | 격자 (열, 행, 칸) | 재생 |
| --- | --- | --- | --- |
| `idle` | `gaksital_idle_chibi_hf_v1_4x5.png` | 4, 5, 19 | 1.0초 반복 (어깨를 들썩이며 두 번 살랑) |
| `walk` | `gaksital_walk_chibi_hf_v1_4x6.png` | 4, 6, 21 | 0.875초 반복 (제자리 탈춤 두 걸음, 좌우 공용 정면 걸음) |
| `hit` (공 받기) | `gaksital_hit_chibi_hf_v1_4x7.png` | 4, 7, 28 | 공유 공 접촉 진행도 (부채로 몸 앞을 탁 치고 반대편에 낮게 멈췄다가 왼쪽 위로 쓸어 올려 머리 옆으로) |
| `fan_throw` | `gaksital_fan_throw_chibi_hf_v1_5x8.png` | 5, 8, 37 | 준비 0.8초 진행도(0~22칸: 부채를 접어 왼쪽으로 뻗었다가 머리 뒤로 젖혀 버팀) + 던진 뒤 0.5초 렌더러 시계(23칸 휘두름부터 36칸: 부채를 낮게 펼쳤다가 머리 옆으로) |
| `fan_wind` | `gaksital_fan_wind_chibi_hf_v1_6x8.png` | 6, 8, 46 | 충전 1.2초 진행도(0~34칸: 펼친 부채로 몸 앞에 두 번 원, 잔상 호) + 소용돌이가 생긴 뒤 0.45초 렌더러 시계(35칸 카메라 쪽으로 크게 부침부터 45칸) |
| `dash_left` | `gaksital_dash_left_chibi_hf_v1_4x5.png` | 4, 5, 20 | 돌진 진행도 (기울기 3 / 미끄러지는 웅크림 14 / 일어서기 3) |
| `dash_right` | `gaksital_dash_right_chibi_hf_v1_3x5.png` | 3, 5, 15 | 돌진 진행도 (기울기 3 / 웅크림 9 / 일어서기 3) |
| `turn` | `gaksital_turn_chibi_hf_v1_4x6.png` | 4, 6, 24 | 0.08초 유지 뒤 0.44초 춤꾼의 한 바퀴(등이 보이는 칸 포함) |
| `stun` | `gaksital_stun_chibi_hf_v1_5x9.png` | 5, 9, 45 | 1.875초 반복 (탈 위 X자 눈, 벌린 입, 반쯤 접힌 부채를 늘어뜨리고 휘청) |
| `victory` | `gaksital_victory_chibi_hf_v1_4x8.png` | 4, 8, 31 | 점수 땀: 1.44초 한 번 (깡충 뛰고 앞으로 몇 걸음, 부채를 머리 위로 치켜들며 크게 웃음) |
| `victory_loop` | `gaksital_victory_loop_chibi_hf_v1_6x7.png` | 6, 7, 42 | 이어서 1.92초 반복 (부채를 흔들며 깡충깡충 웃음) |
| `defeat` | `gaksital_defeat_chibi_hf_v1_5x8.png` | 5, 8, 40 | 점수 잃음: 1.44초 한 번, 선 채로 (어깨가 처지고 부채를 접어 삐죽, 씩씩대며 부채질하고 발을 굴렀다가 다시 펼침) |
| `defeat_slump` | `gaksital_defeat_slump_chibi_hf_v1_4x7.png` | 4, 7, 27 | 판 짐(전리품 단계) 점수판이 닫힌 뒤 0.8초 책상다리로 털썩 |
| `defeat_loop` | `gaksital_defeat_loop_chibi_hf_v1_6x6.png` | 6, 6, 36 | 이어서 1.71초 반복 (팔짱 끼고 접은 부채를 무릎에 얹은 채 눈물 고인 채 삐침) |

- 이어하기 포털 `gaksital_victory_portal_chibi_hf_v1_4x2.png`(4x2, 384px 칸, 웃음 반복 8칸)는 `GAKSITAL_BOSS_VICTORY_PATH` 다. 이어하기 화면이 `boss_victory_sheet` 를 4x2 로 자른다.
- 격자는 렌더러 `MOTION_GRIDS` 와 기록부에 선언하고 텍스처 크기에서 추론하지 않는다(파일 이름의 열x행도 같다). 칸은 왼쪽에서 오른쪽, 위에서 아래 순서이고 마지막 줄 뒤쪽은 비어 있을 수 있다.
- 전투 시트 14장은 431칸, BPTC 약 43.2MiB 다. 옛 9장은 1024² 세 장과 768² 여섯 장을 무손실로 임포트해 VRAM 에서 비압축 약 25.5MiB 였다. 결과 반응도 전투 중에 쓰니 14장 모두 단계 진입에서 임포트된 텍스처로 읽는다.

## 원본

- AutoSprite 캐릭터 `cmuwyzg01000ies6t0ovbnr1q`(게이트 A B안 누끼를 1024 흰 바탕, 부채 포함 키 655px, 가로 중앙 512, 발 y 859 로 올림). 정면 한발 기준 자세 "Front Step" `cmuwz0o4v001yab3tze69wi5c` 에서 중립 모션이 출발한다. AutoSprite 카메라에서 기준 자세 발선은 629, 신발 가운데는 405, 흰 바지 가운데는 401 이다.
- 게이트 A 두 안은 옛 캐릭터 `cmqpewcsl003911vifeko0cwj` 에서 뽑았다: A "Chibi Pixel Mask" `cmuwyemo80007139wubd8bem2`(지금 도트 질감 유지), B "Chibi Painted Mask" `cmuwyempm000314lqy4bo89et`(채택).
- 핵심 자세(각 3크레딧): 스턴 "Dizzy X Stun" `cmuwz0ord002nab3tccukhe1e`, 승리 "Victory Laugh" `cmuwz0pj5002wab3t7y5mcz1s`, 패배 "Defeat Sulk" `cmuwz0q3v0004go383dqrp5d1`.
- 모션 14개는 turbo `first_frame` + `raw_prompt`, 반복 모션은 같은 자세를 첫·끝 프레임으로 준다. 중립 모션 지시문은 "Keep the grinning red Hahoe mask face, the single cream folding fan in his right hand and bold ink outlines", 표정 모션은 "Keep the painted chibi style, the red mask, the single cream folding fan ...". 돌진은 처음부터 산적 때 찾은 "side-scrolling camera locked ... same size and distance" 문구로 받았다(다시 뽑은 take 없음).
- 프레임은 `regenerate_single_spritesheet`(frameSize MAX, maxFrames MAX, compression none, **removeBg ultra**)로 받은 native 768px 56프레임 RGBA 에서만 고른다.
- 카메라가 기준 자세와 다르게 잡힌 take 는 도구가 결정론적으로 바로잡는다(배율 측정은 상투의 금 장식 구슬 지름, 기준 23px).
  - 삐침 핵심 자세는 약 1.27배 크게 잡혔고(구슬 29px), 주저앉는 take 는 앉는 동안 카메라가 다가간다(구슬 1.00 → 1.29배). 삐침 반복은 1/1.27, 주저앉기는 native 0~24 프레임에 걸쳐 1.0 → 1.27 로 선형 보정해 발 자리를 중심으로 줄인다(`RESCALE`).
  - 승리 핵심 자세는 배율은 같고(구슬 0.98배) 발선만 39px 아래(668)다. 크게 웃는 표정과 젖힌 고개 때문에 탈이 커 보일 뿐 가슴 매듭 폭도 같다. 승리 take 는 깡충 뛴 3~6 프레임만 2번의 발선을 빌리고 나머지는 칸마다 발선을 맞춘다. 웃음 반복은 한 번에 맞춘다.
  - 스턴 핵심 자세는 발선이 10px 위(619)라 한 번에 내린다.
  - 돌진 take 는 몸이 카메라를 가로질러 미끄러진다(오른쪽은 native 21 부터 카메라 끝에 잘림). 전투가 보스를 직접 옮기므로 돌진 칸은 흰 바지 가운데가 기준 자세 자리에 오도록 칸마다 옆으로 옮긴다(`X_TRACK`). 머리와 상체는 돌진 쪽으로 기운 채 남는다.
  - 발선은 흰 바지 아래 열의 가장 낮은 불투명 줄로 잰다. 그래서 발보다 낮게 휘두른 부채는 발선에 들어가지 않는다.
- 모델이 같은 프레임을 두 번 낸 자리(직전에 남긴 프레임과 평균 RGBA 차 1.0 미만)는 뺀다. 고른 원본 프레임은 모두 바깥 2px 알파 0 이다.
- take 별 재내보내기 시트 id, 원본 영상 id, native 프레임 번호, 바로잡은 값(`ground_offsets_px`·`zoom_per_cell`·`x_offsets_px`)은 기록부에 있다. `raw_native/` 는 올리지 않으니 같은 설정으로 다시 받아 `--raw` 로 도구를 돌린다.
- 크레딧: 게이트 A 6, 기준·핵심 자세 12, 모션 14x5 = 88.

## 그리기 계약

- 1층 보스 렌더러는 변형이 `gaksi` 이면 `_select_gaksital_sheet` 로 넘기고, 선택의 `anchor == "gaksital"` 이면 `gaksital_highframe_renderer.place()` 로 칸·몸 사각형·스턴 별 중심을 받는다. 옛 3x3/4x4 각시탈 격자 상수와 `_gaksital_static_selection` 은 지웠다.
- 모든 칸을 한 배율(320px 칸 → 152 캔버스 px)과 한 발 앵커(칸 좌표 168.75, 262.083 = 카메라 405, 629)로 그린다. 발은 각시탈 문맥의 96x112 시각 중심 아래 70px, 같은 1층 바닥의 달지 고프레임과 같은 선이다(점수판 아래로 머리가 내려온다). 기준 자세 몸 키(상투에서 발바닥까지 칸 196px)는 약 93.1px(보스 기준 86~96px, 옛 시트 96~98px)다. 보스 축소는 `boss_sprite_draw_size.y / 112` 로 칸 크기와 발 거리를 함께 줄인다.
- 몸 사각형 96x112(발 위 100px), 스턴 별은 발 위 104px(머리 위). 칸별 알파 상자 재정렬과 좌우 반전을 하지 않는다(걷기는 정면 한 장, 돌진만 좌우 전용). 옛 시트는 256px 정사각 칸을 96x112 상자에 늘려 가로가 약 14% 눌려 보였다.
- 단계 진입 사양(`prefer_imported`): 공용 키 `boss_walk_left/right_sheet`·`boss_sprite_sheet`(걷기 한 장), `boss_idle_sheet`, `boss_attack_sheet`·`boss_hit_sprite_sheet`(공 받기), `boss_dash_sheet`(오른쪽 돌진), `boss_turn_sheet`, `boss_stun_sheet`, `boss_fan_throw_sheet` 와 각시탈 전용 키 `boss_gaksital_dash_left_sheet`·`boss_gaksital_fan_wind_motion_sheet`·`boss_gaksital_victory_reaction_sheet`·`boss_gaksital_victory_loop_sheet`·`boss_gaksital_defeat_reaction_sheet`·`boss_gaksital_defeat_slump_sheet`·`boss_gaksital_defeat_loop_sheet`, 결과 키 `boss_victory_sheet`(포털)·`boss_defeat_sheet`(점수 잃음 반응). 단계 종료(`_clear_boss_textures`)가 각시탈 전용 키를 지운다. 렌더러는 경로로 공유 로더 캐시에서 찾기만 한다(그리기 중 읽기 없음).
- 공 받기 시트는 `boss_attack_sheet` 에 실리므로 정사각이면 안 된다(정사각·512px 이상이면 공용 공 접촉이 16 x 0.045초로 바뀐다). 4x7(1280x2240)이라 공용 8 x 0.075초 그대로다.
- 부채 던지기: 준비 동안 `stage1_fan_throw_windup_progress`(상태 `WINDUP_FRAMES` 48 = 0.8초)로 0~22칸, 준비가 끝나는 틱에 부채가 날아가고(`boss_fan_throw_active` 가 꺼짐) 렌더러 시계로 0.5초 동안 23~36칸.
- 날아가는 부채의 출발점(사용자 2026-10-07 "휘두르는 부채 자리로"): 해제 칸(23칸)에 그려진, 어깨 위로 휘두른 부채(`FAN_RELEASE_POINT` 칸 좌표 88.6, 146.9, 흐린 부채의 알파 가중 중심)다. 상태는 같은 점을 `RELEASE_FAN_OFFSET`(패들 가운데·히트박스 가운데에서 -38.1, +40.3)으로 쓰고, 렌더러의 `fan_release_point(context)` 와 1px 안에서 같다. 옛 출발점(패들 가운데 아래)은 새 발선에서 탈 얼굴 위라 날아가는 첫 순간 부채가 얼굴을 가렸다. 새 출발점은 왼쪽 38px·아래 20px 이고, 부채는 여전히 플레이어 가운데를 겨눈다(분노 때 세 장도 같은 점에서).
- 부채바람: 충전 동안 `stage1_fan_wind_charge_progress`(상태 `CHARGE_FRAMES` 72 = 1.2초)로 0~34칸, 충전이 끝나 소용돌이가 생기는 틱부터 렌더러 시계로 0.45초 동안 35~45칸. 소용돌이·포획 그림은 `stage1_gaksital_fan_throw_renderer.gd` 그대로다.
- 휘두른 뒤 동작(두 기술 모두)은 스턴·결과·돌진이 끼어들면 버린다.

## 선택 우선순위와 시계

패배 > 승리 > 스턴 > 돌진 > 부채 던지기 > 부채바람 > 공 받기 > 회전 > 걷기 > 정지.

- 결과: `boss_result_elapsed` 가 있으면 그것, 없으면 결과가 바뀔 때 0부터 재는 렌더러 시계. 점수를 따면 1.44초 반응 뒤 웃음 반복, 점수를 잃으면 선 채로 끝나고, 판을 진 전리품 단계만 `SCOREBOARD_TOTAL_DURATION + 0.05` 뒤 주저앉아 삐친다.
- 스턴: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·전기 스턴·`boss_whip_post_stun_active` 중 하나(옛 분기는 앞의 하나와 휘두름 뒤 스턴만 봤다).
- 돌진: `boss_dash_progress` 로 기울기 → 웅크림 → 일어서기(진행도 0.18 / 0.82 경계). 방향은 `boss_dash_direction` → 렌더러 facing. 부채 두 기술은 준비·충전 동안 AI 가 보스를 세워 둔다.
- 공 받기: `boss_hit_progress` 가 있으면 그것, 없으면 공유 단계 번호 + 단계 안 렌더러 시계(8단계 x 0.075초).
- 회전: 이동 방향이 0.08초 넘게 바뀌면 0.44초 한 바퀴. 스턴·결과·돌진·공 받기·부채 기술 중에 바뀐 방향은 회전 없이 조용히 바꾼다.
- 승리 하이라이트 재생: `victory_highlight_actor_resolver.gd` 의 각시탈 분기가 걷기를 선언 격자·같은 발선·같은 칸 크기로 다시 그린다(다른 자세는 공용 경로처럼 실루엣). 공용 경로 씰은 포도대장을 픽스처로 쓴다.

## 부채 VFX 자산

| 자산 | 런타임 파일 | 쓰임 |
| --- | --- | --- |
| 날아가는 부채 | `gaksital_fan_projectile_imagegen_v1.png` | 256x256 RGBA. 작게(약 hit_radius 24) 그리고 텍스처 가운데를 축으로 프레임마다 돌린다(Python `_draw_fan_shape` 대응). 정사각 캔버스 가운데 부채라 회전해도 굴러 보이지 않는다. |
| 부채 던지기 스킬 카드 | `gaksital_fan_throw_skillcard_imagegen_v2.png` | 408x120 RGBA, 약 3.4:1. 글자·게이지를 굽지 않는다(HUD 가 쿨다운을 채운다). |
| 부채바람 소용돌이 | `gaksital_fan_wind_vortex_16f_autosprite_v1.png` | 1024x1024, 4x4, 16칸 반복, 256px 칸. 키 `boss_fan_wind_sheet`, `stage1_gaksital_fan_throw_renderer._draw_fan_wind_sheet` 가 `spin_phase` 로 칸을 고르고 지름 `128 * growth_scale`, 마지막 30프레임에 흐려진다. 텍스처가 없으면 절차 소용돌이, 포획 고리·공전 공은 두 경우 모두 절차로 위에 그린다. |
| 부채바람 스킬 카드 | `gaksital_fan_wind_skillcard_imagegen_v1.png` | 408x120 RGBA 불투명, 부채 던지기 카드와 같은 틀. `FAN_WIND_SKILLCARD_TEXTURE_PATH`. |

이 넷의 sha256·출처는 `gaksital_boss_sprite_manifest.json` 의 `skill_vfx_assets` 에 있다(2026-07 전투 시트 목록은 그 파일에서 뺐다).

## 검증

- `stage1_gaksital_highframe_sprite_smoke`: 14개 경로·`.import`·선언 격자, 임포트된 BPTC, 단계 프리웜 한 장씩, 공 받기 시트가 정사각이 아님, 포털 4x2, 걷기 좌우 별칭, 발선(달지와 같은 선)·한 크기·축소, 몸 키 86~96px, 스턴 별, 우선순위(스턴 원천 다섯), 실제 부채 던지기 상태로 준비 구간과 던진 뒤 동작(해제 칸에서 시작해 끝 칸까지, 돌진이 끼어들면 버림), 실제 부채바람 상태로 충전 구간과 크게 부침, 날아가는 부채가 그려진 부채 점에서 출발, 공 받기·돌진 구간, 정지 반복·회전(유지·바쁜 동안 조용히), 결과 반응, 1층 보스 렌더러 위임(포도대장은 자기 격자, 실제 `_draw()` 안 그리기), 승리 하이라이트 걷기 칸·발선, 그리기 중 읽기 없음.
- `stage1_gaksital_sprite_smoke`: 실제 `load_all` 이 18개 키에 선언 격자의 임포트된 시트를 싣는지, 포털 4x2 자르기, 부채 VFX 유지, 달지 시트 없음, 포도대장 진입이 각시탈 전용 키를 지우는지.
- 같이 고친 씰: `stage1_result_texture_variant_smoke`(각시탈 결과는 고프레임 반응), `stage1_dalji_highframe_sprite_smoke`(각시탈은 자기 렌더러), `stage1_gaksital_fan_throw_smoke`(새 렌더러 원본 계약), `victory_highlight_replay_smoke`(공용 다리 포도대장, 각시탈 다리 추가).
- 실창: `run_stage1_gaksital_sprite_visual_qa.ps1`(14장 모든 칸, 실제 1층 보스 렌더러로 정지·부채 던지기 준비·부채바람 충전·스턴·승리 웃음, 텍스처 없을 때 반증).

## 남은 것

- 부채바람의 크게 부치는 칸(35~38칸 근처)은 부채가 카메라 쪽으로 다가와 몸보다 크게 보인다.
