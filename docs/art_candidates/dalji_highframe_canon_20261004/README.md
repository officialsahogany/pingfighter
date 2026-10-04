# 달지 고프레임 달리기 디자인판 (HF-D4, 2026-10-04)

- 사용자(2026-10-04): "달지는 지금보다 이전버젼이 더 나은거같다" → 선택 "옛 그림으로 고프레임 다시" → 정지 견본 뒤 "이대로 전 모션 진행". 그렇게 만든 HF-D3(옛 9/27 칸에서 출발, 브랜치 `claude/dalji-highframe-oldart-20261004`, 착지 안 함)를 보고 사용자가 문제를 짚었다: "달지의 심각한 문제를 발견함 . 옛9/27의 시트 자체가 통일성이없음. 캐릭터의 아이덴티티가 조금씩 달라짐." 이어서 기준을 정했다: "이동할때 시트 디자인을 기준으로 해야할거같음".
- 기준 디자인(달리기 v15 시트): 갈색 윗머리 쪽, 작은 둥근 검은 모자, 흰 머리끈, 빨간 하와이 무궁화, 노란 깃 검은 저고리(소매 빨강·노랑 단), 흰 소매, 빨간 띠, 흰 바지, 갈색 신, 허리 북.
- 진단: 옛 9/27 시트는 모션마다 따로 그려져 키·얼굴·모자(상모 바람개비 유무)·소매가 조금씩 달랐고, HF-D3 는 그 칸을 그대로 따랐으니 그 차이도 따라왔다. HF-D2 는 1안 기준 자세를 `generate_pose` 로 다시 그리면서 얼굴과 옷이 흐려졌다. 그래서 이번에는 달리기 캐릭터의 원본 그림 하나에서만 출발하고, 다시 그린 자세는 쓰지 않는다.

## 제작

- 출발 그림: 달리기 v15 를 만든 AutoSprite 캐릭터 `cmosppixk00388czerl48g9uq`("Dalji original walk motion reference")의 원본 그림을 그대로 흰 바탕 1024 로 올렸다(`Dalji Canon Walk Start v1` `cmusxo3d90001tha471ov7lfl`). 이 그림에서 "멈춰 선다" take 하나(`canon_stand`, 시트 `cmusxqnt40001n7pbxvdijvwl`)를 만들어, 그 마지막 원본 프레임(55번)을 선 자세로 삼았다. 같은 영상에서 이어진 프레임이라 그림체·옷·크기가 달리기 원본 그대로다.
- 모든 모션은 그 선 자세를 다시 올린 캐릭터의 "Original" 자세를 첫 프레임(반복·제자리 복귀는 끝 프레임도)으로 고정해 만들었다. turbo, `turboMode: first_frame`, `kind: custom`, `raw_prompt: true`.
- 이어지는 동작은 앞 take 의 마지막 원본 프레임(55번)을 768→1024 흰 바탕으로 다시 올려 출발시켰다: 어지러움 → 스턴 반복, 승리 반응 → 승리 반복, 점수 패배 → 판 패배 주저앉기 → 삐침 반복. 넘어가는 칸이 한 자세로 이어진다.
- 모든 take 의 첫 프레임이 올린 그림과 픽셀 단위로 같은 자리라(정지·공 받아치기·회전·상모·돌진·어지러움·승리·패배 모두 첫 프레임 알파 상자 (247,156)-(531,619), 이어진 take 는 앞 take 55번과 동일) 카메라 하나로 포장한다.
- 원본은 모두 MAX 재내보내기(768px, 56프레임, 24fps, 무압축 RGBA, 무료). 원본 프레임 가장자리 잘림 검사(`tools/sprite_sheet_edge_cuts.py native 768`)는 첫 돌진 오른쪽 take(먼지 구름이 프레임 왼쪽 끝에서 잘림, 8프레임)만 걸려, 작은 먼지 프롬프트로 다시 만들었다. 왼쪽 돌진도 좌우가 같아 보이도록 같은 프롬프트로 다시 만들었다(큰 먼지 구름이 런타임 칸 오른쪽 밖으로 나갔다). `raw_native/` 는 커밋하지 않는다.
- 크레딧 115: 선 자세 take 5, 1차 take 9개 45(정지·공 받아치기·회전·상모·돌진 좌우·어지러움·승리·패배), 2차 4개 20(스턴 반복·승리 반복·주저앉기·작은 먼지 돌진 오른쪽), 3차 2개 10(삐침 반복·작은 먼지 돌진 왼쪽), 공 받아치기 다시 7개 35(아래 절, F 하나를 씀). 첫 돌진 좌우 2개와 1차 공 받아치기는 쓰지 않았다. 잔액 1,062(같은 계정을 쓰는 다른 작업이 그 사이 쓴 몫 포함).

| 역할 | 출발 그림 | AutoSprite 캐릭터 | MAX 시트 |
| --- | --- | --- | --- |
| 선 자세(기준) | 달리기 원본 그림 | `cmusxo3d90001tha471ov7lfl` | `cmusxqnt40001n7pbxvdijvwl` 55번 |
| 정지 | 선 자세 | `cmusxthn300042dekcqwckkxk` | `cmusy2us2000bhdwee3qg5b6g` |
| 공 받아치기 | 선 자세 | `cmutf4sng0001e3ib9e44ng8t` | `cmutfck4p0001gxf39cjsofs2` (후보 F) |
| 회전 | 선 자세 | 〃 | `cmusy2uoc0007hdwezm23sql6` |
| 상모 | 선 자세 | 〃 | `cmusy2umj0005hdweeqf03xn6` |
| 어지러움(스턴 출발용) | 선 자세 | 〃 | `cmusy2uw2000fhdwe3aere00a` |
| 점수 승리 | 선 자세 | 〃 | `cmusy2uu4000dhdweza93xghx` |
| 점수 패배 | 선 자세 | 〃 | `cmusy2uya000hhdweegeeavki` |
| 돌진 오른쪽 | 선 자세 | `cmusy8uzp000jv2cr6d49i69c` | `cmusyfeg50006ylq57lrygi38` |
| 돌진 왼쪽 | 선 자세 | `cmusypwtm0005p9m99ihqdudz` | `cmusz2pku0001p6uvf5zb5ecl` |
| 스턴 반복 | 어지러움 take 55번 | `cmusy8rej003scjsjsiryx6n7` | `cmusyfe55000nrdl07n0yp9o5` |
| 승리 반복 | 승리 take 55번 | `cmusy8si0000a3z4wde8fqxkj` | `cmusyfgyi0006yygbv39p9skt` |
| 판 패배 주저앉기 | 패배 take 55번 | `cmusy8tud0001h0ontmes1vxn` | `cmusyfe8g000prdl0i050ro38` |
| 삐침 반복 | 주저앉기 take 55번 | `cmusylgl200065745lzzdzrnk` | `cmusz27cx000e13xouw919w4t` |

## 공 받아치기 다시 (HF-D3 동작 중심)

- 사용자(2026-10-04, HF-D4 보고 뒤): "공격모션은 hf-d3 이게 맘에듬 이 모션을 중점으로". HF-D3 공 받아치기는 옛 공격 칸에서 출발해, 모자 위 긴 흰 끈이 왼쪽으로 크게 휘돌다 북을 한 번 세게 치며 노랗고 흰 섬광이 터지고, 끈이 머리 위로 돌아와 제자리로 선다(원본 8-38, 섬광 22-26 이 시트 가운데).
- HF-D3 시트를 그대로 쓰지 않은 까닭: 그 그림은 옛 공격 칸이라 모자(가로 비녀 꽂힌 검은 갓), 얼굴, 꽃 크기가 달리기 디자인과 다르다. 그래서 동작만 따르고 그림은 선 자세에서 다시 만들었다.
- 1차 HF-D4 공 받아치기(작은 북채로 북을 세 번)는 이 동작과 달랐다. 선 자세에는 긴 끈이 없어서, 끈을 직접 요구하는 프롬프트로 네 후보를 만들었다(각 선 자세 사본 캐릭터).
  - A(`cmutcn6s50014pxk0o9vvfwze`): 짧은 흰 궤적과 함께 두 번 친다.
  - B(`cmutcn7u50018pxk0s1iozh62`): 한 번 크게 치지만 붉은 폭발 표시가 원본 프레임 오른쪽 끝에서 잘린다(22-28).
  - C(`cmutct0i1000did7pbwx2m3si`, 1차 채택 뒤 2차 피드백으로 F 로 바꿈): 몸 길이만 한 흰 끈이 모자 위에서 솟아 몸을 크게 휘감는 동안 북을 한 번 치고(섬광 18-22, HF-D3 와 같은 노랗고 흰 별꼴), 끈이 사라지며 제자리로 선다. 프롬프트 요지: "Sangmo strike: a long white streamer as long as her body springs from the top of her cap and loops in one huge arc around her head while she swings her drumstick and strikes the drum once with a bright flash, then it floats down." 원본 26-27(불꽃 끝 10px 잘림)은 뺐다.
  - D(`cmutct1jv000hid7pr7seq9bi`): 끈을 먼저 휘감고 친다(순서는 HF-D3 와 가장 같다). 그러나 치는 순간의 섬광이 원본 프레임 오른쪽 끝에서 26~51px 잘린다(30-34).
- 비교 보드 `dalji_hf4_hit_compare_board.png`(HF-D3 | F | E | C | 1차, 원본 프레임, 게임 배율)와 2배 확대 비교 영상(저장소 밖, `D:/tmp/boss_highframe_20260927/dalji/dalji_hf4_hit_power_vs_hf3_focus_60fps.mp4`, 실제 속도 3번 뒤 1/3 속도 2번).
- 2차 피드백(같은 날, C 를 보고): "hf-d3가 좀더 팔을 위로 올렸다가 빠르게 내리치면서 힘차게 공격하는듯한 표정도 그렇고 더 맘에듬 ... 지금 만든건 표정도 그대로고 팔의 물리적움직임도 일정함". 그래서 끈보다 팔과 표정을 앞세운 후보 셋을 더 만들었다.
  - E(`cmutf4r3j0008fgk5bm11rkzv`): 힘주는 표정과 큰 마지막 한 방은 좋지만 그 전에 작은 북질이 여러 번 있고, 섬광·불꽃이 원본 프레임 끝에서 최대 74px 잘린다(36-40).
  - **F(`cmutf4sng0001e3ib9e44ng8t`, 채택)**: 단단한 눈썹으로 북채를 머리 위로 올려 버티다가 두 칸 만에 내리치며 입을 크게 벌려 기합을 지르고, 북에서 큰 별꼴 섬광이 터진 뒤 불꽃이 흩어진다. 프롬프트 요지: "She winds up slowly, arm stretched high over her head with a determined frown, then a lightning-fast downward drumstick strike on the drum, shouting with her mouth wide open, a compact bright flash on the drum". 원본 35-39 의 불꽃 끝만 프레임 끝에 닿는다. 그 부분은 런타임 칸 밖이고(칸 밖 픽셀 최대 2%), 칸 가장자리 11px 페더가 나머지를 흐리게 지운다. 큰 섬광(33-34)은 칸 안에 있다.
  - G(`cmutf4ttb0005e3ibtq7mbthl`): 북을 머리 위로 들어 올려 소품이 틀어진다.
- 포장: 타이밍을 맞춰 고른다(홀드도 남긴다). 팔 올리기 6-14 step 2, 버티기 22-30 step 2(중간의 작은 숙임 16-21 은 건너뜀), 내리치기 31-32, 섬광 33-35, 불꽃 36-39, 제자리 40-46 step 2. 23칸이고 북에 닿는 32번이 진행도 0.48, 섬광이 0.52~0.61 이다(HF-D3 섬광 0.43~0.57). 팔 올리기와 버티기가 0.26초, 내리치기가 0.05초라 "올렸다가 빠르게 내리친다".

## 포장 (v4)

`godot/tools/prepare_stage1_dalji_highframe_sprites.py` (`OUTPUT_VERSION` 4). 결과 `dalji_highframe_runtime_manifest_v4.json`, 전 칸 contact 보드 `dalji_highframe_motion_contact_v4.png`.

- 카메라 하나(`canon`, 원본 768): 선 자세 take 의 첫 프레임이 달리기의 기준 그림(451px)이라 원본 450px = 달리기 몸 키 96 캔버스px(칸 204.8px)로 그린다. 발 x = 선 자세 머리 가운데(381, 왼쪽·오른쪽 달리기 머리 가운데의 평균이 발 x 라서), 발선 = 선 자세 가장 낮은 몸 줄(619) 아래 620 을 (160, 261.25) 에. take 별 위치 보정은 없다(땅을 딛는 칸의 가장 낮은 몸 줄이 614~623 원본 px 안이고, 뜀은 그대로 둔다).
- 반복 4종(정지·스턴·승리 반복·삐침)은 고른 칸을 모두 남긴다. 한 번 재생은 렌더 홀드(앞 칸과 64px 썸네일 평균 차 0.8 미만)를 뺀다.
- 상모는 take 가 정면→왼쪽→뒤→오른쪽(달지 기준)으로 돌아 옛 시트(정면→오른쪽→뒤→왼쪽)와 반대라, 원반이 다 펼쳐진 둘째 바퀴를 45번에서 24번으로 거꾸로 담았다(45번 = 한 바퀴 앞 23번이라 반복 이음매가 한 칸 간격).
- 돌진은 몸에서 떨어진 작은 먼지 조각을 지운다. 왼쪽 돌진 take 는 왼쪽으로 돌진한 뒤 오른쪽으로 되돌아 돌진하므로 웅크림(10, 12)과 왼쪽 돌진(14-31)만 담았다(13번은 번짐).
- 점수 패배의 노란 놀람 표시는 몸에서 떨어져 있지만 표정의 일부라 남겼다.
- 색 보정 없음, 가장자리 11px 페더, 칸마다 2,000색 이상(전 칸 11,077색 이상).

| 시트 | 격자(칸) | 고른 원본 프레임 |
| --- | --- | --- |
| 정지 `idle_hf_v4_4x7` | 4x7 (28) | 0-54 step 2 |
| 공 받아치기 `hit_hf_v4_4x6` | 4x6 (23) | 타이밍을 맞춰 고른 23(홀드 유지): 팔 올리기 6-14 step 2, 머리 위에서 버티기 22-30 step 2, 빠른 내리치기·기합 31-32, 섬광 33-35(진행도 0.52~0.61), 불꽃 36-39, 제자리 40-46 step 2 |
| 돌진 오른쪽 `dash_right_hf_v4_3x6` | 3x6 (18) | 6-40 step 2 |
| 돌진 왼쪽 `dash_left_hf_v4_3x6` | 3x6 (18) | 10, 12, 14-31 중 홀드 뺀 18 |
| 회전 `turn_hf_v4_3x4` | 3x4 (12) | 0-13 중 홀드 뺀 12(세 바퀴 중 첫 바퀴, 뜀 포함) |
| 스턴 `stun_hf_v4_4x7` | 4x7 (28) | 0-54 step 2 |
| 상모 `whip_hf_v4_3x4` | 3x4 (12) | 45→24 중 홀드 뺀 12 |
| 점수 승리 `victory_hf_v4_4x6` | 4x6 (23) | 1-55 step 2 중 홀드 뺀 23, V 자세로 끝 |
| 승리 반복 `victory_loop_hf_v4_4x7` | 4x7 (28) | 0-54 step 2 |
| 점수 패배 `defeat_hf_v4_3x4` | 3x4 (12) | 1-55 step 2 중 홀드 뺀 12, 선 채로 끝 |
| 판 패배 주저앉기 `defeat_slump_hf_v4_3x5` | 3x5 (13) | 1-55 step 2 중 홀드 뺀 13, 무릎 꿇고 울기 |
| 삐침 반복 `defeat_loop_hf_v4_4x7` | 4x7 (28) | 0-54 step 2 |
| 이어하기 포털 `victory_portal_hf_v4_4x2` | 4x2 (288x384) | 승리 반복 8칸 |

공 받아치기 시트는 4x6(1280x1920) 비정사각이라 `boss_attack_sheet` 공용 공 접촉 시계(8단계 × 0.075초)가 그대로다.

## 런타임

- `battle_boss_sprite_paths.gd`: 달지 머리 주석과 `DALJI_*` 13줄(달리기 2줄·팽이 1줄은 v2 그대로).
- `stage1_dalji_highframe_renderer.gd`: 머리 주석, 매니페스트 주석, `MOTION_GRIDS` 11줄(승리 반복 격자는 그대로). 반복 주기(55/24초)·우선순위·결과 계약·발선(옛 시각 중심 아래 70px)·그리기는 그대로.
- 테스트: `battle_resources_boss_victory_result_specs_smoke.gd`, `defeat_continue_scene_render_capture_smoke.gd` 의 포털 경로 1줄씩.
- 대체된 HF-D2 v2 시트 13장과 `.import` 13개를 지웠다. 새 v4 시트 13장은 v2 와 같은 `[params]`(BPTC, 밉맵 없음)로 임포트했다.
- VRAM: 활성 달지 시트 16장 39,284,736 텍셀, BPTC 37.5MiB(HF-D2 38.1MiB).

## 비교 보드와 영상

- `dalji_hf4_identity_board_v1.png`: 달리기(기준) 칸 옆에 모션마다 대표 1칸, 새 HF-D4 | HF-D3 | 지금 HF-D2, 1920x1080 게임 배율. 이번 판의 요점(모든 모션이 달리기와 같은 얼굴·모자·꽃·옷·비율)을 한눈에 본다.
- `dalji_hf4_acceptance_board_old_new_hf3_hf2.png`: 자세 15종, 옛 9/27 | 새 HF-D4 | HF-D3 | 지금 HF-D2, 같은 생산 소유자·같은 순간의 실창 크롭.
- 60fps 비교 영상(저장소 밖): `D:/tmp/boss_highframe_20260927/dalji/dalji_hf4_canon_vs_old_vs_hf3_vs_hf2_60fps.mp4`, 1680x720, 32.2초. 옛 9/27 은 옛 코드의 시계·96x112 상자, 고프레임 셋은 렌더러 시계·발 앵커, 실제 1층 바닥.

## 검증 (격리 트리, 표준 래퍼, `-GodotExe` 콘솔 exe, BelowNormal)

| 항목 | 마지막 줄 |
| --- | --- |
| 원본 프레임 잘림 검사 `tools/sprite_sheet_edge_cuts.py native 768` (포장한 take 12개와 스턴 출발용 어지러움 take) | 모두 ok(첫 돌진 오른쪽만 CUT → 다시 만듦) |
| 임포트 패스(격리 트리 전용, 에디터 없음) | `IMPORT exit=0`, 로그 오류·경고 0, 새 시트 13장 BPTC |
| `run_warning_scan.ps1 -Paths` 바꾼 .gd 4개 | `Godot warning scan passed with no GDScript warnings.` (4/4) |
| `run_smoke_tests.ps1` 집중 26개 | `Smoke summary: PASS=26 FAIL=0 TOTAL=26` |
| `run_headless_load_check.ps1` | `Godot headless load check passed.` |
| `git diff --check c2d07468e 28bca5131` | 출력 없음 |
| F5 1층 실진입 Vulkan 1920x1080 캡처 19장 | `QA_DALJI_HF4 ok`, `SCRATCH_EXIT code=0 serious=0` |
| 반증 33개(제자리 변형, 스모크, 원본 복원 뒤 HEAD 대조) | `COUNTERPROOFS variants=33 red=33 all_red=True` |

- 집중 스모크: `stage1_dalji_highframe_sprite`, `stage1_dalji_result_sprite`, `victory_highlight_replay`, `battle_resources_boss_victory_result_specs`, `defeat_continue_scene_render_capture`, 역 레그 `stage1_gaksital_sprite`·`stage1_pododaejang_sprite`, `dalji_vision_chosik`, `stage1_actor_render_budget`, `stage1_spinning_top_render_budget`, `stage1_dalji_spinning_top_freeze`·`_payload_factory`·`_stagger`, `stage1_dalji_commando_hud_layout`, `active_item_holy_barrier_dalji_whip`, `stage1_result_texture_variant`, `stage1_variant_boss_routing`, `stage1_wide_boss_row`, `stage1_boss_stationary_motion`, `stage1_boss_card_reencounter_prewarm`, `battle_resources_transition_prewarm`, `battle_boot_resource_prewarm`, `battle_draw_actor_stage_context`, `boss_hit_flash_visual`, `boss_enraged_visual`, `export_preset_filters`. `stage1_pillar_scene_prewarm_smoke` 는 무한 반복으로 로그가 분당 1GB 넘게 자라는 기록이 있어 돌리지 않았다.
- 실창 캡처: 정지·달리기 좌우·방향 전환·공 받아치기·돌진 좌우·실제 상태 스턴·상모·팽이 3시점·점수 승리 반응/반복·점수 잃음·판 패배 3단계(전리품 실제 시작)·이어하기 실루엣. 14 시트가 모두 `CompressedTexture2D`(달리기·팽이 v2, 나머지 v4).
- 머리 위끝(매니페스트 알파 상자, 화면 y, 가운데 차선; 위쪽 점수판 테두리 아래 끝 약 115): 정지 113.8, 스턴 113.8, 공 받아치기 113.2, 승리 반복 113.2, 달리기 115.7, 삐침 126.4, 돌진 124.5/135.3. 상모 원판 103.7, 회전 뜀 107.5, 승리 뜀 108.8, 점수 잃음 노란 표시 98.7 은 가운데에 있을 때 잠깐 테두리 뒤로 들어간다(HF-D3 공 받아치기 끈 105.6, 상모 109.4).
- 반증 33개: HF-D3 의 30개(하이라이트 분기·임포트 로더 3·정사각 접촉 시트·스턴 우선·회전·달리기 시계·접촉 단계 안 시계·점수 패배 선 채로·그리기 중 로드·팽이 줄 4·변형 누수·키 정리·포털 2·상모 각도·격자 추론·발선·격자 되돌리기·지운 경로)를 v4 경로·격자로 옮기고, v3 로 되돌리는 3개(공 받아치기 격자·돌진 왼쪽 경로·회전 격자)를 더했다. 러너 `E:/claude_tmp/dalji_hf3/tools/run_counterproofs_hf4.py`, 변형별 로그 `E:/claude_tmp/dalji_hf3/counterproofs_hf4/`(저장소 밖).

## 알려진 차이와 한계

1. 선 자세는 달리기 자세보다 꼿꼿해 정지 머리 위끝이 달리기보다 2px 높다(점수판 테두리와 거의 맞닿음). 상모 원판·회전 뜀·점수 잃음 노란 표시는 가운데에 있을 때 테두리 뒤로 잠깐 들어간다. 발선(옛 시각 중심 아래 70px)은 HF-D 그대로 두었다.
2. 공 받아치기에는 HF-D3 의 긴 상모 끈이 없다. 사용자가 짚은 팔(높이 올렸다 빠르게 내리치기)과 기합 표정을 앞세운 F 를 골랐다. 섬광 뒤 불꽃 끝 일부(칸 밖 픽셀 최대 2%)는 칸 가장자리에서 흐려지며 사라진다.
3. 왼쪽 달리기는 오른쪽 달리기의 칸별 거울(HF-D2 그대로)이라 무궁화가 머리 반대쪽에 보이지만, 왼쪽 돌진은 따로 그린 take 라 꽃이 머리 뒤로 가려진다(실제 방향과 맞음).
4. 상모 take 는 두 칸씩 같은 그림이 이어져(렌더 홀드) 한 바퀴가 12칸이다(15도/틱이면 약 2틱에 한 칸).
5. 점수 패배·주저앉기는 잔잔한 구간(입 모양만 바뀌는 칸)이 홀드로 빠져 12·13칸이다. 표정 변화보다 큰 동작(놀람·무릎 꿇기)에 시간이 간다.
6. 달리기(v15)·팽이(v2)와 팽이 채찍 끝 표는 HF-D2 그대로다. 둘째 팽이 준비 동작의 줄이 이마를 지나는 HF-D2 한계도 그대로다.

## 관제탑 인계

- 브랜치 `claude/dalji-highframe-canon-20261004`, 격리 트리 `E:/claude_tmp/bosspong_oktoseonja_highframe_b1bfd9a`, 기준 `c2d07468e`. 구현 커밋 `28bca5131`(48경로: 시트 13장 추가·HF-D2 시트 13장 삭제·`.import` 13개 v2→v4, 수정 7, 후보 폴더 2), 문서 `05ffe1145`·`112a61a3b`, 그 뒤 공 받아치기를 HF-D3 식으로 바꾼 커밋 `442f77ba4`(긴 끈 휘감기 C), 그 뒤 2차 피드백으로 팔과 기합을 앞세운 F 로 바꾼 커밋(이 문단을 고친 커밋)이 tip. HF-D3 커밋(`0a0e16dbe`, `cd6fce29b`)은 이 브랜치에 없다(기준에서 바로 v4).
- 본 트리 HEAD 는 그 뒤 `d1efc2a61` 까지 10칸(분노 틴트 보강, 벼리 실드·스턴·결과, 진입 로딩 예산, 초식 아이콘 등) 나갔고 이 배치 경로와 겹치지 않는다(바뀐 경로 교집합 0). 본 트리에 이 배치 경로의 미커밋 WIP 없음(`git --no-optional-locks status` 빈 출력). 새 달지 시트의 BPTC 크기는 HF-D2 보다 조금 작다(37.5 vs 38.1MiB).
- 바꾼 파일: 시트 13장+`.import` 13개 추가(LFS, BPTC, 밉맵 없음), HF-D2 시트 13장+`.import` 13개 삭제, `battle_boss_sprite_paths.gd`(주석+`DALJI_*` 13줄), `stage1_dalji_highframe_renderer.gd`(주석+`MOTION_GRIDS` 11줄), 스모크 2개(포털 경로 1줄씩), 포장 도구 v4, `docs/sprites/stage1_dalji.md`, HF-D2 README 머리 대체 알림, 이 폴더.
- 커밋하지 않은 것: `raw_native/`(MAX 원본), 출발 그림 원본(`E:/claude_tmp/dalji_hf3/uploads/`), 스크래치 도구·로그·캡처.
- 착지 뒤: 에디터가 열려 있으면 새 시트 13장 임포트가 필요하다(창 포커스 또는 WM_ACTIVATEAPP 넛지). 실행 중인 게임은 이미 올린 HF-D2 시트를 쓰므로 새 판을 보려면 새 플레이 세션이 필요하다.
