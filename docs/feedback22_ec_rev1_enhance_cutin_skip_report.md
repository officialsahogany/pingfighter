# FB22-EC rev1 구현 및 검증 보고

기준: 발행 커밋 `b5565e6199c308214da8b99a37ba534b38817556`의 부모
`afd52a6a8e7e654be1b74f3390ff71bcb043c314`.
브랜치: `codex/fb22-ec-rev1-enhance-cutin-skip-20260905`.
격리 트리: `D:/codex_tmp/bosspong_fb22_ec_rev1_afd52a6a8`.
본 트리 편집·통합·푸시 없이 전용 브랜치에 커밋한다.

## 결과와 생산 경로

`BattleSceneInputController.handle_unhandled_input` → 기존 overlay/priority router
→ `LingpetEggRuntime.skip_guardian_enhance_cutin_roll` → presentation의
`skip_current_roll`로 연결했다. 현재 컷인 취소, 오디오 정리, 오디오 페이즈 리셋
뒤 다음 대기 롤을 같은 호출에서 시작한다. 대기 롤이 없을 때만 모달 시간을
해제한다. `cancel()`과 save/reset의 전체 취소 호출은 그대로다.

생산 코드 변경은 라우터의 두 입력 분기, runtime의 4줄 위임, presentation의
13줄 메서드다. 강화 확률·산식·RNG·연출 길이·HUD 순번 표시는 바꾸지 않았다.

인계 문서의 마우스 설명은 기준 소스와 달랐다. 기존 `_is_confirm_event`에는
이미 왼쪽 클릭이 포함돼 있었다. 공통 확인 판정은 수정하지 않았으므로 기존
키보드·패드·클릭 입력 집합을 유지한다.

## 정방향 및 역방향 증거

4회 배치의 고정 gameplay seed는 `7`이다. 테스트 픽스처는 알 접근 권한과
1회 부화 타격 조건을 부여한 뒤, 실제 deploy → ball contact → acquisition
cut-in → dismiss → overflow → absorb 경로를 실행한다. 강화 결과는 흡수 시
이미 적용되며, 스킵 전후 보상 스냅샷이 같음을 단언한다.

| 검사 | 결과 / 터미널 라인 |
|---|---|
| lifecycle, 실제 입력 | Space: `active=true sequence=2 queued=2`; ESC: `active=true sequence=3 queued=1`; 마지막 Space: `active=false sequence=0 queued=0` |
| reset_round | 대기열 3개에서 호출 후 `[FB22EC reset] queued=0 active=false` |
| modal pause | 중간 3회 모두 `active=true pause_calls=1 resume_calls=0`; 마지막만 `active=false pause_calls=1 resume_calls=1` |
| 오디오 | 각 롤 ROLL cue 재생, 스킵당 cleanup 1회, 새 INTRO의 오디오 페이즈 리셋 단언 |
| 옛 cancel 호출 복원 RED | 첫 Space에서 `active=false sequence=0 queued=0`, `pause_calls=1 resume_calls=1`; wrapper exit 1, `PASS=0 FAIL=2 TOTAL=2` |
| 수정본 최종 집중 검사 | wrapper exit 0, `Smoke summary: PASS=9 FAIL=0 TOTAL=9`, `All Godot smoke tests passed.` |
| 접촉 GDScript | 8/8 경고 없음; 마지막 QA 도구 수정 후 해당 1개 재검사도 경고 없음 |
| headless load | exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| harness | exit 0, `agent harness verification: ok` |
| CI / pre-push | 두 신규 등록 포함 각각 409개, 집합 동일, 중복 0 |
| diff | 접촉 경로 `git diff --check` 통과 |

집중 9개는 `guardian_enhance_cutin_lifecycle_smoke`,
`guardian_enhance_modal_time_freeze_smoke`, `feedback22_ec_guardian_egg_smoke`,
`lingpet_guardian_enhance_flow_coordinator_owner_smoke`,
`guardian_enhance_buff_apply_smoke`, `lingpet_one_guardian_roster_smoke`,
`battle_overlay_input_priority_preservation_smoke`,
`lingpet_guardian_enhance_presentation_coordinator_owner_smoke`,
`battle_lingpet_priority_input_router_owner_smoke`다. 전체 nightly는 실행하지 않았다.

## 형제 검사에서 발견한 기준 실패

`battle_overlay_input_priority_preservation_smoke`는 기준 커밋에서도 탑 화면의
전투 수호령 클릭 시작을 기대하는 11개 단언이 실패했다. 기준 test/router/overlay
사본의 preload 경로만 격리한 실행에서 동일한 11개 실패와 wrapper exit 1을
확인했다. 현재 `battle_scene_input_controller`는 탑 비전투 화면에서 전투 수호령
hitbox를 탐색하지 않도록 이미 변경돼 있다.

해당 검사를 현재 계약에 맞췄다. 탑에서 새 전투 클릭 반응을 시작하지 않으며,
이미 활성인 반응은 입력을 독점하고 raw pointer의 다음 physics poll도 억제한다.
이 보정 때문에 추가로 변경한 생산 코드는 없다. 격리 reverse fixture에서 옛
탑 hitbox 호출을 복원하면 8개 단언이 실패하고 wrapper exit 1이 된다. 수정본은
단독 및 최종 9개 배치 모두 GREEN이다.

## Vulkan 실창 증거

실제 `main.tscn`과 그 registry, egg runtime, `_unhandled_input`, ungated idle
pump, HUD presenter, audio를 사용했다. seed `1`은 첫 강화 추첨 이후 실제
5회 배치를 만들며, 스냅샷의 `sequence_total == 5`를 먼저 단언한다.
Space/ESC 직후 같은 호출 프레임에서 각각 순번 2/3과 INTRO elapsed 0을
확인한다. INTRO의 t=0 불투명도는 원래 0이므로 이미지는 최초 idle tick
1/60초 뒤 첫 렌더를 캡처했다. 마지막 롤은 자연 종료시킨 후 실제 scene의
process/physics를 재개해 전투 복귀를 캡처했다.

- [Space 후 롤 2](D:/codex_tmp/fb22_ec_visual_verified/roll2_after_space.png)
- [ESC 후 롤 3](D:/codex_tmp/fb22_ec_visual_verified/roll3_after_escape.png)
- [마지막 롤 종료 후 전투 복귀](D:/codex_tmp/fb22_ec_visual_verified/battle_resumed.png)
- [실창 wrapper 로그](D:/codex_tmp/fb22_ec_visual_verified_wrapper.log)

760×750, non-headless, Vulkan / mobile, RTX 5070. wrapper exit 0,
`feedback22_ec_rev1_skip_visual_qa: ok`, `FB22 EC rev1 Vulkan QA passed`.
세션 `SCRIPT ERROR` 0 / `ERROR:` 0. 캡처 3장은 직접 열어 확인했다.
기존 Writhe preset / 미리 준비되지 않은 Stage1 HUD 모듈 / 종료 ObjectDB 경고는
남아 있다. 이는 컷인 입력과 복귀의 표적 검증이며 전체 스테이지 아트·전투나
무누수 종료의 인증은 아니다. 픽스처 시드·상태 준비는 tests/tools에만 있다.

## 환경과 증거 파일

완전 체크아웃 후 로컬 LFS 객체 또는 형제 트리의 SHA-256 일치 원본 2,039개를
materialize했다. `.import` 내용 및 source MD5가 일치하는 임포트 2,649개를
복사했다. 호환 캐시가 없는 2개는 복사하지 않았으며 요청된 검사에는 영향이
없었다. 에디터를 닫거나 headless import를 실행하지 않았다. 이 환경 자산과
`.godot` 산출물은 커밋 대상에서 제외했다.

증거 원본은 `D:/codex_tmp/`에 보존한다:

- `fb22_ec_acceptance_smokes.log`, `fb22_ec_reverse.log`
- `fb22_ec_priority_baseline.log`, `fb22_ec_priority_reverse.log`
- `fb22_ec_warning_final.log`, `fb22_ec_visual_warning.log`
- `fb22_ec_load.log`, `fb22_ec_harness.log`, `fb22_ec_cache_report.json`

## 접촉 경로

- `godot/scripts/core/battle_lingpet_priority_input_router.gd`
- `godot/scripts/lingpet/lingpet_egg_runtime.gd`
- `godot/scripts/lingpet/lingpet_guardian_enhance_presentation_coordinator.gd`
- `godot/tests/guardian_enhance_cutin_lifecycle_smoke.gd`
- `godot/tests/guardian_enhance_modal_time_freeze_smoke.gd`
- `godot/tests/battle_overlay_input_priority_preservation_smoke.gd`
- `godot/tests/support/guardian_enhance_absorption_input_fixture.gd`
- `godot/tools/feedback22_ec_rev1_skip_visual_qa.gd`
- `godot/tools/run_feedback22_ec_rev1_skip_visual_qa.ps1`
- `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`
- `docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md`
- 이 보고서
