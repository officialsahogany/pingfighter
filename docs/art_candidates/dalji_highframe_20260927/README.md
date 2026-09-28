# 달지 고프레임 시트 (HF-D, 2026-09-27~28)

지시문: `docs/boss_highframe_claude_directive_2026_09_27.md` §0 공통 계약, §1 HF-D.
사용자 요청(2026-09-27): "달지 , 옥토선자 ,환묘연묘 이렇게 3명의 시트프레임을 고프레임으로 바꾸게 해보자".

> 시트 대체(HF-D2, 2026-09-28): 사용자가 칠한 치비보다 예전 도트풍을 더 좋아해서, 이 폴더의 칠한 치비 시트 16장(`*_hf_v1_*`)은 HF-D2 에서 지우고 도트 1안 시트(`*_hf_v2_*`)로 바꿨다. 렌더러 구조, 로더, 하이라이트 분기, 발 위치는 이 README 대로 남아 있다. 지금 시트의 제작·검증 기록은 `docs/art_candidates/dalji_highframe_pixel_20260928/README.md`.

## 게이트 A: 기준 자세 화풍

- 보드: `dalji_gate_a_style_board_v1.png`, 실창 `gate_a/dalji_gate_a_stage1_walk_1920x1080_vulkan.png`(F5 1층 실진입, 옛 v15 걷기와 두 안을 같은 발선·몸 높이로).
- 1안: 옛 도트 달지 그대로의 기준 자세(`gate_a/dalji_opt1_*`). 2안: `generate_pose` 화풍 변환 칠한 치비(`gate_a/dalji_opt2_*`).
- 사용자 답(2026-09-27): "2안(칠한 치비)으로 진행해 주세요. 게임 배율에서 색이 바래 보이지 않게 대비를 조금 올리고, 점수판 가림은 발을 내려 맞춰 주세요." 함정 두 가지도 함께 지시함.
  1. 승리 하이라이트가 `boss_walk_left/right_sheet` 를 공용 16칸·4열로 자르므로 달지 분기를 넣고 스모크로 봉인.
  2. 시트는 `load_imported_texture`, `battle_resources` 달지 스펙은 `_imported_texture_spec`(7f99f3f10 참고).
- 반영: 대비·채도 1.10(포장 도구 `GRADE`), 발을 옛 시각 중심 아래 70px(`FOOT_BELOW_CENTER`), 두 함정 모두 구현·봉인(아래 런타임·검증).
- 화풍 분리: 1층 변형 각시탈·포도대장은 도트 계열 그대로다.

## 제작

- AutoSprite 캐릭터 `cmuk3zwd70001banits6zvvmj`, 기준 자세 `cmuk3zwe70003banixz62qyk5`(2안 칠한 치비, 흰 불투명 바탕 업로드).
- 모션별 키 자세는 기준 자세에서 `generate_pose` 로 만들었다(`poses/`: 달리기·상모·팽이·승리·스턴 X자 눈·삐침). 스턴은 X자 눈 + 넋 나간 벌린 입(지시문 §0.5).
- 원본은 모두 native 재내보내기(512px, 전 프레임, 무압축 RGBA, 24fps)다. 32프레임 기본 내보내기(P 팔레트)는 쓰지 않았다. native 원본은 `raw_native/`(커밋 안 함).
- 포장: `godot/tools/prepare_stage1_dalji_highframe_sprites.py` → 320px 칸, 한 카메라·한 배율, 발 앵커 (160, 261.25), 렌더 홀드 제거(썸네일 MAD < 0.8), 몸에서 떨어진 먼지·꽃가루 덩어리 제거, 가장자리 18px 페더, 대비·채도 1.10, 칸마다 색 2000 이상 게이트. 결과 `dalji_highframe_runtime_manifest_v1.json`, 전 칸 contact 보드 `dalji_highframe_motion_contact_v1.png`.

| 역할 | AutoSprite 시트 | native 프레임 | 격자(칸) | 재생 |
| --- | --- | --- | --- | --- |
| 달리기 우 | `cmuk4eal6000aa5l5uofh6ox4` | 0, 3-37 | 6x6 (36) | 반복 38/24초 |
| 달리기 좌 | 오른쪽 칸별 거울 | 같음 | 6x6 (36) | 반복 38/24초 |
| 정지 | `cmuk4eazk000qa5l5qjnqwp01` | 0-24 중 12 | 3x4 (12) | 반복 27/24초 |
| 공 접촉 | `cmuk4eavs000ma5l5bo296pl8` | 30-40 중 9 | 4x3 (9) | 공용 8단계 × 0.075초 + 단계 안 시계 |
| 돌진 우 | `cmuk4eaql000ga5l515tv0j58` | 3-37 step 2 | 3x6 (18) | `boss_dash_progress` |
| 돌진 좌 | `cmuk4easa000ia5l5x9nivm4l` | 14-54 step 2 | 4x6 (21) | `boss_dash_progress` |
| 회전 | `cmuk4eaou000ea5l5b66wfobk` | 7, 8-50 step 2 | 4x6 (23) | 0.44초 한 번, 4px 도약 |
| 스턴 | `cmuk4eaxu000oa5l5xpv2ykg9` | 0, 3-26 | 5x5 (25) | 반복 27/24초, 채찍 후 경직은 8단계 진행도 |
| 상모 채찍 | `cmuk4ea7r0001a5l5ik3fzzgv` | 6-42 step 2 | 4x5 (19) | 스킬 각도 360도당 한 바퀴 |
| 팽이 채찍 | `cmuk4eab30003a5l5cjr7g83r` | 16-27, 29-47 step 2, 53 | 4x6 (23) | `stage1_spinning_top_whip_timer` 진행도(36틱) |
| 점수 승리 반응 | `cmuk4eamz000ca5l56y6k4q2w` | 13-34, 36, 40 | 4x6 (24) | 1.44초 한 번 |
| 점수 승리 반복 | `cmuk4ead10006a5l5vvni91eu` | 0-44 step 2 | 4x6 (23) | 반복 46/24초 |
| 점수 패배 반응 | `cmuk4eau4000ka5l5lfwuw2i8` | 0-30 중 26 | 4x7 (26) | 1.44초 한 번, 선 채로 끝 |
| 판 패배 주저앉기 | 같은 take | 31-44, 46, 49 | 4x4 (16) | 1.80초 뒤 1.44초 한 번 |
| 판 패배 삐침 반복 | `cmuk4eahm0008a5l5ji7fx8bg` | 0-48 step 3 | 3x6 (17) | 반복 49/24초 |
| 이어하기 포털 | 승리 반복에서 8칸 | 0, 6, 12, 18, 24, 28, 34, 40 | 4x2 (288x384) | 이어하기 화면 4x2 자르기 |

## 런타임

- 새 `godot/scripts/stages/stage1/stage1_dalji_highframe_renderer.gd`: `MOTION_GRIDS`(칸 수는 매니페스트와 같음), 반복은 렌더러 시계, 한 번 재생은 진행도. 공유 카운터는 다른 보스 시계라 폴백 씨앗으로만 쓴다.
- 우선순위: 패배 > 승리 > 스턴(중앙 상태·라그나로크·감전·아이템) > 채찍 후 경직 > 돌진 > 팽이 > 상모 > 공 접촉 > 회전 > 달리기 > 정지.
- 회전: 0.08초 이상 반대로 움직이면 0.44초 한 바퀴. 스턴·결과·돌진·스킬·공 접촉 중에 바뀐 방향은 회전 없이 조용히 바꾼다.
- 그리기: `stage1_boss_actor_renderer.gd` 달지 분기가 이 렌더러에 위임한다. 320px 칸을 150x150 으로, 발은 옛 96x112 시각 중심 아래 70px. 그림자·EMP·홀로그램·스턴 별은 발 위 96x112 몸 사각을 따른다. 각시탈·포도대장 분기와 공용 상수는 그대로다.
- 로딩: 시트는 `ProjectResourceLoader.load_imported_texture`, `battle_resources` 달지 스펙 15줄과 결과 스펙 2줄은 `_imported_texture_spec`. 그리기는 캐시만 본다(로드 없음). 메뉴 대기 전환 프리웜 잡도 `prefer_imported`.
- 공 접촉 시계 부류: `boss_attack_sheet` = 4x3 (1280x960) 비정사각 → 공용 8단계 × 0.075초 유지.
- 승리 하이라이트: `victory_highlight_actor_resolver.gd` `_resolve_dalji` 가 달리기 키를 달지 6x6 격자·전투와 같은 발·상자로 자른다. 다른 자세는 실루엣.
- 이어하기: `boss_victory_sheet` = 포털 4x2(1152x768). 점수 결과·전리품 패배는 렌더러가 경로로 읽는 `boss_dalji_*` 새 키 시트를 쓴다. 이 키들은 보스 키 비우기 목록에 들어 있어 각시탈·포도대장 진입 때 남지 않는다.
- 팽이 채찍 선: `stage1_dalji_spinning_top_renderer.gd` 가 그려진 팽이 칸의 채찍 끝(`PAENGI_STICK_TIP_POINTS`, 23칸)에서 선을 뺀다. 팽이 발사(`STRIKE_FRAME_RATIO` 0.25)는 23칸 중 5칸째, 채찍 딱 소리 칸(native 22)은 6칸째라 한 칸 안이다.

## 검증

(아래 관제탑 인계 절에 명령과 마지막 줄을 모았다.)

## 관제탑 인계

- 브랜치: `claude/dalji-highframe-20260927` (격리 트리 `E:/claude_tmp/bosspong_dalji_highframe_b1bfd9a`). 기준선 `aecf3d686`(b1bfd9a69 이후, 3dd960b15·7f99f3f10 포함). 구현 커밋 `aac1f8c3f`, 이 README·수락 보드 커밋이 tip(SHA 는 READY 줄).
- 본 트리 HEAD 는 그 뒤 `266023d56`(연묘 비전 음향, 9파일)로 한 칸 나갔다. 겹치는 파일 없음.
- 바꾼 파일
  - 새 파일: `stage1_dalji_highframe_renderer.gd`(+`.uid`), `tests/stage1_dalji_highframe_sprite_smoke.gd`(+`.uid`), `tools/prepare_stage1_dalji_highframe_sprites.py`, 시트 16장과 `.import` 16개, 이 폴더.
  - `battle_boss_sprite_paths.gd`: `DALJI_*` 블록만 교체(새 상수 `DASH_LEFT`·`TURN`·`VICTORY_REACTION`·`VICTORY_LOOP`·`DEFEAT_SLUMP`·`DEFEAT_LOOP`).
  - `battle_resources.gd`: 달지 별칭 상수 6줄, 결과 스펙 달지 2줄(imported), 달지 전투 스펙 함수, 그리고 공용 `_clear_boss_textures` 키 목록에 `boss_dalji_*` 6키 추가(이유: 각시탈·포도대장 진입 때 달지 전용 시트가 캐시에 남지 않게. 스모크 변형 전환 레그로 봉인).
  - `stage1_boss_actor_renderer.gd`: 달지 전용 상수·`_select_dalji_sheet` 를 고프레임 위임으로, `draw` 에 발 기준 `sprite_rect`·몸 사각·스턴 별 위치(`_draw_boss_stun_stars` 에 기본값 있는 인자 하나 추가). 각시탈·포도대장 경로 무변경.
  - `stage1_dalji_spinning_top_renderer.gd`: 옛 팽이 채찍 끝 표 삭제, `_get_whip_start` 팽이 분기 한 줄.
  - 공용 `victory_highlight_actor_resolver.gd`(사용자 지시): preload 2줄, 1층 분기 2줄, `_resolve_dalji`.
  - 테스트: 공용 `victory_highlight_replay_smoke.gd`(달지 레그 추가, 공용 계약 레그 픽스처는 각시탈 변형으로 고정), `stage1_dalji_result_sprite_smoke.gd`(달지 부분만), `battle_resources_boss_victory_result_specs_smoke.gd`(`1:` 줄), `defeat_continue_scene_render_capture_smoke.gd`(달지 포털 경로 1줄).
  - 문서: `docs/sprites/stage1_dalji.md`.
- 본 트리 WIP 에서 가져온 파일: 없음. 같은 파일에 본 트리 WIP 가 있는 곳(헝크 겹침 없음 확인, 3-way 가능): `battle_boss_sprite_paths.gd`(2~3층 줄), `battle_resources.gd`(655·718·1266·1272·1424행 부근 등, 달지 헝크와 떨어져 있음), `stage1_dalji_spinning_top_renderer.gd`(`draw` 88~104행, 달지 헝크는 상수·`_get_whip_start`), `battle_resources_boss_victory_result_specs_smoke.gd`(`3:` 줄), `stage1_dalji_result_sprite_smoke.gd`(스매셔 문구 4줄).
- 공유 파일 소유 준수: `boss_actor_animation_state.gd`·`battle_update_effects_sprite_context_builder.gd` 수정 없음.
- 크레딧: 94 사용(상한 150). 게이트 A 두 안, 모션 키 자세, 13 take, 옆 리본 공 접촉 재생성 1회(몸을 가로지르는 딱딱한 막대가 나와 버림, 5).
- 게이트 결정: 게이트 A 2안(칠한 치비), 대비 조금 올림, 점수판 가림은 발 내림, 함정 2개 처리. 사용자 원문은 게이트 A 절.
- 검증 명령과 마지막 줄(격리 트리, 표준 래퍼, `-GodotExe` 콘솔 exe, BelowNormal)
  - 임포트 패스(격리 트리 전용 스크립트, 에디터 없음): `IMPORT_PASS exit=0 errors=0 seconds=150`.
  - `run_warning_scan.ps1 -Paths` 바꾼 .gd 11개: `Godot warning scan passed with no GDScript warnings.`
  - `run_smoke_tests.ps1` 집중 5개(새 고프레임·달지 결과·승리 하이라이트·결과 스펙·이어하기 캡처): `Smoke summary: PASS=5 FAIL=0 TOTAL=5` / `All Godot smoke tests passed.` 봉인 강화 뒤 고프레임 스모크 재실행 `PASS=1 FAIL=0`.
  - 영향 스모크 31개(각시탈·포도대장·산적 역 레그, 프리웜·전환·부트, 컨텍스트, 스킬 상태, 변형 전환 등): `PASS=26 FAIL=5`. 실패 5개 판정은 아래 표.
  - `run_headless_load_check.ps1`: `Godot headless load check passed.`
  - `git diff --cached --check`: 깨끗.
  - Vulkan 1920x1080 F5 1층 실진입 캡처(`D:/tmp/boss_highframe_20260927/dalji/tools/dalji_hf_vulkan_qa.gd`): `dalji_hf_vulkan_qa: ok`, `SCRATCH_EXIT code=0 serious=0`. 캡처 19장은 `D:/tmp/boss_highframe_20260927/dalji/captures/`, 수락 보드 `dalji_highframe_vulkan_board_v1.png`.
  - 비교 영상: `D:/tmp/boss_highframe_20260927/dalji/dalji_hf_vs_old_60fps.mp4`(1280x720, 60fps, 1956프레임, 32.6초, 옛 시트는 HEAD 시계·그리기 상자, 새 시트는 렌더러 시계·발 앵커, 1920x1080 게임 배율, 실배경 크롭).

| 영향 스모크 실패 | 판정 | 근거 |
| --- | --- | --- |
| `battle_pso_prewarmer_smoke` | HEAD RED 선재 | 부모 `aecf3d686` 블롭으로 되돌린 기준선에서 같은 줄 실패(런타임 퍽 활성 FX 호스트 Nil, 셰이더 PSO 커버리지) |
| `viper_emp_strike_port_smoke` | HEAD RED 선재 | 기준선 같은 줄(`four_poisons detail should explain clone replication reward limits`) |
| `stage_actor_transient_cleanup_smoke` | HEAD RED 선재 | 기준선 같은 줄(8층 액터 렌더러 정리) |
| `battle_fx_map_boundary_smoke` | HEAD RED 선재 | 기준선 같은 11줄(전기·화염병·비·거미줄·보급·워프·운석·EMP 지도 경계) |
| `stage1_pillar_scene_prewarm_smoke` | HEAD RED 선재 | `stage1_pillar_hud_scene_drawer.gd:164` 가 스모크의 `FakeModule` 에 없는 `prewarm_assets_step` 을 불러 `stage1_pillar_scene_drawer.prewarm_assets` 의 while 루프가 끝나지 않는다. 첫 실행은 420초 기한 초과, 1500초 기한 재실행은 약 4분 만에 로그가 1GB 를 넘어(같은 스크립트 오류 반복) 직접 멈췄다. 세 파일 모두 HF-D 가 건드리지 않았다(`aecf3d686` 과 같음). 관제탑이 돌릴 때 로그 폭주 주의 |

- 반증: 규칙을 하나씩 깨뜨린 변형 21개, 전부 RED(21/21). 방법은 구현 커밋 뒤 격리 트리에서 커밋된 파일에 임시 패치 → 봉인 스모크(표준 래퍼) → 커밋 블롭 복원 → `git diff --quiet HEAD` 확인이다(`D:/tmp/boss_highframe_20260927/dalji/tools/run_counterproofs.py`, 로그 `counterproofs/`). 첫 CP01 은 두 줄을 지워 빈 `if` 파스 오류로 RED 가 나서(공허 RED) `pass` 변형으로 다시 돌렸다. 나머지 20개도 파스 오류 없음을 확인했다.

| 변형 | 깨뜨린 규칙 | RED 스모크 | 첫 실패 문장 |
| --- | --- | --- | --- |
| CP01 | 승리 하이라이트 달지 분기 제거(공용 16칸·4열 자르기) | 하이라이트 | Dalji run must slice her declared 6x6 grid, got (48, 48, 24, 24) |
| CP02 | 하이라이트 상자를 공용 160 상자로 | 하이라이트 | Dalji replay must use her battle box and feet anchor |
| CP03 | 달지 걷기 스펙을 `_texture_spec`(원본 PNG) | 고프레임 | Dalji spec should read the imported VRAM-compressed sheet |
| CP04 | 이어하기 포털 스펙을 원본 PNG | 고프레임 | Dalji spec ["boss_victory_sheet"] should read the imported sheet |
| CP05 | 렌더러 프리웜 `load_texture` | 고프레임 | walk_right should hold the imported sheet, not ImageTexture |
| CP06 | 공 접촉 키에 정사각 시트(공 접촉 시계 부류) | 고프레임 | should keep the shared 8-step contact clock / 0.075 s / non-square |
| CP07 | 돌진이 스턴을 이김(스턴 우선순위) | 고프레임 | status_boss_stun_active should win over dash and ball contact |
| CP08 | 회전 끔 | 고프레임 | a held leftward reversal should play the twirl |
| CP09 | 달리기를 공유 카운터로(시계) | 고프레임 | the run should follow the renderer clock |
| CP10 | 공 접촉 단계 안 시계 제거 | 고프레임 | cells should keep moving inside a 0.075 s contact step |
| CP11 | 점수 하나에도 주저앉기(결과 계약) | 고프레임 | a lost point should stay standing through the whole scoreboard |
| CP12 | 그리기 중 로드 | 고프레임 | a sheet that is not resident should not be drawn |
| CP13 | 팽이 채찍 선을 패들 중심에서 | 고프레임·결과 | the cord should leave the drawn switch tip |
| CP14 | 각시탈이 달지 경로로 샘 | 고프레임 | gaksital should keep its own sheet selection |
| CP15 | 보스 키 비우기 목록에서 달지 키 누락 | 고프레임 | a Gaksital stage entry should clear boss_dalji_dash_left_sheet |
| CP16 | 포털 경로를 승리 반응 4x6 시트로(포털) | 고프레임·결과·결과 스펙 | the continue portal should be 4x2 cells of 288x384 |
| CP17 | 채찍 끝 표 칸 어긋남 | 고프레임·결과 | the cord tip should follow the drawn paengi cell |
| CP18 | 상모를 공유 8단계로 | 고프레임 | half a sangmo turn should show the half-turn cell |
| CP19 | 달리기 격자 4x4 추정(격자) | 고프레임·하이라이트 | walk_right sheet should be its declared grid of 320 px cells |
| CP20 | 발선을 옛 중심(25px)으로(발선) | 고프레임·결과 | the feet should hang 70 px under the legacy visual centre |
| CP21 | 스턴 경로를 옛 8칸 시트로(경로) | 고프레임 | stun sheet should be its declared grid of 320 px cells |
- VRAM: 달지 전투·결과 시트 옛 10장 무손실 RGBA8 90.12MiB(2,362만 텍셀) → 새 16장 BPTC 34.14MiB(3,580만 텍셀). 같은 새 시트를 원본 PNG `ImageTexture` 로 풀면 136.58MiB 라 imported 경로가 필수다. 홍련 v3 28.1MB.
- 점수판 가림(1920x1080, 달지 중앙): 점수판 아래 테두리 y115. 머리 위끝 정지 117.6, 스턴 119.5(겹침 없음), 달리기 최고점 113.2(상투 끝 약 2px, 도약 정점 몇 칸), 회전 도약 109.4, 공 접촉 108.1, 승리 뜀 110.6~112.5, 상모 리본 96.8, 팽이 채찍 91.7(소품이 테두리 위로 올라가 점수판 뒤로 잠깐 들어감, 중앙에 있을 때만).
- 알려진 한계
  - 팽이 채찍 끝 좌표는 칸별 위상 추정(약 ±10px). 실플레이에서 선 시작점이 뜨면 `PAENGI_STICK_TIP_POINTS` 만 고친다.
  - 공 접촉은 9칸이다(take 30~40 에서 멈춤 칸을 뺀 것). 옆 리본 재생성 take 는 쓰지 않았다.
  - 돌진은 8틱 안팎(0.13초)이라 18~21칸 중 8칸 정도만 화면에 나온다(옛 4칸).
  - 상모 채찍은 스킬 각속도(15도/틱)에 맞춰 19칸을 한 바퀴로 돌려 0.4초에 한 번 돈다(옛 8칸과 같은 매핑).
  - 1층 변형 각시탈·포도대장은 도트 계열 그대로라 달지만 칠한 치비다(게이트 A 에서 고지).
  - 결과 화면(판 클리어) Live2D 달지는 범위 밖이라 옛 캐릭터 그대로다.
- 범위 밖 발견(E)
  - F5 피커는 1층 안에서 변형을 바꿀 때 보스 텍스처를 다시 읽지 않는다(게이트 A 캡처에서 포도대장 시트가 달지 격자로 그려진 원인. QA 는 부팅 전 달지 선택으로 우회).
  - 공용 `boss_actor_animation_state.gd` 의 `idle_frame` 은 `if idle_timer >= idle_speed` 블록 밖에서 매 update 마다 1씩 오른다(205~206행). 옛 달지 정지와 지금의 각시탈·포도대장 정지 칸이 매 틱 넘어간다. 달지 고프레임은 자체 시계라 영향이 없다. 이 파일은 수정 금지라 손대지 않았다.
