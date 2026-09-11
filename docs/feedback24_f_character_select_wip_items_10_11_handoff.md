# 지시문 피드백24 배치 F — 캐릭터 선택 WIP 소유 항목 2건: 한미량 문양 회전 / 세린 선택 라투디 환격전 시트 (WIP 소유 세션)

발행: 관제탑 2026-09-11. 원문: `피드백24.hwpx` 10·11. 참조 `D:/tmp/fb24_ref/image{8,9}.png`, 색인 `docs/feedback24_review_and_batch_index.md`.

**이 배치는 격리 브랜치가 아니다.** 두 항목의 원인이 본 트리 **미커밋 캐릭터 선택 Live2D 재작업 WIP**(`character_select_data.gd` +1,531/−131,
`character_select_preview_vfx_host.gd` +92, `character_live_preview.gd` +91, `character_select_screen.gd` +81, 씰 +11) 안에 있어 HEAD 기준
후보 트리는 이 코드를 볼 수 없다. **그 WIP 를 소유한 세션이 본 트리 WIP 안에서 직접 수정**하고, WIP 를 착지할 때 함께 커밋한다.
다른 세션은 이 파일들을 건드리지 않는다. 별도 브랜치 생성·본 트리 통합·푸시 금지(WIP 착지는 기존 그 세션의 계약대로).

## F1 — 한미량 배경 문양이 세린·호란과 달리 회전하지 않음 (원문 10)

관제탑 확정: HEAD 는 전 캐릭터 회전(`character_select_preview_vfx_host.gd` HEAD:425 `_mandala_rect.rotation = _elapsed * 0.030`).
본 트리 WIP 가 `ufo_player`(한미량) 예외 3곳을 넣었다 — 현재 WIP 기준 `:443` 드리프트 0 · `:445` 회전 0 · `:446` 펄스 1.0.
WIP 주석(:33-35): 7/29 실루엣 간섭 우려로 정지 → 7/30 라투디 pristine 재제작으로 실루엣이 또렷해진 뒤에도 정지를 유지. 사용자가 회전을 요구한다.

지시:
1. 세 줄의 `ufo_player` 삼항을 제거해 다른 캐릭터와 같은 식(드리프트 `drift*0.36`·회전 `_elapsed*0.030`·펄스)으로 통일. `MANDALA_DISABLED_CHARACTERS` 는
   빈 배열 그대로. 주석의 "정지 상태 유지" 문장 삭제.
2. WIP 씰 `character_select_preview_vfx_host_lifecycle_smoke.gd:40-48` 의 "Mika's backdrop mandala should remain static / not pulse / not drift" 단언 6줄을
   "회전 > 0·펄스 ≠ 1.0" 단언으로 교체(다른 캐릭터와 동일 계약). 역방향: 예외 한 줄 복귀 사본 RED.
3. 캡처 2장(2020×1246 한미량 선택 화면, 2초 간격 — 문양 각도 변화 확인).

## F2 — 세린 "선택" 시 링피아 시절 라투디가 재생됨 (원문 11)

관제탑 확정: 사용자가 "클릭라투디"라 부른 것은 **선택 확정 인트로**(`confirm_intro_*`). 세린은 WIP `character_select_data.gd:2360-2374` 가 여전히
링피아 제트팩 시트 `viper_select_confirm_idle_to_mumble_slash_loop98_autosprite_v13_jetpackflame_clean_realesrgan_animev3_hq1152_safe.png`
(14×7, 98프레임, trim (121,67,817,1030))을 가리킨다(HEAD:1065 도 동일). 한미량(WIP:1115)·호란(WIP:1538)은 환격전 클릭 시트를 확정 인트로로
재사용한다. 세린의 환격전 클릭 시트 4페이지는 HEAD 에 추적돼 있다:
`viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page00~03.png`
(WIP `click_motion_*` 블록 :2372 부근: cols 5 · rows 5 · count 97 · interval 0.021 · min_interval 0.01 · min_duration 2.10 · trim_transparent_source true ·
trim_rect (138,34,744,963) · float_motion false · align_bottom_to_cutline true · transition 0.10 / return 0.12).

지시:
1. viper `confirm_intro_sheet_path` + `confirm_intro_pages`(4페이지 25/25/25/22 — 한미량 :1115 패턴 그대로) + cols/rows/count/interval/min_interval/
   min_duration/trim_rect/align_bottom 을 위 클릭 시트 값으로 교체. `confirm_intro_stage_scale 0.91`·x/y offset ratio 는 새 시트의 컷라인 기준으로
   실측해 재조정(라투디 정지 프레임과 확정 인트로 첫 프레임의 이음새 ≤ 2px — [[character_select_live2d_interaction_contract]] 의
   idle→click→idle 연속성 규율). `confirm_intro_exit_flash_*` 유지.
2. 음성 `viper_select_confirm_puppy_clean_v7_ang_wang.mp3` 는 원문 언급 없음 → 유지(딜레이 0.22 는 새 시트 입 타이밍에 맞춰 실측).
3. 링피아 시트 파일은 삭제하지 않는다(다른 소비자 검색 후 보고만).
4. 씰: `character_select_confirm_intro_state_smoke` 계열에 viper 확정 인트로 경로가 `hwangyeok_bandit` 시트이고 4페이지 합 97 프레임임을 단언.
   역방향: 옛 경로 사본 RED.
5. 캡처: 세린 선택 직후 확정 인트로 첫 프레임·중간 프레임·복귀 프레임 3장(2020×1246) + 이음새 비교 1장.

## 공통
표준 게이트(접촉 .gd 경고 `-Paths`, headless load, `git diff --check`), 캐릭터 선택 씰 묶음 GREEN. 두 건 합쳐 30줄 내외 — WIP 착지 커밋 메시지에
"피드백24 10·11" 을 명시하고 관제탑에 tip SHA 를 보고.
