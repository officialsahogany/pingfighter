# 환묘 연묘 고프레임 후보 (HF-Y, 2026-09-27)

지시문: `docs/boss_highframe_claude_directive_2026_09_27.md` §0, §3. 사용자 요청(2026-09-27): "달지 , 옥토선자 ,환묘연묘 이렇게 3명의 시트프레임을 고프레임으로 바꾸게 해보자". 연묘 모션은 홍련 리메이크의 기준점("환묘연묘처럼 생동감있고 자연스럽게")이라 성격은 그대로 두고 프레임만 늘렸다.

## 한 일

- 채택된 8칸 시트 10장을 만든 AutoSprite 영상 11개(공 접촉은 두 take 합성)를 native RGBA 로 다시 받았다(0크레딧).
  - 채택 시트는 `removeBg ultra` 재내보내기의 native `6×i` 번 프레임과 모두 일치했다(128px 축소 비교 차 0.16~0.43). 기본 배경 제거판은 승리 부적 고리 뒤 어두운 불 원판, 눈물비 시전의 회색 구체, 공 접촉 v3 의 붉은 봉인 원판을 남겨 옛 시트와 달랐다(같은 비교 차 7~11). 그래서 모든 take 를 ultra 로 받았다.
- 새로 만든 것(크레딧 13)
  - 스턴 자세 "Dizzy X Stun" `cmujk5wuj000312iddzwr5yk8`(부록 A, X자 눈·벌린 입과 혀·늘어진 앞발) 3크레딧, 그 자세를 첫·끝으로 둔 turbo loop `raw_prompt` 5크레딧.
  - 정지 숨쉬기: 기준 걸음 자세를 첫·끝으로 둔 turbo loop `raw_prompt` 5크레딧. 멈추면 걷기 0번 칸에 서 있던 것을 대신한다.
- 포장 도구 `godot/tools/prepare_stage3_yeonmyo_highframe_sprites.py` 가 native 에서 칸을 골라 320px 칸 시트 13장과 이어하기 포털 1장을 만든다. 색 게이트(원본 RGBA, 고른 원본 프레임과 결과 칸마다 고유색 2,000 이상)를 통과해야 쓴다. 결과 칸 7,268~24,129색(옛 8칸 시트는 214색 P 흔적).
- 점수판 가림(지시문 §0.6): 1920x1080 실창에서 윗 점수판이 가운데 레인을 `boss_pos.y + 13` 까지 덮어 옛 8칸 배치도 걸음 도약마다 왕관이 5.7~7.1px, 공 접촉 정점에서는 24px 가렸다. 몸을 10px 낮춰(시각 중심 +31 → +41) 몸이 있는 모든 포즈가 점수판 아래에 오게 했다(홍련 +5, 거미각시 +17, 옥토선자 +18 전례). 승리·눈물비 부적 고리 끝만 2.4~5.4px 걸친다.
- 렌더러를 홍련 v3 방식(`MOTION_GRIDS` + 주기 시간·진행도)으로 다시 짰다. 연묘 고유 계약(시전 진행도, 상자 발사 순간, 공 접촉 정점 유지, 0.08초 방향 유지 뒤 회전, 0.12초 멈춤 해제)은 유지했다. 계약은 `docs/sprites/stage3_yeonmyo.md`.

## 칸 선택

| 모션 | 원본 take (ultra 재내보내기) | native 프레임 | 칸 | 뺀 것 |
| --- | --- | --- | --- | --- |
| 걷기 오른쪽 | walk_right `cmujkojdl000312k95gwlcxas` | 0, 2~23 (한 보폭, 24=0) | 23 | 1(첫 프레임 반복), 둘째 보폭(38~40 눈 감김) |
| 걷기 왼쪽 | walk_left `cmujkol4v000512k9fv7ief8f` | 25~48 (둘째 보폭, 48=24) | 24 | 첫 보폭(22~24 눈 감김) |
| 정지 | idle_breath_loop `cmujkudde0005nnn9lrpg63k1` | 0,4,6~12,14,15,18,21,24 (한 숨, 26=0) | 14 | 모델이 두세 번씩 반복한 프레임 |
| 눈물비 시전 | tearfall_cast `cmujkguaq000i8ew2qa33gxlr` | 0, 2~27, 29~42 | 41 | 1(반복), 28(회색 구체 자국). 22~24 짧은 깜빡임은 남김(빼면 도는 부적 고리가 건너뜀) |
| 저주 상자 | curse_chest_throw `cmujkojbk000112k9h8nahrkv` | 준비 0,5~15,17~20 / 던지기 21~31 / 빈 손 32~42 격 | 16+11+6 | 1~4·16(반복) |
| 공 접촉 | seal_burst v2 `cmujkojbq0005lihqymiamjaq` + talisman_ring v3 `cmujkonul0007lihqgv2bkd3u` | v2 0,5,8,10~23 / v2 24(정점) / v3 18~42 셋째마다 | 17+1+9 | v2 25~38(거대 발바닥이 카메라 아래로 잘림) |
| 돌진 오른쪽 | dash_right `cmujkovop000g12k9p5ur5yoj` | 5, 7~16, 18~31 | 25 | 앞뒤 정지, 17(반복) |
| 돌진 왼쪽 | dash_left `cmujkowkp000k8zw37skf2hbq` | 4, 6~16, 18~32 | 27 | 앞뒤 정지, 17(반복) |
| 회전 | turn `cmujkoz7h000o8zw3jws3vba4` | 0,2,4, 9~41 한 장 걸러 | 20 | 6~8(눈 감김) |
| 스턴 | stun_x_loop `cmujkujmu0007nnn9rrgbgpis` | 3~51 (좌우 두 번 휘청, 52=0) | 47 | 0~2·52~55(첫·끝 자세로 수렴하는 멈춤), 9·21(반복) |
| 점수 땀 | victory `cmujkpa0100178zw3eognou94` | 0, 2~48 | 48 | 1(반복) |
| 점수 잃음 | defeat `cmujkoxix000m8zw3yq5w4ijq` | 0, 2~21 (선 채로 부적이 떨어짐) | 21 | 1(반복) |
| 판 짐 주저앉기 | defeat (같은 take) | 22~36, 39 | 16 | 37·38·40~48(거의 같은 앉은 칸) |
| 이어하기 포털 | victory | 20,23,…,41 (4x2, 384px) | 8 | |

## 알려진 한계

- 공 접촉의 거대 발바닥은 정점(4단계) 뒤 한 번에 사라진다(채택된 8칸과 같음). v2 take 가 발바닥을 카메라 아래로 밀어 25~38 이 잘려 있어서다. 이음이 거슬리면 새 take(5크레딧)로 바꾼다.
- 저주 상자: 스프라이트 속 상자가 0.4~0.5초에 오른쪽으로 날아 나간 뒤 0.5초에 게임 투사체가 발 위치에서 출발한다(채택된 8칸과 같은 연출). 준비 동안 게임이 따로 그리는 상자 기호도 그대로다.
- 승리 take 에는 이음매 없이 반복할 구간이 없다(가장 가까운 이음 차 4.5, 칸 사이 평균 0.9). 점수 결과는 점수판 1.75초 안에 끝나므로 take 전체를 1.47초에 한 번 재생하고 끝 칸을 유지한다. 반복 웃음이 필요하면 웃음 자세와 반복 take(8크레딧)를 새로 만든다.
- 판 짐 주저앉기 뒤에는 앉은 칸을 유지한다(끝 칸들은 거의 멈춘 수렴 구간이라 반복하면 까딱임만 생긴다).
- 스턴 자세는 기준 걸음 자세보다 몸이 약 5% 작게 잡혔다(자세 이미지 대조). 지시문대로 발선만 옮겼다.
- 화풍은 기존 연묘 캐릭터 그대로다(지시문 §3.2 화풍 게이트 없음, 사용자 기준점 모션). `docs/art/art_direction.md` 의 수채 핸드페인티드 전환을 한 것이 아니므로 화풍 통일 완료로 보지 않는다.

## 관제탑 인계

- 브랜치 `claude/yeonmyo-highframe-20260927`, 트리 `E:/claude_tmp/bosspong_yeonmyo_highframe_b1bfd9a`, 기준 `b1bfd9a69`(세 배치 공통). tip SHA 는 보고 마지막 줄 `HF-Y READY <SHA>`.
- 게이트: HF-Y 는 화풍 게이트가 없다(지시문 §3.2). 스턴 눈은 X자(홍련 채택안).
- 크레딧: 13(자세 3 + turbo 반복 2개 10). 재내보내기 24회(기본 배경 제거 11 + ultra 13)는 0크레딧. 상한 50.
- 수락 보드: `yeonmyo_highframe_vulkan_board_v1.png`(1920x1080 Vulkan F5 실진입 캡처 20장, 게임 배율 크롭). 60fps 비교 영상(옛 8칸 대 새 칸, 같은 발 앵커): `D:/tmp/boss_highframe_20260927/yeonmyo/yeonmyo_8cell_vs_highframe_60fps.mp4`(커밋 안 함).

### 검증 (최종 코드 기준)

| 게이트 | 명령 | 마지막 줄 |
| --- | --- | --- |
| 격리 트리 준비 | 지시문 §0.3 준비 스크립트 + 임포트 패스 | `SETUP_OK` |
| 시트 도구 | `py -3 -B godot/tools/prepare_stage3_yeonmyo_highframe_sprites.py` | `YEONMYO_HIGHFRAME_SHEETS_OK v1 cells=366 texels=38604800` |
| 경고 스캔 | `godot/tools/run_warning_scan.ps1 -Paths`(바꾼 `.gd` 9개) | `Godot warning scan passed with no GDScript warnings.` 종료 0 |
| 스모크 | `godot/tools/run_smoke_tests.ps1 -Tests`(아래 22개) | `Smoke summary: PASS=22 FAIL=0 TOTAL=22`, `All Godot smoke tests passed.` 종료 0 |
| 반증 | 스크래치 변형 소스 러너(렌더러·경로·시트 발선 변형 36개) | `COUNTERPROOF baseline_green=true red=36/36 declared=36` |
| 헤드리스 로드 | `godot/tools/run_headless_load_check.ps1` | `Godot headless load check passed.` 종료 0 |
| Vulkan 실창 | 1920x1080 F5 3층 실진입, 전환 텍스처 프리웜 뒤 캡처 45장 | `yeonmyo_highframe_vulkan_qa: ok`, 심각 오류 0 |

- 스모크 22개: `stage3_yeonmyo_highframe_sprite_smoke`, `stage3_tearfall_cast_sprite_smoke`, `stage3_curse_chest_throw_sprite_smoke`, `battle_resources_boss_victory_result_specs_smoke`, `stage3_map_port_smoke`, `stage3_shared_render_quality_lod_smoke`, `boss_hit_flash_visual_smoke`, `active_item_boss_skill_cooldown_pause_smoke`, `playfield_draw_transform_retention_pixel_smoke`, `battle_resources_transition_prewarm_smoke`, `battle_boot_resource_prewarm_smoke`, `effects_sprite_context_builder_smoke`, `defeat_continue_visual_projection_smoke`, `defeat_continue_scene_render_capture_smoke`, `stage3_alice_boss_port_smoke`, `stage3_teddy_bear_boss_port_smoke`, `stage3_variant_boss_renderer_transform_smoke`, `stage_actor_renderer_arity_cache_smoke`, `commando_firearm_cross_stage_draw_smoke`, `full_bleed_cover_band_smoke`, `stage5_hongryun_visual_shell_smoke`, `stage3_psychoball_parity_smoke`.
- 반증 36개(모두 RED, 기준 GREEN): 격자 불일치, 걷기 8칸, 걷기 시계 미초기화, 정지=걷기 0번 칸, 스턴 자세 없음, 스턴이 돌진 아래, 아이템 스턴 무시, 스턴 시계 정지, 공 접촉 정점 없음, 게시 진행도 무시, 단계 번호만, 상자 이른 발사, 상자 선형, 시전 격자 어긋남, 돌진 4단계, 왼쪽 돌진에 오른쪽 시트, 점수 잃을 때 주저앉기, 승리가 패배 위, 렌더러 결과 시계 없음, 결과 시계 미초기화, 회전 끔, 회전 길이 어긋남, 발 앵커 어긋남, 배율 어긋남, 프리웜 한 단계, 왕관이 점수판 아래(+31 복귀), 잔상 미보정, 바쁜 동안 늦은 회전 대기, 바쁜 동안 회전 유지, 정사각 공격 시트, 승리 키가 포털 아님, 걷기 키가 8칸, 패배 키가 옛 시트, 스턴·상자·시전 발선 미보정 3개.
- 깨끗한 체크아웃: 격리 트리는 `b1bfd9a69` 체크아웃에 이 배치 파일만 더한 것이고 옛 8칸 시트가 한 장도 없다. 그 트리에서 헤드리스 로드·스모크·Vulkan 실진입이 모두 통과했다. 스모크 깨끗한 체크아웃 레그는 렌더러 13키와 공유 5키가 고프레임 v1 경로(`_8f_` 금지)이고 파일·`.import` 가 있으며 실제로 로드되는지 본다. 옛 8칸 시트를 가리키던 반쪽 착지 결함은 사라졌다.
- VRAM(3층 보스 스프라이트): 새 전투 시트 13장 38.6MB + 이어하기 포털 1.2MB = 39.8MB(BPTC, 텍셀당 1바이트, 공유 키는 같은 경로라 같은 자원을 다시 쓴다). 기준선은 옛 8칸 10장 83.9MB(무손실 RGBA, 본 트리 미추적) + 공유 키가 따로 올리던 옛 `menhera_boss_*` 5장 84.5MB(무손실)였다.

### E(범위 밖·기준선)

- `stage_actor_transient_cleanup_smoke` 는 기준선부터 실패한다. `godot/scripts/core/battle_playfield_effects_drawer.gd:963` 비활성 정리 루프가 `[1, 2, 3, 4, 5, 6, 7]` 이라 Stage 8 을 돌지 않는다. 드로어와 테스트는 `b1bfd9a69` 과 같다.
- 공유 스턴 별(`godot/scripts/status/status_effect_overlay_renderer.gd:118-121`, 중심 `boss_pos.y + 판 높이/2 - 22`, 3층은 약 `boss_pos.y - 2`)은 3층 점수판 뒤에 대부분 가린다. 옛 배치도 같았다. 3층 변형 보스(옥토선자) 공용 경로라 이 배치에서 옮기지 않았다. 그리는 쪽에 `stun_center_y_offset`·`extra_y_offset` 옵션이 있다.
- F5 디버그 선택기로 3층에 바로 들어가면 전투 리소스 캐시에 앞 스테이지 시트가 남는다. QA 는 실제 전환 경로(`prewarm_transition_textures_step`)를 돌린 뒤 찍었고, 1층→3층 전환 교체는 새 스모크 레그가 봉인한다.
- `godot/tests/stage3_yeonmyo_stationary_cast_smoke.gd`(본 트리 미추적)는 보스 AI 문맥 스모크(다른 레인 WIP 의존)라 돌리지 않았다.

### 바꾼 파일

- 새 시트 14장과 `.import`(BPTC, 밉맵 없음): `godot/assets/sprites/stage3/yeonmyo/stage3_yeonmyo_*_highframe_v1_*.png`
- 렌더러 전체 교체: `godot/scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd`
- 새 도구 `godot/tools/prepare_stage3_yeonmyo_highframe_sprites.py`, 새 스모크 `godot/tests/stage3_yeonmyo_highframe_sprite_smoke.gd`(+`.uid`)
- 새 문서 `docs/sprites/stage3_yeonmyo.md`, 이 폴더(README, 기록부 v1, 전 칸 보드, 스턴 자세, 수락 보드)
- 공유 파일 헝크(HEAD 블롭 + HF-Y 헝크만)
  - `godot/scripts/resources/battle_boss_sprite_paths.gd`: `STAGE3_MENHERA_*` 5줄과 그 위 주석 5줄. 본 트리 WIP 의 같은 자리(8칸 시트를 가리키던 2줄 주석 + 5줄)는 이 헝크로 대체된다.
  - `godot/tests/battle_resources_boss_victory_result_specs_smoke.gd`: `3:` 줄 하나(본 트리 WIP 의 8칸 승리 경로를 대체).
  - `godot/tests/stage3_map_port_smoke.gd`: `walk_frame_count` 기대값 한 줄(8 → 23). 본 트리 WIP(컷인 레인 헝크)와 겹치지 않는다.
  - `docs/godot_module_ownership_ledger.md`: 연묘 렌더러 항목 한 개(5줄 → 9줄).
- 본 트리 미추적 파일에서 가져와 고친 것: `godot/tests/stage3_tearfall_cast_sprite_smoke.gd`, `stage3_curse_chest_throw_sprite_smoke.gd`, `stage3_tearfall_cast_visual_qa.gd`, `stage3_curse_chest_throw_visual_qa.gd`(+`.uid` 는 본 트리 것 그대로). HEAD 코드만으로 통과한다.
- 커밋하지 않은 것: `raw_native/`(ultra 재내보내기 26파일, 약 77MB), 옛 8칸 시트·옛 제작 기록부(본 트리 미추적, 이제 런타임이 가리키지 않음), 스크래치(`D:/tmp/boss_highframe_20260927/yeonmyo/`).
- 착지 뒤 본 트리에서 지워도 되는 것(관제탑 판단): `godot/assets/sprites/stage3/yeonmyo/stage3_yeonmyo_*_8f_*`(10장+`.import`), `stage3_yeonmyo_production_manifest.json`.
