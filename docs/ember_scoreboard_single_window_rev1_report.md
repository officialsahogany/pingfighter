# 불씨 전광판 7-A rev1 후보 보고

브랜치 `codex/ember-scroll-single-window-20260912`, 부모 후보 `dee1bdd4d0165cbfab38c2a77aa1dc43eecdd076`.
비교 기준은 7-A 이전 `ad68b4484c7353d028ac92e93c0d522f381a1c3d`이다.

**평소 결과는 v1 좌우 2창, 최종 승리 무혼 변환 중에만 v2 가운데 1창이다.**
사용자의 rev1 권한에 따라 본 트리 미커밋 7-A 작업에도 반영했다.
본 트리는 커밋·통합·푸시하지 않았고, 기존 7-B와 이름 소유자 등 다른 작업은 보존했다.

## 판정

두 해상도 Vulkan에서 평소 9개 장면 모두 화면 전체 RGBA 픽셀 차이가 0이다.
변환 중에는 v2가 표시되며 같은 상태의 v1 크롬 비교와 마스크 밖 차이가 0이다.
후보 관련 씰 묶음은 **PASS=6 FAIL=1 TOTAL=7, 실제 exit 1**이다.
유일한 실패는 앞선 후보와 동일한 기준선 프리웜 누락 6건(붓숫자 아틀라스 1·캐릭터 승리 초상화 5)이다.
새 크롬 두 장의 프리웜은 통과하며 해당 기준선 실패를 숨기거나 완화하지 않았다.
QA는 붓숫자 아틀라스를 명시적으로 준비하므로 전체 부트 문제 해결 증거가 아니다.
승리 캡처의 빈 초상화도 그 기준선 상태를 그대로 드러낸다.

| 게이트 | 실제 exit | 근거 |
|---|---:|---|
| 새 단일 창 모드 씰 | 0 | `checks=21 failures=0`; 부트 준비·양방향 선택·v1 rect·v2 마스크 |
| 불씨 나열 씰 | 0 | `checks=7114 failures=0`; 기존 v1 포함·크기·예산 계약 복원 |
| 관련 7개 씰 묶음 | **1** | `PASS=6 FAIL=1 TOTAL=7`, 기준선 프리웜 누락 6건 |
| Vulkan 760×750 / 2020×1246 | 각각 0 | 각 26 captures; BelowNormal 확인 및 고유 로그 |
| 평소 9장×2해상도 픽셀 동일 | 0 | `SINGLE_WINDOW_REV1_PIXEL_QA_OK runs=2 ordinary_diff_pixels=0 transform_outside_mask_pixels=0` |
| 항상 v2 역방향 | **1, 의도한 RED** | 평소 9개 모두 차이 검출; 62,830..68,943 pixels |
| 역변경 원복 | 0 | 원래 Frame SHA 복원, 새 씰 21개 GREEN |
| 터치 `.gd` 경고 | 0 | 9 scripts, GDScript 경고와 심각 오류 없음 |
| 헤드리스 로드 | 0 | `Godot headless load check passed.` |
| CI·프리푸시 목록 | 0 | 불변 트리 `3a99fed1da8c28b845ea707351671d2e521a02cc`, 494개 일치, 기존 허용 누락 5·새 누락 0 |
| scoped diff / 인덱스 diff | 0 | 정확한 작업 allowlist만 검사·스테이징; 기존 WIP 296개 제외 |
| 하네스 검증 | 0 | `agent harness verification: ok` |
| 본 트리 관련 씰 | 0 | `PASS=5 FAIL=0 TOTAL=5`; 새 모드·불씨·예산·두루마리·감산 |
| 본 트리 터치 경고 | 0 | 10 scripts, GDScript 경고와 심각 오류 없음 |
| 본 트리 헤드리스 로드 | 0 | `Godot headless load check passed.` |

최종 QA는 두 해상도의 `_qa760.txt`/`_qa2020.txt`와 `_restored_pixels.txt`다.
`_suite_final.txt`는 기준선 RED를 포함한 최종 후보 씰 묶음이며 `_restored_smoke.txt`는 원복 후 새 씰 GREEN이다.
초기 `_suite.txt`/`_forward.txt` 오류 로그와 의도한 역검증을 보존했으나 최종 통과 증거로 사용하지 않았다.
전체 작업 트리 diff에는 기존 `LEGENDARY_ITEM_TEMPLATE.md:23` trailing whitespace가 남아 있다.

## 본 트리 미커밋 정리

본 트리의 프레임·overlay·점수 패널·불씨 패널 4개는 후보와 텍스트 SHA-256이 모두 일치한다.
v2 PNG도 기존 후보와 바이트 동일하며 변경하지 않았다. [main_runtime_receipt.json](qa_evidence/ember_scroll_single_window_rev1/main_runtime_receipt.json).
추가로 얹혀 있던 `_draw_window_atmosphere`와 대응 예산/불씨 테스트 기대값은 v1 양쪽 분위기로 복원했다.
새 모드 씰·프레임 테스트 프록시·QA 도구·보고서도 rev1으로 맞췄다.
본 트리의 현재 이름 기대값과 QA의 7-B `VictoryHost.collection_start(1)` 표본 선택은 보존했다.
본 트리 인덱스는 시작 시점과 동일하다. 다른 세션의 동시 작업으로 본 트리 HEAD는
`3f1c030de23e9bd84ba31225062d8bcad6681e88`에서 `7e42055df2c67f78c76b60fe575e6b6b295d3992`로 진행했으며,
이번 세션은 본 트리 커밋·통합·푸시를 실행하지 않았다.
이미 실행 중인 세션은 기존 리소스를 보유할 수 있으므로 새 플레이 세션부터 변경을 확실하게 확인할 수 있다.

## 변경 이유와 프리웜

| 파일 | 이유 |
|---|---|
| `scoreboard_overlay_frame_renderer.gd` | 기본 v1·변환 v2 두 텍스처를 생성 시 준비; `draw(..., ember_transform=false)`와 getter는 참조 선택만 수행 |
| `scoreboard_overlay_renderer.gd` | 기존 `is_ember_victory_transform_active()` 값을 프레임 그리기 전에 한 번 구해 크롬과 판 숨김에 함께 사용 |
| `scoreboard_overlay_score_panel_renderer.gd` | 7-A 이전 코드로 복원: v1 rect·양쪽 분위기·중앙 구분선·붓숫자 크기·감산 위치·득/승 인장 |
| `scoreboard_overlay_ember_panel_renderer.gd` | 7-A 이전 배열·폭·피치·행 오프셋으로 복원; 평소 픽셀 동일 우선 |
| `scoreboard_scroll_single_window_smoke.gd` | 초기의 항상 1창 씰을 모드·실제 생성자 프리웜·v1 복원 검사로 개정 |
| `ember_scoreboard_flame_panel_smoke.gd`, `scoreboard_hwangyeokjeon_scroll_smoke.gd` | 초기 7-A의 좁은 반쪽용 게이트를 기존 v1 계약으로 복원 |
| `feedback14_j1_scoreboard_deduction_presentation_smoke.gd` | 프레임 테스트 프록시가 모드 인자를 전달하도록 갱신 |
| `ember_scoreboard_flame_panel_visual_qa.gd`, wrapper | rev1 기본 QA: 동일 state/timer로 기준선과 후보를 연속 캡처하고 변환 경계를 별도 보존 |
| `prepare_ember_scoreboard_flame_panel_qa.py` | 기준선 불씨 드로어까지 고정하여 후보 코드가 기준선을 오염시키지 않도록 배선 |
| `analyze_scoreboard_scroll_single_window_rev1_qa.py` | 화면 전체 바이트 비교·변환 크롬 마스크·현재 소스 해시 검사와 2배/GIF 증거 |

실제 부트 경로는 `battle_boot_warmup_plan`의 `draw_runtime` 그룹 → `scoreboard_renderer` 생성 → overlay → Frame 생성이다.
크롬 텍스처 로드 단위는 **1 → 2(+1)**이며 생성 후 두 캐시 항목을 실측했다.
상위 부트 컨트롤러 단계 수는 **21 → 21**이다. +1은 새 최상위 부트 단계가 아닌 같은 모듈 생성 단계의 추가 텍스처 로드다.
씰 출력: `SINGLE_WINDOW_REV1_PREWARM chrome_before=1 chrome_after=2 added=1 outer_boot_steps=21 draw_sync_loads=0`.
기존 모듈 키와 Ember 조각 캐시 47스텝은 변경하지 않았다. 새 그림 생성·임포트는 필요하지 않았다.

변환 시작 전 v1, 시작 시점 0초부터 v2이며 0.075/0.15/0.35/1.74초도 캡처했다.
바깥 두루마리 크기·위치는 고정되고 내용 판을 숨기는 상태 전환과 창 교체가 같은 프레임에 일어난다.
경계 캡처를 확인하고 컷 전환을 유지했다. 별도 페이드나 7-B 포락·호스트 수정은 하지 않았다.
`ember_victory_fx_host.gd`는 후보와 본 트리 모두 이번 작업에서 편집하지 않았다.

## 좌표와 자산

평소 반쪽은 `Rect2(board.position + board.size * (x, .305), board.size * (.303, .420))`, x는 좌 .165 / 우 .532이다.
단일 창 헬퍼는 변환 크롬의 정본으로 계속 제공하며 평소 점수 판은 사용하지 않는다.
v2 1601×897 실측 바깥 rect `(407,281,787,346)`, 안쪽 `(414,324,773,263)`.
비율은 각각 각 성분을 `(1601,897)`로 나눈 값이며 최초 후보의 PNG·알파·임포트는 그대로다.
v2 PNG SHA-256: `efdeac2c8f59e203b663e3e56f1d3cd9ebb4fd79e6dbf6aafa3cf486ca50d781`.
마스크 밖 v1=v2 RGBA SHA-256: `6738e483e8f88d6d55b8a21966a107df0cfce810eb0d0cc487196a025df3f311`.

## 캡처와 재현

[증거 루트](qa_evidence/ember_scroll_single_window_rev1)의 `760x750`, `2020x1246`에 각 26장과 receipt/우선순위 기록을 보존한다.
`legacy_round`, `legacy_10_9`, `legacy_minus_reveal`, `legacy_score_mirage`, `legacy_deduction_reveal`,
`ember_5_2`, `ember_7_3_static`, `ember_7_3_burn`, `ember_7_3_settled`마다 `_baseline.png`와 직접 비교한다.
변환은 `transform_before`, `transform_0.000`, `transform_0.075`, `transform_0.150`, `transform_0.350`, `transform_1.740`,
`transform_empty`, `transform_v1_counterfactual`이다.
`pixels/`에 집계, 2배 확대, `transform_boundary.gif`; `reverse_760x750/`에 의도한 항상-v2 역검증 원본을 보존한다.

```powershell
# 격리 트리 godot/에서 실행
py tools/prepare_ember_scoreboard_flame_panel_qa.py --base ad68b4484c7353d028ac92e93c0d522f381a1c3d --old 46c2e872b369951bec5906f89252ebcffd1fe3c7
./tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 760x750 -SkipPerf
./tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 2020x1246 -SkipPerf
py tools/analyze_scoreboard_scroll_single_window_rev1_qa.py --folders <760 output> <2020 output> --output <metrics folder>
```

wrapper는 rev1을 기본 선택하며 초기 v4 보고·캡처는 과거 후보 기록이다.
성능 인과 실험과 전체 nightly는 실행하지 않았다. 최종 착지는 관제탑이 담당한다.
