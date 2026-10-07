# 1층 포도대장 스프라이트 계약 (변형 `podo`)

1층 보스 변형 포도대장(변형 키 `podo`)의 전투 시트 런타임 계약이다. 보스 기준은 `docs/art/art_direction.md` 의 "보스 캐릭터 기준"과 `docs/sprites/boss_sprite_runtime_contract.md` 의 "High-Frame Boss Standard" 이고, 생성·누끼 규칙은 `.claude/skills/sprite-generation/SKILL.md` 를 따른다. `podo`·`pododaejang`·`PODODAEJANG_*` 는 호환 식별자라 이름을 바꾸지 않는다. 탑 산적(변형 `podo` 위 정체성 `sanjeok`)은 자기 렌더러(`docs/sprites/tower_sanjeok.md`)라 이 계약 밖이다.

- 렌더러: `godot/scripts/stages/stage1/stage1_pododaejang_highframe_renderer.gd` (1층 보스 렌더러 `stage1_boss_actor_renderer.gd` 가 변형 `podo` 일 때 넘긴다)
- 경로: `godot/scripts/resources/battle_boss_sprite_paths.gd` 의 `PODODAEJANG_BOSS_*`, 단계 진입 사양: `battle_resources.gd` 의 `_get_stage1_pododaejang_boss_texture_specs`
- 포장 도구: `godot/tools/prepare_stage1_pododaejang_highframe_sprites.py` (색 게이트 `godot/tools/boss_sheet_color_gate.py`)
- 기록부: `docs/art_candidates/pododaejang_chibi_highframe_20261008/pododaejang_chibi_highframe_runtime_manifest_v1.json`, 전 칸 보드 `pododaejang_chibi_highframe_motion_contact_v1.png`, 후보 기록 같은 폴더 `README.md`
- 스모크: `godot/tests/stage1_pododaejang_highframe_sprite_smoke.gd`(렌더러), `godot/tests/stage1_pododaejang_sprite_smoke.gd`(자원 연결)
- 실창 QA: `godot/tools/run_stage1_pododaejang_sprite_visual_qa.ps1` (전 칸·실제 1층 보스 렌더러)

## 시트 (칠한 치비 고프레임 v1, 2026-10-08)

2026-06 시트(256px 칸, 8칸 3x3 여섯 장과 16칸 4x4 걷기 한 장, 256색 팔레트, 카메라 쪽으로 걸어오는 걷기·달려오는 돌진, 점프 승리, 공을 받을 때마다 포승줄을 휘두르는 공 받기)를 보스 기준에 맞춰 다시 만들었다. 사용자 "포도대장의 시트는 어떠한가" → "포도대장 만들기 진행하자" 뒤 게이트 A 에서 "B 칠한 포도대장", 포승줄은 "줄 끝은 손에 쥐고 던짐", 공 받기는 "손바닥으로 밀쳐냄"을 골랐다: 구슬 갓끈을 단 넓은 챙의 검은 갓, 굵은 눈썹과 수염의 엄한 얼굴, 금 학 흉배를 단 남색 관복, 금 장식 가죽 띠, 왼쪽 허리(화면 오른쪽)에 감아 건 포승줄. 모든 시트는 `godot/assets/sprites/stage1/pododaejang/` 에 있고 BPTC VRAM, 밉맵 없음이다. 칸은 AutoSprite 768px 카메라를 320px 로 줄인 것이다.

| 키 | 파일 | 격자 (열, 행, 칸) | 재생 |
| --- | --- | --- | --- |
| `idle` | `pododaejang_idle_chibi_hf_v1_4x5.png` | 4, 5, 19 | 1.0초 반복 (숨 쉬며 눈을 좌우로 굴리고 주먹을 쥐었다 폄) |
| `walk` | `pododaejang_walk_chibi_hf_v1_4x7.png` | 4, 7, 26 | 2.25초 반복 (제자리 관원 걸음 네 걸음, 좌우 공용 정면 걸음) |
| `hit` (공 받기) | `pododaejang_hit_chibi_hf_v1_4x7.png` | 4, 7, 26 | 공유 공 접촉 진행도 (손바닥을 앞으로 탁 내밀어 "멈춰라", 버텼다가 거둠) |
| `rope_throw` | `pododaejang_rope_throw_chibi_hf_v1_4x7.png` | 4, 7, 26 | 포승줄 던지기 진행도: 0.65 까지 0~24칸(허리 줄을 풀어 넓게 서고 갓 위로 한 바퀴 돌려 앞으로 던짐), 그 뒤 25칸(시트의 줄이 사라진 당기는 자세)을 잡고 그려진 줄이 주먹에서 나감 |
| `rope_haul` | `pododaejang_rope_haul_chibi_hf_v1_4x8.png` | 4, 8, 32 | 묶는 동안 1.79초 반복 (넓게 버티고 두 번 당김, 주먹에는 짧은 줄 끝만) |
| `summon` | `pododaejang_summon_chibi_hf_v1_5x7.png` | 5, 7, 35 | 포졸 부르기 1초 진행도 (한 손을 입가에 대고 외치며 다른 팔로 가리킴) |
| `dash_left` | `pododaejang_dash_left_chibi_hf_v1_4x4.png` | 4, 4, 16 | 돌진 진행도 (기울기 3 / 갓 챙을 잡은 웅크림 10 / 일어서기 3) |
| `dash_right` | `pododaejang_dash_right_chibi_hf_v1_4x6.png` | 4, 6, 22 | 돌진 진행도 (기울기 3 / 웅크림 16 / 일어서기 3) |
| `turn` | `pododaejang_turn_chibi_hf_v1_5x5.png` | 5, 5, 25 | 0.08초 유지 뒤 0.44초 갓을 잡고 한 바퀴(등이 보이는 칸 포함) |
| `stun` | `pododaejang_stun_chibi_hf_v1_6x8.png` | 6, 8, 48 | 2.08초 반복 (X자 눈, 벌린 입, 비뚤어진 갓, 무릎이 꺾여 휘청) |
| `victory` | `pododaejang_victory_chibi_hf_v1_4x7.png` | 4, 7, 27 | 점수 땀: 1.44초 한 번 (으쓱 뛰고 한 손은 허리, 한 손으로 수염을 쓸며 크게 웃음) |
| `victory_loop` | `pododaejang_victory_loop_chibi_hf_v1_6x7.png` | 6, 7, 42 | 이어서 1.96초 반복 (수염을 쓸며 거들먹거리는 웃음) |
| `defeat` | `pododaejang_defeat_chibi_hf_v1_4x6.png` | 4, 6, 23 | 점수 잃음: 1.44초 한 번, 선 채로 (찡그리고 갓 챙을 끌어내리며 발을 굴렀다가 꼿꼿이 섬) |
| `defeat_slump` | `pododaejang_defeat_slump_chibi_hf_v1_4x6.png` | 4, 6, 24 | 판 짐(전리품 단계) 점수판이 닫힌 뒤 0.8초 책상다리로 털썩 |
| `defeat_loop` | `pododaejang_defeat_loop_chibi_hf_v1_4x5.png` | 4, 5, 20 | 이어서 1.63초 반복 (팔짱 끼고 눈물 고인 채 훌쩍이다 코를 치켜듦) |

- 이어하기 포털 `pododaejang_victory_portal_chibi_hf_v1_4x2.png`(4x2, 384px 칸, 웃음 반복 8칸)는 `PODODAEJANG_BOSS_VICTORY_PATH` 다. 이어하기 화면이 `boss_victory_sheet` 를 4x2 로 자르므로, 옛 3x3 점프 시트 때문에 두었던 `CONTINUE_VICTORY_SHEET_GRIDS` 선언(545eb0d70)은 비웠다.
- 격자는 렌더러 `MOTION_GRIDS` 와 기록부에 선언하고 텍스처 크기에서 추론하지 않는다(파일 이름의 열x행도 같다). 칸은 왼쪽에서 오른쪽, 위에서 아래 순서이고 마지막 줄 뒤쪽은 비어 있을 수 있다.
- 전투 시트 15장은 411칸, BPTC 약 43.2MiB 다. 옛 7장은 1024² 한 장과 768² 여섯 장을 원본 PNG 읽기로 올려 VRAM 에서 비압축 약 18MiB 였다. 결과 반응도 전투 중에 쓰니 15장 모두 단계 진입에서 임포트된 텍스처로 읽는다. 포졸 순찰 시트(`pojol_patrol_walk_8f_autosprite_v1_pro.png`)는 그대로다.

## 원본

- AutoSprite 캐릭터 `cmuybr33v000712xkhb15heds`(게이트 A B안 누끼를 1024 흰 바탕, 키 655px, 가로 중앙 512, 발 y 859 로 올림). 정면 한발 기준 자세 "Front Step" `cmuybsg3i0003i7wg89v6gjr2` 에서 중립 모션이 출발한다. AutoSprite 카메라에서 기준 자세 발선은 658, 장화 가운데는 379, 갓 챙 폭은 319px 다.
- 게이트 A 두 안은 옛 캐릭터 `cmqvyclgi000pvtk52vv0dn2j` 에서 뽑았다: A "Chibi Keep Style" `cmuybma4v000yhjfl3pango2e`(지금 셀 채색 유지), B "Chibi Painted Chief" `cmuybmc2w0012hjfl6exiut35`(채택).
- 핵심 자세(각 3크레딧): 스턴 "Dizzy X Stun" `cmuybsppu0004zh682uuayndo`, 승리 "Victory Laugh" `cmuybsgxg0003d3ijx8n683il`, 패배 "Defeat Sulk" `cmuybsmae000xi7wgltez5qkf`, 포승줄 당기기 "Rope Haul" `cmuybsifp0007i7wgyo64dfxv`(주먹에 짧은 줄 끝만).
- 모션 15개는 turbo `first_frame` + `raw_prompt`, 반복 모션은 같은 자세를 첫·끝 프레임으로 준다. 포승줄 던지기는 기준 자세에서 당기기 자세로 끝난다. 다시 뽑은 take 는 없다.
- 프레임은 `regenerate_single_spritesheet`(frameSize MAX, maxFrames MAX, compression none, **removeBg ultra**)로 받은 native 768px 56프레임 RGBA 에서만 고른다. 걷기 take 는 12fps 로 나와 홀수 프레임이 앞 프레임과 같다.
- 카메라가 기준 자세와 다르게 잡힌 take 는 도구가 결정론적으로 바로잡는다(배율 측정은 갓 챙 폭, 기준 319px; 남색 소매는 세지 않는다).
  - 공 받기는 손바닥을 내밀며 카메라 쪽으로 한 걸음 나와 최대 1.13배·발선 31px 아래로 잡혔고, 포승줄 던지기의 던지는 칸은 최대 1.12배, 주저앉기는 앉는 동안 1.05~1.07배다. 이 세 take 는 칸마다 갓 챙으로 잰 배율로 발 자리를 중심으로 줄이고(`RESCALE` "brim") 발선을 맞춘다.
  - 삐침 반복은 1.056배 고정(챙 평균 337px)으로 줄인다. 승리 take 는 깡충 뛴 4~8 프레임만 3번의 발선을 빌리고 나머지는 칸마다 맞춘다. 웃음 반복(20px 위)·스턴(13px 위)·당기기(23px 위)는 한 번에 맞춘다. 포승줄 던지기의 던지는 칸(29~32)은 발 아래로 늘어진 줄이 발선으로 읽히지 않게 28번 발선을 빌린다.
  - 돌진 take 는 몸이 카메라를 가로질러 움직이니, 전투가 보스를 직접 옮기는 만큼 칸마다 남색 도포 가운데가 기준 자세 자리에 오도록 옆으로 옮긴다(`X_TRACK`).
  - 발선은 남색 도포 아래 열의 가장 낮은 불투명 줄로 잰다.
- 모델이 같은 프레임을 두 번 낸 자리(직전에 남긴 프레임과 평균 RGBA 차 1.0 미만)는 뺀다. 고른 원본 프레임은 모두 바깥 2px 알파 0 이다(포승줄이 카메라 끝을 넘는 던지기 36~48 프레임은 쓰지 않는다).
- take 별 재내보내기 시트 id, 원본 영상 id, native 프레임 번호, 바로잡은 값(`ground_offsets_px`·`zoom_per_cell`·`x_offsets_px`)은 기록부에 있다. `raw_native/` 는 올리지 않으니 같은 설정으로 다시 받아 `--raw` 로 도구를 돌린다.
- 크레딧: 게이트 A 6, 기준·핵심 자세 15, 모션 15x5 = 96.

## 그리기 계약

- 1층 보스 렌더러는 변형이 `podo` 이고 정체성이 `sanjeok` 이 아니면 `_select_pododaejang_sheet` 로 넘기고, 선택의 `anchor == "pododaejang"` 이면 `pododaejang_highframe_renderer.place()` 로 칸·몸 사각형·스턴 별 중심을 받는다. 옛 3x3/4x4 포도대장 격자 상수와 `_pododaejang_static_selection` 은 지웠다.
- 모든 칸을 한 배율(320px 칸 → 136 캔버스 px)과 한 발 앵커(칸 좌표 157.917, 274.167 = 카메라 379, 658)로 그린다. 포도대장 그리기 문맥은 옛 크기(`boss_sprite_draw_size` 115.2x134.4, 달지 x1.2)와 히트박스 가운데 아래 30px 의 시각 중심을 그대로 쓰고, 렌더러는 그 크기를 배율 1 로 읽어 발을 시각 중심 아래 65px 에 둔다. 히트박스 가운데에서 95px 아래, 같은 1층 바닥의 달지·각시탈 고프레임과 같은 선이다. 기준 자세 몸 키(갓 꼭대기에서 발바닥까지 칸 225px)는 약 95.6px(보스 기준 86~96px, 옛 시트 99~100px)다. 보스 축소는 `boss_sprite_draw_size.y / 134.4` 로 칸 크기와 발 거리를 함께 줄인다.
- 몸 사각형 96x112(발 위 100px), 스턴 별은 발 위 104px(갓 위). 칸별 알파 상자 재정렬과 좌우 반전을 하지 않는다(걷기는 정면 한 장, 돌진만 좌우 전용). 옛 시트는 256px 정사각 칸을 115.2x134.4 상자에 늘려 가로가 약 14% 눌려 보였다.
- 단계 진입 사양(`prefer_imported`): 공용 키 `boss_walk_left/right_sheet`·`boss_sprite_sheet`(걷기 한 장), `boss_idle_sheet`, `boss_attack_sheet`·`boss_hit_sprite_sheet`(공 받기), `boss_dash_sheet`(오른쪽 돌진), `boss_turn_sheet`, `boss_stun_sheet` 와 포도대장 전용 키 `boss_pododaejang_dash_left_sheet`·`boss_pododaejang_rope_throw_sheet`·`boss_pododaejang_rope_haul_sheet`·`boss_pododaejang_summon_sheet`·`boss_pododaejang_victory_reaction_sheet`·`boss_pododaejang_victory_loop_sheet`·`boss_pododaejang_defeat_reaction_sheet`·`boss_pododaejang_defeat_slump_sheet`·`boss_pododaejang_defeat_loop_sheet`, 결과 키 `boss_victory_sheet`(포털)·`boss_defeat_sheet`(점수 잃음 반응). 단계 종료(`_clear_boss_textures`)가 포도대장 전용 키를 지운다. 렌더러는 경로로 공유 로더 캐시에서 찾기만 한다(그리기 중 읽기 없음).
- 공 받기 시트는 `boss_attack_sheet` 에 실리므로 정사각이면 안 된다(정사각·512px 이상이면 공용 공 접촉이 16 x 0.045초로 바뀐다). 4x7(1280x2240)이라 공용 8 x 0.075초 그대로다(25칸이면 5x5 가 되어 한 칸을 더 넣었다).
- 포승줄(사용자 2026-10-08 "줄 끝은 손에 쥐고 던짐"): 던지기 0.7초(`THROWING_FRAMES` 42) 동안 `stage1_pododaejang_arrest_rope_throw_progress` 로 칸을 고른다. 진행도 0.65(`ROPE_THROW_RELEASE_PROGRESS` = 상태 `ROPE_RELEASE_PROGRESS`)까지 시트가 줄을 갓 위로 돌려 던지고, 그 뒤 25칸(줄이 빠진 당기는 자세)을 잡는다. 상태는 `stage1_pododaejang_arrest_rope_flight_progress`(해제 뒤 0→1)를 내고, 스킬 렌더러는 그 전에는 줄을 그리지 않다가 비행 진행도의 제곱으로 줄을 늘인다. 묶이는 판정·시간은 그대로다(던지기 끝에 판정).
- 줄이 나가는 자리: 해제 칸과 당기기 반복에 그려진 주먹(`ROPE_HAND_POINT` 칸 좌표 159.2, 185.5, 얼굴 아래 살색 화소 중심)이다. 상태는 같은 점을 `ROPE_HAND_OFFSET`(패들 가운데·히트박스 가운데에서 +0.5, +57.3)으로 쓰고, 렌더러의 `rope_hand_point(context)` 와 1px 안에서 같다. 옛 출발점(패들 아래 가운데)은 새 발선에서 그려진 몸 위였다. 묶는 동안(`stage1_pododaejang_arrest_rope_bound_visual_active`)은 당기기 반복을 렌더러 시계로 돌린다.
- 포졸 부르기: 부르기 1초(`SUMMON_MOTION_FRAMES` 60) 동안 상태가 내는 `boss_patrol_guards_summon_progress` 로 칸을 고른다(옛 `boss_patrol_guards_summon_frame` 8단계도 그대로 낸다).

## 선택 우선순위와 시계

패배 > 승리 > 스턴 > 돌진 > 포승줄 던지기 > 포승줄 당기기 > 포졸 부르기 > 공 받기 > 회전 > 걷기 > 정지.

- 결과: `boss_result_elapsed` 가 있으면 그것, 없으면 결과가 바뀔 때 0부터 재는 렌더러 시계. 점수를 따면 1.44초 반응 뒤 웃음 반복, 점수를 잃으면 선 채로 끝나고, 판을 진 전리품 단계만 `SCOREBOARD_TOTAL_DURATION + 0.05` 뒤 주저앉아 삐친다.
- 스턴: `active_item_boss_stun_active`·`status_boss_stun_active`·`ragnarok_hammer_boss_stun_active`·전기 스턴·`boss_whip_post_stun_active` 중 하나.
- 돌진: `boss_dash_progress` 로 기울기 → 웅크림 → 일어서기(진행도 0.18 / 0.82 경계). 방향은 `boss_dash_direction` → 렌더러 facing.
- 공 받기: `boss_hit_progress` 가 있으면 그것, 없으면 공유 단계 번호 + 단계 안 렌더러 시계(8단계 x 0.075초).
- 회전: 이동 방향이 0.08초 넘게 바뀌면 0.44초 한 바퀴. 스턴·결과·돌진·공 받기·포승줄·포졸 부르기 중에 바뀐 방향은 회전 없이 조용히 바꾼다.
- 승리 하이라이트 재생: `victory_highlight_actor_resolver.gd` 의 포도대장 분기가 걷기를 선언 격자·같은 발선·같은 칸 크기로 다시 그린다(각시탈과 같은 정면 걷기 도우미를 쓴다, 다른 자세는 공용 경로처럼 실루엣). 1층 보스가 모두 자기 분기를 가지므로 공용 경로 씰은 2층을 픽스처로 쓴다.

## 스킬 카드·포졸 자산

| 자산 | 런타임 파일 | 쓰임 |
| --- | --- | --- |
| 포승줄 스킬 카드 | `pododaejang_arrest_rope_skillcard_imagegen_v1.png` | 보스 스킬 HUD 카드 |
| 포졸 부르기 스킬 카드 | `pododaejang_patrol_guards_skillcard_imagegen_v1.png` | 보스 스킬 HUD 카드 |
| 포졸 순찰 | `../pojol/pojol_patrol_walk_8f_autosprite_v1_pro.png` | 768², 3x3, 8칸 정면 걷기. 키 `stage1_pojol_patrol_walk_sheet`, 스킬 렌더러가 작게 그린다 |

이 셋의 출처는 `pododaejang_sprite_set_manifest.json` 에 있다(2026-06 전투 시트 목록은 그 파일에서 뺐다).

## 검증

- `stage1_pododaejang_highframe_sprite_smoke`: 15개 경로·`.import`·선언 격자, 임포트된 BPTC, 단계 프리웜 한 장씩, 공 받기 시트가 정사각이 아님, 포털 4x2(격자 선언 없음), 해제 칸·해제 진행도가 상태와 같음, 발선(달지와 같은 선)·한 크기·축소, 몸 키 86~96px, 스턴 별, 우선순위(스턴 원천 다섯), 실제 포승줄 상태로 던지기 구간·해제·줄이 그려진 주먹에서 나감·묶이면 당기기 반복, 실제 포졸 부르기 상태로 부르기 구간, 공 받기·돌진 구간, 정지 반복·회전(유지·바쁜 동안 조용히), 결과 반응, 1층 보스 렌더러 위임(탑 산적은 자기 렌더러, 실제 `_draw()` 안 그리기), 승리 하이라이트 걷기 칸·발선, 그리기 중 읽기 없음.
- `stage1_pododaejang_sprite_smoke`: 실제 `load_all` 이 19개 키에 선언 격자의 임포트된 시트를 싣는지, 포털 4x2 자르기, 포졸 시트, 달지·각시탈 시트 없음, 각시탈 진입이 포도대장 전용 키를 지우는지, 그리기 문맥 크기·시각 중심이 렌더러와 같은지.
- 같이 고친 씰: `stage1_result_texture_variant_smoke`(포도대장 결과는 고프레임 반응, 이어하기 포털은 4x2), `stage1_dalji_highframe_sprite_smoke`·`stage1_gaksital_highframe_sprite_smoke`(포도대장은 자기 렌더러), `victory_highlight_replay_smoke`(공용 다리 2층, 포도대장 다리는 자기 격자).

## 남은 것

- 포졸 순찰 시트는 2026-06 그대로(256색 8칸)다. 보스 기준 밖의 소환물이라 이번 작업에 넣지 않았다.
