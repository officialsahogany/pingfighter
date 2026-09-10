# MT-A 로딩 → 메인메뉴 먹 연속 검증 (2026-09-10)

MT-A 런타임 구현과 §9.4 기능·실창 검증을 완료했다. 기존 dirty 작업 트리에서
직접 실행한 결과이며, 부모 폐포 착지나 클린 HEAD 검증 결과가 아니다.
전체 `git diff --check`에는 작업 외 폰트 라이선스의 기존 공백 오류 2건이
남아 있으므로 **저장소 전체 게이트가 모두 GREEN이라고 판정하지 않는다.**
MT-A 범위 diff 검사는 GREEN이다. 커밋과 스테이징은 수행하지 않았다.

- 작업 위치: `D:\main\bosspong`
- 브랜치: `fix/plaza-lingpet-egg-full-roster-test`
- 시작/검증 HEAD: `d3ee4ad694abe490654ba900330a6a9c1f633bd1`
- 인덱스: 시작/최종 확인 모두 비어 있음.
- 상태: 부모 폐포는 관제탑 처리 대기. MT-A 단독 착지 금지 유지.

## 구현과 네 가지 이음매 원인

기존 `resolve_stage()`와 `show_loading(..., fade_alpha, ...)`를 재사용한다.
부트 완료 뒤 0.4초 동안 기존 먹 알파를 0.65에서 1로 올리고, 실제 마지막
그리기가 끝난 뒤 씬을 전환한다. 메뉴에서는 같은 `LoadingInkHazeHost` 클래스를
생성하여 이어받은 위상에서 2.2초의 시각 시간 동안 알파를 1에서 0으로 내린다.
기존 크림색 파노라마/줌 리빌을 교체했다. 가산 합성 먹 아래에는 로딩의 검정
바탕을 같은 알파로 유지한다. 새 먹 텍스처·셰이더·파티클 연출은 만들지 않았다.

| 원인 | 구현 및 직접 확인 |
| --- | --- |
| 시각 시계 스톨 흡수 | static 단일 소비 핸드오프에 loading elapsed, visual elapsed, last source elapsed, pending visual seconds, absorbed stall seconds를 보관한다. 첫 `show_loading` 전에 전부 시드한다. 큰 첫 프레임에서도 기존 1/30초 상한을 유지하고 fade도 실제 시각 진행량을 따른다. |
| 프로파일 불일치 | 부트·메뉴 모두 `boot_lightweight=true`. 첫 프레임의 보호선·소멸선·구도 배율이 일치한다. |
| view_size 불일치 | 동일한 `MENU_PREFER_LIVE_VIEWPORT=true`를 사용하고 핸드오프의 view size도 전달한다. 논리 크기·프레임버퍼 변환값을 전후 대조했다. |
| 호스트 이중 잔존 | 값 복사 → 구 호스트 teardown/remove/free → 씬 변경 → 새 호스트 생성 순서다. 구 instance 소멸 및 첫 메뉴 프레임 호스트 정확히 1개를 단언했다. fade 완료·직접 메뉴 재진입은 0개다. |

부트 로딩 단계에서 `LoadingInkHazeHost.prewarm_assets(true)`와 메뉴 배경을
프리웜하고 메뉴 PackedScene 참조를 유지한다. 메뉴 첫 프레임의 먹 텍스처가
부트에서 이미 사용한 캐시 객체와 동일함을 검사했다. 기존 호스트의
physics interpolation OFF 설정은 그대로 재사용한다.

## 이번 작업에서 수정·추가한 파일 (12개)

아래 목록은 이번 작업의 편집 범위다. 기존 dirty/untracked 파일의 전체 내용을
이번 작업 산출물로 간주하면 안 된다. 특히 소유권 문서에는 다른 작업의 WIP가
이미 존재하며, MT-A 소유권 설명만 추가했다.

| 파일 | 이번 작업 내용 / 시작 상태 |
| --- | --- |
| `godot/scripts/core/loading_ink_haze_host.gd` | static 핸드오프·시계 시드·검증 관측값 / 기존 untracked 호스트 |
| `godot/scripts/core/boot_flow_scene.gd` | 커버 알파·프리웜·마지막 draw 이후 핸드오프 / 기존 dirty |
| `godot/scripts/ui/main_menu_reveal_effect.gd` | 기존 리빌을 먹 위상 연속·fade 수신자로 변경 |
| `godot/tests/loading_ink_menu_handoff_smoke.gd` | 실제 boot→menu 경로, backlog·위상·프로파일·소유권·입력 해제·재진입 검증 / 신규 |
| `godot/tests/battle_loading_screen_renderer_smoke.gd` | 기존 추가 테스트의 batch-detail 기대 문자열을 현재 production owner 값과 일치 / 기존 dirty |
| `godot/tests/main_menu_flow_smoke.gd` | 기존 메뉴 WIP의 전체 prewarm 완료 대기에 맞춘 제한 시간 및 종료 정리 대기 |
| `godot/tests/boot_menu_exit_ownership_smoke.gd` | 종료 캐시·오디오 정리 대기 / 기존 untracked |
| `godot/tools/loading_ink_menu_vulkan_qa.gd` | 실제 부트 경로 실창 캡처·픽셀 이음매·시간 측정 / 신규 |
| `godot/tools/run_loading_ink_menu_vulkan_qa.ps1` | 고유 로그·BelowNormal·AllowDuringPlay·소유 창 녹화·복원 wrapper / 신규 |
| `docs/godot_port_architecture.md` | MT-A 상태 전달과 프리웜 소유권 설명 / 기존 dirty |
| `docs/godot_module_ownership_ledger.md` | 부트/호스트/메뉴 리빌 소유권 기록 / 기존 dirty |
| `docs/mt_a_loading_menu_continuity_report_20260910.md` | 본 보고서 / 신규 |

`main_menu_scene.gd`의 기존 prewarm 대기 변경은 수정하지 않았다.
먹 PNG 3장과 import 설정도 수정하지 않았다. 아래 부모 자원과 호스트는
HEAD에 존재하지 않고 작업 트리에서는 untracked인 상태를 확인했다.
HEAD의 `LoadingInkHazeHost` 참조도 0건이다.

- `godot/scripts/core/loading_ink_haze_host.gd`
- `godot/assets/ui/loading/hwangyeok_ink_body_l1_v1.png`
- `godot/assets/ui/loading/hwangyeok_ink_tendril_l2_v1.png`
- `godot/assets/ui/loading/hwangyeok_ink_wisp_l3_v1.png`

## 게이트와 반증

| 게이트 | 결과 / 직접 실행 근거 |
| --- | --- |
| §7 + §9.4 스모크 | wrapper exit 0, **PASS=11 FAIL=0 TOTAL=11**, `All Godot smoke tests passed.` / [로그](../tmp/mt_a_final_smokes.log) |
| 실제 위상 0 RED | elapsed 수신과 시각 시계 seed만 임시 제거. 생성된 호스트의 관측값이 `phase=0.0`, 전후 `8.033333 → 0.000000`. 위상 단언 실패, wrapper exit 1, PASS=0 FAIL=1 / [로그](../tmp/mt_a_handoff_clock_removed_red.log) |
| RED 원복 GREEN | production 수신 코드 복원 후 focused smoke 재실행. 위상 `8.033333 → 8.033333`, wrapper exit 0 / [로그](../tmp/mt_a_handoff_restored_green.log) |
| touched GDScript 경고 | 8개 파일, wrapper exit 0, `Godot warning scan passed with no GDScript warnings.` / [로그](../tmp/mt_a_final_warnings.log) |
| headless load | wrapper exit 0, `graceful headless shutdown complete`, `Godot headless load check passed.` / [로그](../tmp/mt_a_final_load.log) |
| 실창 Vulkan + 연속 녹화 | wrapper exit 0, serious errors 0, `loading_ink_menu_vulkan_qa: ok` / [로그](../tmp/mt_a_final_record.log) |
| 캡처 없는 전환 시간 측정 | 별도 실창 실행, wrapper exit 0, 전환 프레임 **87.102ms** / [로그](../tmp/mt_a_final_measure.log) |
| MT-A 범위 `git diff --check` | GREEN. 신규 파일은 별도 공백 검사 포함. |
| 전체 `git diff --check` | **작업 외 기준선 RED**: `godot/assets/fonts/NanumBrushScript-OFL.txt` 2·24행 trailing whitespace / [로그](../tmp/mt_a_unrelated_diff_baseline.log) |

스모크 11개는 `loading_ink_menu_handoff`, `loading_ink_haze_host`,
`battle_loading_screen_renderer`, `main_menu_ambient_mask_data`,
`main_menu_ambient_vignette`, `main_menu_ambient_projection`,
`main_menu_ambient_visual`, `main_menu_hwangyeokjeon_artwork`, `main_menu_flow`,
`menu_flow_bgm_handoff`, `boot_menu_exit_ownership`의 각 `_smoke.gd`다.

처음에는 publish 자체를 제거한 RED도 수행했다([이전 로그](../tmp/mt_a_handoff_red.log)).
이 경우 정상적인 재진입 정책상 메뉴 호스트가 생성되지 않으므로 표시된 0은
빈 관측값의 기본값이었다. 이를 실제 위상 0 증거와 혼동하지 않도록 위 표의
추가 RED에서 **생성된 호스트의 실제 debug 위상 0**을 확인했다.
임시 변경 전후 reveal 파일 SHA-256은 모두
`2CE366278AA474B655A44B46677A827A1DFD0ABFF8B92535A9FE149C436607C3`다.

`main_menu_flow_smoke`와 실창 QA 종료에는 일반 `ObjectDB instances leaked at exit`
경고가 남는다. 이는 GDScript 경고 스캔과 별개이며 해결했다고 주장하지 않는다.
별도 `boot_menu_exit_ownership_smoke`의 zero-object-leaks 검사는 경고 없이 통과했다.
headless ambient visual smoke의 픽셀 캡처 생략도 실창 증거로 대신 검증했다.

## 실창 증거와 시각 적합성

- [부트 → 메뉴 연속 영상](../tmp/mt_a_31332_20260910060835429/boot_to_menu.mp4):
  실제 QA 창을 Windows Graphics Capture로 녹화. 1920×1080, 60fps,
  78.5초, 4,710프레임, 무음. ffprobe 확인 및 전체 디코드 오류 검사 exit 0.
  약 13.3초가 씬 이음매다. 오디오 연속성은 위 BGM smoke 증거로 한정한다.
- [부트 마지막 프레임](../tmp/mt_a_31332_20260910060835429/boot_last.png),
  [메뉴 첫 프레임](../tmp/mt_a_31332_20260910060835429/menu_first.png),
  [fade 중간 영상 프레임](../tmp/mt_a_31332_20260910060835429/video_seam_mid.png),
  [메뉴 정착](../tmp/mt_a_31332_20260910060835429/menu_settled.png),
  [앰비언트 1주기 이후](../tmp/mt_a_31332_20260910060835429/menu_ambient_cycle.png).
- 실제 캡처 크기는 **1920×1080**, 논리 view size는 **2215×1246**,
  canvas→framebuffer 배율은 **(0.866817, 0.866774)**다. 캡처 크기를 직접 단언했다.
- [녹화 실행 telemetry](../tmp/mt_a_31332_20260910060835429/telemetry.json):
  전후 위상 **10.645727 → 10.645727**, texture reuse=true, failures=0.
  먹 중심 영역 x=[320,1600), y=[300,720)의 4px 간격 RGB 평균 차이는 **0**이다.
  로딩 카메오/문구 제거 영역은 픽셀 동일성 비교 대상에서 제외했다.
- `.claude/rules/godot-ui-vfx-quality.md` UI-009에 따라 위 실제 캡처를 눈으로
  검사했다. 먹 발원 위치·크기 연속, 크림색 섬광 없음, fade 후 타이틀·하단
  진입 문구·온라인 버튼의 잘림/테두리 겹침 없음. 앰비언트 1주기 이후도 확인했다.
- [캡처 없는 측정 telemetry](../tmp/mt_a_54488_20260910061142730/telemetry.json):
  전후 위상 **11.936071 → 11.936071**, texture reuse=true, failures=0,
  전환 프레임 **87.102ms**. 녹화·GPU readback 포함 실행의 166.547ms와 구분한다.
  이는 로컬 1회 관측이며 무스톨·상시 60fps 보증이나 통제된 성능 개선 인과 증거는 아니다.

모든 결과는 부모 자원을 포함한 현재 작업 트리 기준이다. 부모 폐포 착지 후의
새 클린 checkout 검증은 이번 작업에서 수행하지 않았다. 변경 파일과 위 증거를
관제탑 검토용으로 남기고, 커밋·스테이징 없이 대기한다.
