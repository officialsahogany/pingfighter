# 옥토선자 고프레임 (HF-O, 2026-09-27)

지시문: `docs/boss_highframe_claude_directive_2026_09_27.md` §0·§2 (관제탑 발행 `b1bfd9a69`).

- 사용자 요청(9/27): "달지 , 옥토선자 ,환묘연묘 이렇게 3명의 시트프레임을 고프레임으로 바꾸게 해보자".
- 사용자 결정(9/27, 포웅귀 기준 자세 선택 때): "옥토선자도 같은 칠한 치비로 바꿀 예정이니 지금 옥토선자 시트는 커밋 보류."
- 격리 트리 `E:/claude_tmp/bosspong_oktoseonja_highframe_b1bfd9a`, 브랜치 `claude/oktoseonja-highframe-20260927`(기준 `b1bfd9a69`).

## 게이트 A: 칠한 치비 기준 자세

부록 B(포웅귀 2안 "Front Step Painted")의 화풍 변환을 옥토선자에 적용했다. 크레딧 9(게이트 상한 15).

1. 화풍 변환: 현 도트풍 캐릭터 `cmuigls4p0005pdhe5pv30n0n` 에 `generate_pose` "Painted Chibi Repaint" `cmujk5t3s000cy27t47wtm5yc`(3). 결과 `oktoseonja_painted_repaint_v1.png`.
   정체성: 흰 토끼 얼굴과 진홍 눈, 분홍 안감 긴 귀, 산호·진주 관과 비취, 민트 저고리, 물결·산호 무늬 남색 치마, 빨간 고름, 나막신, 오른손(보는 쪽 왼쪽) 둥근 청동 달거울.
2. 테두리와 이어진 크림 배경만 투명하게 키잉했다(외곽선 기울기를 벽으로 써서 흰 털 안쪽 구멍 0, 가장자리는 종이색을 빼고 부드럽게). 1024 캔버스에 키 64% 로 놓았다.
   - 투명 PNG 로 올린 캐릭터 `cmujkdiv4000ex247kb1d12dp` 는 base 는 투명 그대로였지만, 거기서 만든 자세 `cmujkefnb000zozqjw6cs4t1a` 가 불투명 **검정 배경**으로 나왔다(3, 폐기). 남색 치마·밑창이 배경과 섞여 모션 배경 제거가 불안정해질 위험이 있다.
   - 같은 컷아웃을 흰 바탕에 합성해 올린 캐릭터 **`cmujkgc8500068ew26zkc0mh3`**("Oktoseonja Painted Chibi v2 White", `oktoseonja_painted_identity_upload_v1.png`).
3. 새 캐릭터의 정면 한발 기준 자세 **"Front Step Painted" `cmujkh0200013ozqjbcbi5dkc`**(3, 흰 배경). 원본 `oktoseonja_front_step_painted_v1.png`, 키잉본 `oktoseonja_front_step_painted_keyed_v1.png`. 보는 쪽 오른발을 든 걸음, 거울은 보는 쪽 왼손.
4. 보드 `oktoseonja_painted_gate_a_board_v1.png`
   - 윗줄: F5 3층 옥토선자 실진입, Vulkan 1920x1080. 현 v3 도트 고프레임 정지 칸, 같은 렌더러 자리에 넣은 칠한 후보(키 96 게임px, 발선 칸 333 로 맞춤), v3 걷기 도약 정점 칸. 1배와 2배.
   - 셋째 줄: 포웅귀 2안(자기 3층 실전 보드 1배·2배)과 칠한 원화. 화풍 일치 확인용.
   - 넷째 줄: 사용자 본 트리 WIP 3층 돌바닥 조각(포웅귀 보드 캡처) 위에 두 그림을 같은 화면 배율로 얹은 **합성**. 이 브랜치(HEAD 기준)의 3층 바닥은 절차 체커라, 실제로 플레이하는 어두운 바닥에서의 대비는 이 합성으로 본다.
5. 점수판(이 브랜치의 금테 숫자판) 아래 가장자리는 화면 y115, 보스 y+16.4 게임px 이다. 귀 끝은 v3 정지 y116, 칠한 후보 y117.5 로 1~2px 아래이고, 현 v3 걷기 도약 정점은 y110 으로 약 5px 가려진다(9/26 의 +13 가정보다 점수판이 더 내려와 있다).

관찰:
- 게임 크기에서 칠한 쪽은 윤곽이 부드러워, 어두운 돌바닥 위에서 남색 치마가 바닥과 가까워지고 대비가 도트 v3 보다 약하다(포웅귀 2안과 같은 경향). 얼굴·귀·거울은 읽힌다.
- 현 v3 스턴은 찡그린 `>_<` 눈과 접힌 귀, 시트에 구워진 파란 전기 조각이라 9/27 스턴 규격(X자 눈·넋 나간 벌린 입)에 못 미친다. 어느 쪽을 골라도 스턴은 새로 만든다.
- 현 v3 패배는 14칸 안에서 주저앉는다. §0.6 결과 계약(점수 하나를 잃으면 선 채로, 판을 진 전리품 단계만 주저앉기)을 지키려면 v3 유지안도 결과 반응 손질이 필요하다.

사용자 선택(2026-09-28): 칠한 치비.

> 칠한 치비로 11모션 고프레임을 만들어 주세요. 어두운 돌바닥에서 남색 치마와 윤곽이 읽히도록 대비를 원화보다 조금 진하게 잡고, 새 걷기 발선은 점수판에 귀가 가리지 않게 맞춰 주세요. 추가: 시트는 ProjectResourceLoader.load_imported_texture 로 읽어 주세요(load_texture 는 개발 실행에서 원본 PNG 를 비압축으로 풀어 VRAM 이 4배, 홍련 실측 112.5MB, 수리 커밋 7f99f3f10 참고). 로드된 텍스처가 ImageTexture 가 아님을 스모크로 봉인해 주세요. 나머지는 지시문 그대로, 끝나면 HF-O READY <SHA>.

## 제작: v4 칠한 치비 고프레임

- 기준: 캐릭터 `cmujkgc8500068ew26zkc0mh3`, 정면 한발 자세 `cmujkh0200013ozqjbcbi5dkc`(게이트 A).
- 핵심 자세 3개(각 3크레딧): 스턴 X자 눈·혀 `cmuk3zd5u001kn6dc8fsi27pd`(부록 A 틀), 웃음 `cmuk3zdm5001on6dcga2be6yl`, 삐침 `cmuk3zei00003dhfbyv16gq9a`.
- take 14개를 turbo(각 5크레딧, 256px 25칸)로 만들고, 같은 take 를 MAX 원본(768px 56칸 24fps, 무료)으로 다시 내보내 그 프레임만 썼다. 첫 걷기 take 하나는 "토끼 폴짝" take 로 바꿔 쓰지 않았다(MAX 사본 `cmuk4emkw000grk9jil0wt4yv`).
- 모션마다 고른 구간의 서로 다른 native 프레임은 전부 넣었고, 다음만 뺐다.
  - 돌진 왼쪽 13~16(칸 가장자리에 잘림), 18~20(번짐 잔상)
  - 돌진 오른쪽 9·18·19(줄무늬 잔상)
  - 옥토비탄은 비취 폭발 최고점(native 38)에서 끝낸다. 마지막 칸 = 투사체가 생기는 순간.
- 시트 14장 361칸(모션 11종 + 승리 반복·패배 주저앉기·삐침 반복): 격자·native 프레임·시계는 `docs/sprites/stage3_oktoseonja.md` 표, take id 와 칸별 색 수는 `oktoseonja_highframe_runtime_manifest_v4.json`.
- 가독성 보정(사용자 9/28 요청): 768 원본 카메라에서 선명화(반경 3px, 0.65) → 대비 1.12 → 채도 1.15 → 남색 들어올림 0.16 → 부드러운 먹선(4.5px, 0.62, RGB 26/22/34) 뒤 320 칸으로 줄인다. 전후 비교 `oktoseonja_grade_before_after_board_v1.png`.
- 색 게이트: 원본 프레임과 포장 칸 모두 2,000색 기준, 포장 칸 최소 11,775색.
- 걷기 발선: `GROUND_OFFSET_Y` 104(v3 94). 걷기 최고점 귀 끝이 게임 y 48.1(실캡처)로 점수판 띠(44) 아래다.
- 포장 도구 `godot/tools/prepare_stage3_oktoseonja_highframe_sprites.py`(입력 `raw_native/`, 커밋하지 않음). 마지막 줄 `OKTOSEONJA_HIGHFRAME_SHEETS_OK v4 cells=361 texels=38604800 ...`.
- 전 칸 contact 보드 `oktoseonja_highframe_motion_contact_v4.png`.

## 런타임 연결

계약 문서 `docs/sprites/stage3_oktoseonja.md`, 검증 보고 `docs/sprites/stage3_oktoseonja_application_report.md`.

- 렌더러 `stage3_oktoseonja_sprite_renderer.gd`: `ASSET_ROOT` v4_painted, `MOTION_GRIDS` 14개, 320 칸, 그리기 131, 발 앵커 (161.25, 272.5), `load_imported_texture` 로만 읽음.
- 우선순위: 패배 > 승리 > 스턴 > 돌진 > 옥토비탄 > 경화수월 > 공 접촉 > 회전 > 걷기 > 정지. 스턴 키 4종(아이템·상태·라그나로크 망치·감전).
- 결과 반응: 홍련 v3 계약. 점수를 따면 1.44초 폭발 뒤 웃음 반복, 잃으면 선 채로 끝나고, 판을 진 전리품 단계만 1.80초(`SCOREBOARD_TOTAL_DURATION + 0.05`) 뒤 주저앉아 삐친다. HEAD 에 `boss_result_elapsed` 가 없어 렌더러 자체 시계(결과가 바뀌면 0부터, 한 번에 0.1초 상한, 넋 스냅샷 그리기는 시계를 안 움직임)로 돈다.
- 기절 별: 상태 오버레이 오프셋 46 으로 정수리(점수판 띠 아래)에 둔다.
- F5 선택기 3층 분기: F5 는 입장 프리웜을 건너뛰어 옥토선자가 타원 폴백으로 그려졌다(수리 전 실측 120초 동안 `ready=false`). 본 트리 WIP 와 같은 3층 블록을 넣어 액터·기둥 배경·스킬 HUD 를 첫 3층 프레임 전에 프리웜한다(수리 뒤 1.35초 동기, 디버그 경로).

## 관제탑 인계

- 브랜치 `claude/oktoseonja-highframe-20260927`, 기준 `b1bfd9a69`, 격리 트리 `E:/claude_tmp/bosspong_oktoseonja_highframe_b1bfd9a`.
- 커밋: 게이트 A 후보 `abd0774cf`, 구현 커밋과 tip SHA 는 아래 "커밋 기록" 에 적는다(보고 마지막 줄 `HF-O READY <tip>`).
- 크레딧 88 = 게이트 A 9 + 핵심 자세 9 + turbo take 14개 70. MAX 재내보내기 14개는 무료.
- 게이트 결정: 칠한 치비(위 인용).

### 바꾼 파일

새 파일(본 트리 WIP 판을 가져와 v4 로 다시 씀)

| 파일 | 본 트리 WIP 와의 관계 |
| --- | --- |
| `godot/scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd` | v3 판을 대체(루트·격자·앵커·시계·결과 계약·스턴 키·임포트 로더) |
| `godot/scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd.uid` | 바이트 동일 |
| `godot/tests/stage3_oktoseonja_sprite_smoke.gd` | 다시 씀(361칸·결과·점수판·공 접촉 부류·ImageTexture 봉인·F5 레그) |
| `godot/tests/stage3_oktoseonja_sprite_smoke.gd.uid` | 바이트 동일 |
| `godot/tools/prepare_stage3_oktoseonja_highframe_sprites.py` | v4 로 다시 씀 |
| `godot/tools/stage3_oktoseonja_sprite_visual_qa.gd` (+`.uid` 바이트 동일) | 14모션으로 갱신 |
| `godot/tools/run_stage3_oktoseonja_sprite_visual_qa.ps1` | 바이트 동일 |
| `godot/assets/sprites/stage3/oktoseonja/v4_painted/` 14장 + `.import` | 새 폴더(홍련 v3 `[params]`, BPTC, 밉맵 끔) |
| `docs/sprites/stage3_oktoseonja.md`, `docs/sprites/stage3_oktoseonja_application_report.md` | v4 로 다시 씀 |
| 이 후보 폴더의 보드·매니페스트 | 새 파일 |

공유 파일 헝크(HEAD 블롭에 이 레인 줄만 얹음)

| 파일 | 헝크 | 본 트리 WIP |
| --- | --- | --- |
| `godot/scripts/stages/stage3/stage3_alice_boss_state.gd` | +71: 스프라이트 시계(걷기·정지·스턴 반복, 0.08초 유지 뒤 0.44초 회전, 방향, 경화수월 진행도), 라운드 정리 리셋, 그리기 문맥 키 | 바이트 동일 |
| `godot/scripts/characters/boss_actor_animation_state.gd` | +16: `boss_hit_progress`(마지막 단계 길이·개수로 0..1 연속) | 바이트 동일 |
| `godot/scripts/stages/stage3/stage3_variant_boss_renderer.gd` | +13/-1: preload, 변수 2개, 프리웜 단계(포웅귀 사다리 뒤, 끝에서 `true`), alice 상태 오버레이 오프셋, `_draw_alice` 첫 두 줄 | 포웅귀 12줄 제외(본 트리에 남음) |
| `godot/scripts/core/stage_debug_picker.gd` | +8: F5 3층 프리웜 블록(소유 표 밖 공유 파일, 이유는 위 F5 항목) | 3층 블록만 동일, 나머지 WIP 헝크는 가져오지 않음 |
| `docs/godot_module_ownership_ledger.md` | +25: 제목 바로 아래 HF-O 절 하나 | 본 트리 HEAD 가 기준 뒤 바뀜, 맨 위 삽입 위치 병합 필요 |
| `docs/godot_port_architecture.md` | +14: 제목 바로 아래 HF-O 절 하나 | 같음 |

가져오지 않은 것: 포웅귀 전부, 경화수월 컷인 레인, 3층 바닥 레인, `oktoseonja/v1`, `oktoseonja/v3`(격리 트리에 게이트 보드용 참고본만 두고 커밋 안 함).

착지 주의

- 본 트리에 같은 경로의 미추적 WIP(렌더러·스모크·도구·문서 2개)가 있어 그대로 체크아웃하면 "untracked working tree files would be overwritten" 로 막힌다. 위 표대로 대체·동일 관계를 확인하고 옮긴다.
- 앨리스 상태·`boss_hit_progress` 는 본 트리 WIP 와 바이트 동일이라 착지 뒤 본 트리 더티 diff 가 사라진다. 변형 렌더러는 포웅귀 줄, 선택기는 다른 레인 헝크가 본 트리 WIP 로 남는다.
- 본 트리 미추적 `oktoseonja/v1`·`v3` 폴더는 이 착지 뒤 쓰이지 않는다. 정리는 관제탑 판단.

### 검증 (격리 트리, 표준 래퍼, `-GodotExe` 콘솔 exe, BelowNormal)

| 항목 | 명령(`godot/` 에서) | 마지막 줄 |
| --- | --- | --- |
| 경고 스캔 | `./tools/run_warning_scan.ps1 -Paths <바꾼 .gd 7개>` | `Godot warning scan passed with no GDScript warnings.` (7/7) |
| 옥토선자 스모크 | `./tools/run_smoke_tests.ps1 -Tests res://tests/stage3_oktoseonja_sprite_smoke.gd` | `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |
| 집중 회귀 42개 | 같은 래퍼, 1차 29개 + 선택기 스모크 12개 + 옥토선자 | `Smoke summary: PASS=39 FAIL=3 TOTAL=42` (아래 기준선 3) |
| 반증 | 스크래치 러너(사본 `D:/tmp/boss_highframe_20260927/oktoseonja/counterproof/`) | `OKTO_COUNTERPROOF baseline_green=true red=31/31` |
| 헤드리스 로드 | `./tools/run_headless_load_check.ps1` | `Godot headless load check passed.` |
| diff 검사 | `git diff --cached --check` | 출력 없음 |
| 시각 QA | `./tools/run_stage3_oktoseonja_sprite_visual_qa.ps1` | `Oktoseonja sprite Vulkan QA passed.` (14모션 361칸), `-RevertSpriteFixture` 는 변경 픽셀 0 으로 실패(기대) |
| F5 실진입 수락 캡처 | 스크래치 `okto_acceptance_vulkan_qa.gd`, Vulkan 1920x1080 | `QA_OKTO_ACCEPT ok`, 14/14 `CompressedTexture2D` |

- 회귀 목록: `stage3_alice_boss_port`, `stage3_variant_boss_renderer_transform`, `variant_boss_ball_path_snapshot`, `stage_transition_boss_variant_intro_sync`, `fb25_e3_boss_soul_ascension`, `feedback19_cc_boss_status`, `boss_skill_card_cooldown_contract`, `active_item_boss_skill_cooldown_pause`, `battle_fx_playfield_mirror`, `stage3_wide_geometry`·`_hud`·`_boss_guard_rate`, `feedback22_boss_skill_parry_coverage`, `boss_ai_context_builder`, `stage3_boss_skillcard_atlas_contract`, `stage3_map_port`, `stage3_teddy_bear_boss_port`, `stage_actor_renderer_arity_cache`, `stage_actor_transient_cleanup`, `battle_boot_resource_prewarm`, `battle_resources_transition_prewarm`, `boss_hit_flash_visual`, `effects_sprite_context_builder`, `stage2_molewang_boss_port`, `stage2_speed_defense`, `commando_firearm_hit_feedback_dispatcher`, `smasher_pixel_attack`, `viper_kick_contact_timing`, `stage5_hongryun_visual_shell`(`boss_hit_progress` 역 레그 포함), `stutter_f_debug_loading`, `stage_debug_picker_*` 6개, `debug_menu_direct_switch`, `battle_scene_modal_gate_perf`, `battle_scene_overlay_frame_perf`, `battle_debug_menu_switcher_owner`, `battle_overlay_input_priority_preservation`.
- 기준선 실패 3(모두 HF-O 와 무관, `docs/sprites/stage3_oktoseonja_application_report.md`)
  - `stage3_map_port_smoke`: 기준 커밋에 연묘 전투 시트가 없다(HF-Y 범위).
  - `stage_actor_transient_cleanup_smoke`: 8층 정리 단언.
  - `debug_menu_direct_switch_smoke`: 가짜 선택기로 도는 F9 전환 단언. 기준 커밋 `stage_debug_picker.gd` 로 바꿔 넣어도 같은 두 줄로 실패했다.
- `variant_boss_ball_path_snapshot_smoke`: 이 브랜치에서 GREEN. 9/26 RED 는 본 트리 경화수월 컷인 WIP(`boss_full_skill_cutin_state` 조기 반환)에서만 난다. 수리는 컷인 레인 몫.
- 공 접촉 시계 부류: 3층 스펙의 공격 시트로 8단계 × 0.075초 유지를 스모크로 봉인했고, 정사각 공격 시트를 넣으면 RED 다(반증 30번).

반증 31/31 (기준선 GREEN)

| # | 변형 | 깨뜨린 규칙 | 첫 RED |
| --- | --- | --- | --- |
| 1 | cell_size_mismatch | 칸 384 | 격자 대 아틀라스 크기 |
| 2 | asset_root_old_set | 루트를 v3 로 | 격자 대 아틀라스 크기 |
| 3 | raw_png_loader | `load_texture` 로 읽기 | ImageTexture 봉인(14장) |
| 4 | walk_8_cells | 걷기 8칸 × 0.1초 | 걷기 칸 |
| 5 | loop_ignores_cycle | 반복 주기 1초 고정 | 정지 칸 |
| 6 | turn_not_selected | 회전 안 고름 | 회전 우선순위 |
| 7 | hit_ignores_progress | `boss_hit_progress` 무시 | 공 접촉 칸 |
| 8 | hit_apex_off | 섬광 칸 어긋남 | 공 접촉 칸 |
| 9 | dash_one_sheet | 돌진 시트 한 장 | 돌진 왼쪽 |
| 10 | rabbit_burst_early | 폭발 칸이 시전 시작에 | 옥토비탄 칸 |
| 11 | mirror_ignores_progress | 경화수월 진행도 무시 | 경화수월 칸 |
| 12 | stun_ignores_status_key | 상태 스턴 키 무시 | 스턴 |
| 13 | stun_below_dash | 돌진이 스턴보다 먼저 | 스턴 |
| 14 | victory_over_defeat | 승리가 패배보다 먼저 | 패배 우선 |
| 15 | point_loss_sits_down | 점수 하나에 주저앉음 | 주저앉기 칸 |
| 16 | no_victory_loop | 웃음 반복 없음 | 승리 반복 |
| 17 | no_defeat_loop | 삐침 반복 없음 | 패배 반복 |
| 18 | no_renderer_result_clock | 자체 결과 시계 없음 | 렌더러 시계 폭발 칸 |
| 19 | result_clock_not_restarted | 새 결과에 시계 재시작 안 함 | 재시작 |
| 20 | result_clock_unclamped | 0.1초 상한 없음 | 끊김 상한 |
| 21 | soul_snapshot_moves_clock | 넋 스냅샷이 시계를 움직임 | 스냅샷 |
| 22 | per_pose_transform | 자세별 크기 | 한 변환 |
| 23 | feet_back_at_v3_line | 발선 94 | 귀가 점수판에 가림(37.7) |
| 24 | stun_ring_on_paddle | 별을 패들 높이에 | 별이 점수판에 가림(25.0) |
| 25 | twirl_no_hold | 0.08초 유지 없음 | 뒤집기 유지 |
| 26 | twirl_on_first_step | 첫 걸음에 회전 | 첫 걸음 |
| 27 | reset_keeps_loop | 라운드 리셋에 반복 유지 | 리셋 |
| 28 | hit_progress_step_only | 단계 안 시계 없음 | 단계 안 진행 |
| 29 | hit_progress_missing | 진행도 키 없음 | 연속 진행도 |
| 30 | contact_class_square_sheet | 정사각 공격 시트 | 공 접촉 8 × 0.075초 |
| 31 | picker_skips_stage3 | F5 3층 프리웜 없음 | F5 선택 프리웜 |

### VRAM

- v4 14장 BPTC 38,605,528바이트(38.6MB).
- 비교: 착지 안 된 v3 30,966,332바이트, 착지 안 된 9/13 v1 58,720,256바이트(무손실 임포트라 VRAM 에 비압축 RGBA8), 홍련 v3 28.1MB. HEAD 는 옥토선자 시트가 없다(타원 폴백).
- 3층 입장마다 변형과 무관하게 올라가고(포웅귀 FX 와 같은 기존 구조), 로더 캐시에 남는다.

### 비교 영상과 수락 보드

- 60fps 비교 영상(저장소 밖): `D:/tmp/boss_highframe_20260927/oktoseonja/oktoseonja_v1_8cell_vs_v4_highframe_60fps.mp4`, 728x458, 24.5초. 9/13 v1 8칸(재생 간격 그대로)과 v4(렌더러 시계 그대로)를 실제 3층 바닥 조각 위 같은 발선에 둔다. v1 은 착지된 적이 없어 게임 그리기 크기 기록이 없으므로 정지 몸 키를 v4 게임 몸 키에 맞췄다.
- 수락 보드 `oktoseonja_highframe_acceptance_board_v4.png`: F5 실진입 1920x1080 캡처 35장, 점수판 여유 확대, 알려진 한계.

### 알려진 한계

1. 이어하기 초상: 3층 `boss_victory_sheet` 스펙(HF-Y 소유 `battle_resources.gd` 3층 줄)이 변형과 무관하게 연묘 승리 시트를 그린다. 옥토선자 고격자 시트는 이 키에 넣지 않았다(지시문 §0.6). 변형별 초상은 이어하기 투영이나 결과 스펙 쪽 변경이 필요해 관제탑 판단으로 남긴다.
2. 3층 입장마다 변형과 무관하게 38.6MB 가 올라간다. 변형이 입장 전에 정해지는지 확인한 뒤 alice 일 때만 올리는 게이트를 둘 수 있다(이 레인 소유 밖의 프리웜 경로 변경).
3. 경화수월 캡처의 남색 전장은 HEAD 와 같은 `stage3_alice_mirror_presentation.gd` 의 거울 세계 배경이다(HF-O 변경 없음).
4. 기준 커밋은 `b1bfd9a69` 다. 본 트리 HEAD 는 그 뒤 `21c077e27`(9/28 확인)로 움직였다. 이 레인이 만진 파일 중 그사이 바뀐 것은 공유 문서 두 개뿐이다(위 착지 주의). 공 접촉 부류 레그가 읽는 `battle_resources.gd` 는 5층 임포트 로더(`7f99f3f10`)와 초식 줄만 바뀌어 3층 스펙과 함수 서명은 그대로다.
5. `raw_native/`(MAX 원본 56칸 시트)는 커밋하지 않았다. 포장 도구를 다시 돌리려면 이 격리 트리 폴더가 필요하다.

### 커밋 기록

- 게이트 A 후보: `abd0774cf`
- 구현: `02fe48f0fe6e190a6a4e840b7455279d08056a43` (49파일, 추가 42·수정 7)
- 인계: 이 줄을 적은 커밋이 브랜치 tip 이다. tip SHA 는 보고 마지막 줄 `HF-O READY <tip>` 에 적는다.
