# 피드백24 10·11 — 본 트리 캐릭터 선택 WIP 수정 기록

2026-09-11. 지시: `feedback24_f_character_select_wip_items_10_11_handoff.md`.
본 트리에서 수정했으며 격리 브랜치 생성·통합·푸시는 하지 않았다.

## 수정

- F1: `CharacterSelectScreen._adopt_backdrop_host`가 사용하는
  `CharacterSelectPreviewVfxHost`의 한미량 전용 정지 예외를 제거했다.
  드리프트 `drift * 0.36`, 회전 `elapsed * 0.030`, 공통 펄스를 사용한다.
  `MANDALA_DISABLED_CHARACTERS`는 빈 배열이다.
- F2: 확정 인트로의 production 경로는 `_try_begin_confirm_intro` →
  `CharacterSelectMotionConfigBuilder.build_confirm_intro_config` →
  `CharacterLivePreview.play_fullframe_one_shot`다. 세린 확정을 기존 환격전
  `hwangyeok_bandit...click_coy_dagger_lick97...v4` 4페이지로 전환했다.
  페이지는 5×5, 25/25/25/22, 합 97프레임이며 간격 .021초,
  최소 길이 2.10초, trim `(138,34,744,963)`, scale 1.0이다.
- 2020×1246 실렌더의 무블렌드 첫 프레임은 대기 대비 +8/−2px,
  마지막 중립 프레임도 같은 방향이었다. 고정 stage offset ratio를
  `(-0.0085, 0.002)`로 보정했다. 일반 클릭 자체의 오프셋은 유지했다.
- 기존 음원 `viper_select_confirm_puppy_clean_v7_ang_wang.mp3`와 −5dB,
  exit-flash 설정은 유지했다. 음원 길이 .650159초, 새 시트의 확인된
  입 열림 구간 F24–60(.504–1.260초)에 맞춰 지연을 .50초로 조정했다.
  기존 모션 재사용이므로 새 발음별 립싱크를 제작했다는 의미는 아니다.
- 확정은 마지막 중립 프레임 뒤 exit flash와 전투 handoff를 유지한다.
  아래의 ‘복귀’ 캡처는 F96의 중립 복귀이며 일반 클릭처럼 idle로
  제어권을 돌리는 별도 동작을 추가하지 않았다.
- 옛 링피아 제트팩 PNG 및 import 파일은 삭제하지 않았다. 활성
  `godot/scripts` 소비자에서 옛 파일명을 제거했으며, 남은 참조는
  과거 QA 도구·기록·반증 사본이다.

## 검증

| 검사 | 결과 |
|---|---|
| 최종 캐릭터 선택 focused 묶음 | `PASS=11 FAIL=0 TOTAL=11`, wrapper exit 0 |
| F1 정지 회전 한 줄 복원 사본 | 의도적 RED, 회전 단언 2개 실패 |
| F2 옛 confirm 경로 복원 사본 | 의도적 RED, 환격전 경로·클릭 경로 일치 단언 실패 |
| 두 RED 사본 묶음 | `PASS=0 FAIL=2 TOTAL=2`, wrapper exit 1 |
| 접촉 GDScript 16개 warning scan | 경고·오류 없음, wrapper exit 0 |
| headless load | graceful shutdown 및 passed terminal, wrapper exit 0 |
| 최종 windowed Forward+ Vulkan | RTX 5070, 2020×1246, wrapper exit 0 |
| F2 두 neutral seam의 5개 ROI | 얼굴/머리/몸통/허리/단검 모두 축별 오차 ≤1px, 거리 ≤√2px, pixel checker exit 0 |
| F1·F2 접촉 경로 diff check | exit 0 |

최종 focused 묶음: `character_select_preview_vfx_host_lifecycle`,
`character_select_confirm_intro_state`, `serin_click_runtime`,
`character_live_preview_paged_sheet`, `character_select_layout`,
`character_live_preview_one_shot_restore`, `character_select_prewarm_cancel`,
`character_select_confirm_flash_split`, `character_select_audio_controller`,
`character_select_preview_vfx_host_clip`, `character_select_mandala_contract`의
`_smoke.gd` 11개.

### 별도 확장 검사에서 남은 WIP 상태

전체 WIP/nightly GREEN을 주장하지 않는다. 다음은 F1·F2 focused 묶음과
구분해 보존한다.

- `character_selection_viper_start_smoke`: 새 세린 계약과 기존 한미량 v47·
  호란 v5 계약의 기능 단언은 통과하고 `ok`를 출력했으나, 종료 시
  `RefCounted` 1개/ObjectDB 잔존으로 wrapper RED다.
- `character_select_terminal_handoff_smoke`: 기능 `ok` 뒤 동일 종류의
  객체 잔존으로 RED다. deferred quit 사본에서도 재현됐다.
  원인 소유자는 미확정이며 이 작업에서 공유 로더/종료 정책을 변경하지 않았다.
- `character_select_large_sheet_import_smoke`: 기존 코하쿠·연화 Lossless
  import와 예외 선언의 불일치 및 현재 prewarm 대상에서 빠진 과거
  fallback 예외 때문에 RED다. import 정책을 자동으로 바꾸지 않았다.
- 초기에 요청한 `character_select_motion_config_builder_smoke.gd`라는
  파일은 존재하지 않아 실행 실패했다. 실제 production builder 검증은
  확정 상태/세린 클릭 씰이 수행한다. 이를 통과 테스트 수에 넣지 않았다.
- 본 트리 전체 `git diff --check`는 무관한
  `godot/assets/fonts/NanumBrushScript-OFL.txt` 2·24행의 기존 trailing
  whitespace로 exit 2다. 그 파일은 수정·stage하지 않았다.

## 캡처와 재현

최종 증거 디렉터리:
`D:/tmp/feedback24_f_visual/37824_20260911114212228/`.

- `han_miryang_t1.png`, `han_miryang_t3.png`: 2초 간격, 각도 .030→.090rad.
- `serin_confirm_first.png`: 확정 직후 production blend 첫 프레임.
- `serin_confirm_first_unblended.png`: blend를 제거한 seam 검증용 F0.
- `serin_confirm_f48.png`, `serin_confirm_f96.png`: 중간 및 중립 복귀.
- `serin_seam_comparison_1x.png`, `pixel_seam.json`: 원배율 비교와 수치.
- `receipt.json`: renderer, 해상도, 설정, 음원 길이, 종료 상태.

처음 두 캡처 시행의 QA 도구 오류(하단 정렬 조건 오판, contact-sheet
RGB/RGBA 불일치)와 조기 종료 경고는 각 이전 디렉터리에 보존했다.
최종 도구는 실제 렌더 분기와 포맷을 따르며, 전투 목적지가 없는 QA에서
전투 배경 prewarm을 제외하고 확정 모션/음성/exit flash를 끝까지 재생했다.

재현 도구:
`godot/tools/run_feedback24_f_character_select_visual_qa.ps1`와
`godot/tools/check_feedback24_f_character_select_pixels.py <capture_directory>`.
로그: `D:/tmp/fb24_f_acceptance_bundle.log`, `fb24_f_red.log`,
`fb24_f_warnings.log`, `fb24_f_headless.log`, `fb24_f_visual_final.log`.

## WIP 커밋 경계

캐릭터 선택 데이터, preview/VFX/타이밍/고정 framing owner와 그 WIP의
직접 참조 자산·import·UID를 함께 보존한다. 기존 선택 데이터가 열거하는
이전 fallback 시트도 유지한다. 캐릭터 선택과 무관한 전투·아이템 WIP 및
같은 화면 파일에 섞인 툴팁 현지화 헌크는 제외한다.
정확한 경로 목록과 staging 전 snapshot은 `D:/tmp/fb24_f_landing/`에 둔다.
