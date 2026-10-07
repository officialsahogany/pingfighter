# 1층 포도대장 칠한 치비 고프레임 (변형 `podo`, 2026-10-08)

사용자 요청(2026-10-07~08): 각시탈을 보스 기준으로 다시 만든 뒤 "포도대장의 시트는 어떠한가" → 점검(이어하기 포털 버그는 545eb0d70 에서 먼저 고침) → "포도대장 만들기 진행하자" → 게이트 A "B 칠한 포도대장", 포승줄 "줄 끝은 손에 쥐고 던짐", 공 받기 "손바닥으로 밀쳐냄".

- 보스 기준 문서: `docs/art/art_direction.md` "보스 캐릭터 기준", `docs/sprites/boss_sprite_runtime_contract.md` "High-Frame Boss Standard".
- 런타임 계약: `docs/sprites/stage1_pododaejang.md`. 포장 도구: `godot/tools/prepare_stage1_pododaejang_highframe_sprites.py`.

## 점검 (옛 시트)

2026-06-27 시트는 256px 칸의 8칸 3x3 여섯 장(정지·공 받기 겸 포승줄·돌진·스턴·승리·패배)과 16칸 4x4 걷기 한 장이었다. 모두 255색 팔레트(P 모드)라 지금 색 게이트가 거부한다. 정면 치비라 정체성은 기준에 가까웠지만, 걷기는 카메라 쪽으로 걸어오고 돌진은 달려오는 한 장뿐이었고, 회전·좌우 돌진·웃음 반복·삐침 반복·이어하기 포털이 없었고, 스턴은 X자 눈 대신 눈을 감고 흔들렸다. 포졸 부르기는 공 받기 시트를 빌려 썼고, 공을 받을 때마다 포승줄을 휘둘렀다. 256px 정사각 칸을 115.2x134.4 상자에 늘려 가로가 약 14% 눌렸고(게임 폭 55px, 기준 보스 60~85px), 돌진 시트 발선이 정지보다 높아 돌진할 때 7~11px 튀었고, 승리 3~5 칸은 갓 꼭대기가 칸 위 끝에 닿아 잘렸다. 이어하기 화면은 이 3x3 승리 시트를 4x2 로 잘라 반쪽 몸·두 머리를 그렸다(545eb0d70 에서 격자 선언으로 먼저 고치고, 이번 4x2 포털로 그 선언을 비움).

## 게이트 A: 화풍

- 옛 캐릭터 `cmqvyclgi000pvtk52vv0dn2j` 에서 갓·관복·흉배·포승줄을 그대로 두고 화풍만 다른 두 안을 뽑아 같은 보드(`pododaejang_gate_a_board_v1.png`: 기준 3인·새 묵선·새 돌무지·새 산적·달지·새 각시탈·지금 포도대장과 같은 머리 높이 얼굴 비교, 1층 바닥 위 게임 배율 비교)로 보였다: A "Chibi Keep Style"(지금 셀 채색 유지), B "Chibi Painted Chief"(산적·묵선·각시탈과 같은 칠한 치비, 조금 더 다부짐). 두 안 모두 게임 배율 몸 키 약 97px.
- **사용자 선택(2026-10-08): B 칠한 포도대장, 포승줄은 줄 끝을 손에 쥐고 던지며(날아가는 줄과 묶는 줄은 게임이 그리고 묶는 동안 당기는 반복을 따로 만듦), 공 받기는 손바닥으로 밀쳐냄.**

## 제작 (v1)

- B 누끼(테두리에서 이어진 흰 배경과 발밑 그림자만 지움)를 1024 흰 바탕(키 655px, 가로 중앙 512, 발 y 859)으로 올린 캐릭터: `cmuybr33v000712xkhb15heds`(`pododaejang_chibi_identity_upload_v1_512.png` 는 512 축소본). 정면 한발 기준 자세 "Front Step" `cmuybsg3i0003i7wg89v6gjr2`.
- 핵심 자세 4개(각 3크레딧, `pododaejang_chibi_key_poses_v1.png` 에 기준 자세와 함께): 스턴 "Dizzy X Stun" `cmuybsppu0004zh682uuayndo`(X자 눈, 벌린 입, 비뚤어진 갓), 승리 "Victory Laugh" `cmuybsgxg0003d3ijx8n683il`(한 손은 허리, 한 손으로 수염을 쓸며 웃음), 패배 "Defeat Sulk" `cmuybsmae000xi7wgltez5qkf`(책상다리, 팔짱, 눈물), 포승줄 당기기 "Rope Haul" `cmuybsifp0007i7wgyo64dfxv`(넓게 버티고 주먹에 짧은 줄 끝만).
- 모션 15개(각 turbo 5크레딧, `first_frame` + `raw_prompt`, 반복은 같은 자세를 첫·끝으로, 포승줄 던지기는 기준 자세에서 당기기 자세로). 다시 뽑은 take 없음. 돌진은 각시탈 때와 같은 "side-scrolling camera locked ... keeping the same size and distance" 문구.
- 프레임은 `regenerate_single_spritesheet`(frameSize MAX = 768, maxFrames MAX = 56, compression none, removeBg ultra)의 RGBA 에서만 골랐다. 내려받기는 curl.
- 프레임 선택(도구 `ROLES` 주석·기록부 `segments`): 모델이 같은 프레임을 두 번 낸 자리(직전에 남긴 프레임과 평균 RGBA 차 1.0 미만)를 뺐다. 걷기 take 는 12fps 로 나와 홀수 프레임이 모두 빠졌다.
  - 정지 0·9~26(0~8 은 시작 정지, 27 이 0), 걷기 0·4~52 짝수(54 가 0), 공 받기 0·11·12·13·14~22·24·33~43·45(느린 몸 기울이기 7~12 는 솎음, 26칸이라 정사각이 아닌 4x7).
  - 포승줄 던지기 0·3·6·9·12(느린 줄 풀기 솎음)·13~28(갓 위로 돌림)·29~32(던짐)·49(줄이 빠진 당기는 자세). 33~48 은 줄이 바닥에 깔려 카메라 끝을 넘어 쓰지 않음.
  - 당기기 0·5~42 중복 뺌(43 이 0, 두 번 당김), 포졸 부르기 0·3~41 중복 뺌.
  - 돌진 왼쪽 0·9·10 / 11~18·20·22 / 10·9·8, 오른쪽 0·10·11 / 12~22·24·25·26·28·30 / 11·10·9.
  - 회전 0·3·6·9·12 / 14~29(등이 보이는 19~23 포함) / 32·35·38·41, 스턴 0·3~49(50 이 0), 승리 0·2~15·19~28·30·31, 웃음 0·5~44·46(47 이 0), 점수 잃음 0·7~14·16~22·24·27~32, 주저앉기 0~18·20·22·24·28·30, 삐침 0·5·6·8·10·12·14·17·19·21~26·34~38(39 가 0).
- 카메라 보정(배율은 갓 챙 폭으로 쟀다, 기준 319px; 남색 소매가 섞이지 않게 거의 검고 무채색인 화소만 센다).
  - 공 받기는 손바닥을 내밀며 카메라 쪽으로 다가와 최대 1.13배(챙 361px)·발선 31px 아래였고, 포승줄 던지는 칸은 최대 1.12배, 주저앉기는 1.05~1.07배였다. 이 셋은 칸마다 챙 폭으로 잰 배율로 발 자리를 중심으로 줄이고(`zoom_per_cell`) 발선을 맞췄다. 삐침 반복은 1.056배 고정.
  - 승리 take 는 깡충 뛴 4~8 이 3번 발선을 빌리고 나머지는 칸마다, 웃음 반복(20px 위)·스턴(13px 위)·당기기(23px 위)는 한 번에 기준 발선으로 내렸다. 포승줄 던지는 칸(29~32)은 발 아래로 늘어진 줄 때문에 28번 발선을 빌렸다.
  - 돌진은 칸마다 남색 도포 가운데를 기준 자세 자리(379 근처)로 옮겼다(`x_offsets_px`).
- 포장 결과를 칸마다 다시 재면 발선 274(320 칸)·갓 챙 132~134px 가 모든 자세에서 같다(갓이 기우는 스턴·회전·돌진, 공중의 승리 깡충, 줄이 늘어진 던지는 칸은 제외).
- 모든 원본 프레임이 2,000색 게이트를 넘었고(프레임당 약 2만~3만 색), 고른 원본 프레임의 바깥 2px 알파가 0 이다.
- 전 칸 보드 `pododaejang_chibi_highframe_motion_contact_v1.png`, 기록부 `pododaejang_chibi_highframe_runtime_manifest_v1.json`(take id, native 프레임, 격자, 보정값, 칸별 색 수, sha256). 전투 시트 15장 411칸, BPTC 약 43.2MiB, 이어하기 포털 4x2/384.
- `raw_native/`(약 0.13GB)는 올리지 않았다(저장소 밖 `C:/claude_tmp/podo_hf_20261008/raw_native_v1/`). 기록부의 시트 id 로 같은 설정으로 다시 받아 `--raw` 로 도구를 돌린다.
- 크레딧(이번 회차): 게이트 A 6 + 기준·핵심 자세 15 + 모션 15개 75 = 96.

## 런타임

- 렌더러 `godot/scripts/stages/stage1/stage1_pododaejang_highframe_renderer.gd`(새 소유자): 시트 15장 `MOTION_GRIDS`, 320 칸을 136px 한 배율로, 기준 자세 발 앵커(157.917, 274.167)를 포도대장 문맥의 시각 중심(히트박스 가운데 아래 30px) 아래 65px(달지·각시탈과 같은 발선)에. 기준 자세 몸 키 약 95.6px. 우선순위·시계는 `docs/sprites/stage1_pododaejang.md`.
- `stage1_boss_actor_renderer.gd`: 변형 `podo`(탑 산적 정체성 제외)를 이 렌더러로 넘기고 `place()` 로 배치. 옛 3x3/4x4 포도대장 격자 상수와 선택 함수는 지움.
- `battle_boss_sprite_paths.gd`·`battle_resources.gd`: 새 경로, 15장 + 포털을 임포트된 텍스처로 단계 진입·결과 프리웜에서 싣고, 포도대장 전용 키는 단계 종료가 지운다. 이어하기 화면의 격자 선언(`CONTINUE_VICTORY_SHEET_GRIDS`)은 비웠다.
- `stage1_pododaejang_arrest_rope_skill_state.gd`: 줄은 그려진 주먹(`ROPE_HAND_OFFSET` +0.5, +57.3)에서 나가고, 진행도 0.65(`ROPE_RELEASE_PROGRESS`) 뒤의 비행 진행도를 낸다. `stage1_pododaejang_skill_renderer.gd` 는 그 전에는 줄을 그리지 않는다. 판정·시간은 그대로.
- `stage1_pododaejang_patrol_guards_skill_state.gd`: 부르기 진행도 `boss_patrol_guards_summon_progress`.
- `victory_highlight_actor_resolver.gd`: 포도대장 걷기 재생 분기(각시탈과 같은 정면 걷기 도우미).
- 옛 2026-06 시트 7장과 `.import` 는 지웠고, `pododaejang_sprite_set_manifest.json` 에는 새 시트 안내와 포졸 기록만 남겼다.

## 검증

사용자 수락 2026-10-08 "좋다", 크기는 "기준대로 96px"(옛 그림은 1.2배로 늘려 약 119px 였다; 점검 보고의 99px 는 96x112 로 잘못 잰 값). 수치는 착지 메시지에, 장면은 수락 보드 `pododaejang_chibi_highframe_acceptance_board_v1.png` 에 있다.

## 알려진 한계

- 포졸 순찰 시트는 2026-06 그대로(256색 8칸)다.
