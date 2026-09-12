# 불씨 전광판 배치 7-A 후보 보고

> **현재 규칙은 [7-A rev1 보고](ember_scoreboard_single_window_rev1_report.md)가 우선한다.**
> 아래는 `dee1bdd4d` 최초 후보의 보존 기록이다. 평소 1창·좁은 반쪽·스텝 무변경 규칙은 폐기했고,
> 평소 v1 2창 / 최종 승리 무혼 변환 중 v2 1창으로 개정했다.

브랜치: `codex/ember-scroll-single-window-20260912`.
기준 HEAD: `ad68b4484c7353d028ac92e93c0d522f381a1c3d`(인계 발행 `a4570a570`의 부모).
트리: `C:/codex_gate_trees/m7_viper_73c911437_20260911`.
본 트리 편집·통합·푸시는 수행하지 않았으며 착지는 관제탑 소유다.

## 판정과 범위

**후보 구현과 픽셀 검증은 완료했으나 전체 씰 GREEN 후보는 아니다.**
기존 `scoreboard_hwangyeokjeon_scroll_smoke`의 프리웜 검사 6개가 기준 HEAD에서도 실패한다.
고해상도 붓숫자 아틀라스 1개와 캐릭터 승리 초상화 5개의 프리웜 등록이 없다.
이 등록을 복구하면 인계의 부트 프리웜 스텝 수 무변경 조건을 깨므로 이번 후보에서 수정하지 않았다.
해당 씰을 끄거나 실패를 통과로 바꾸지 않았다.
상위 전체 GREEN 수용은 이 기준선 문제를 별도 처리한 뒤 재검증해야 한다.

v2 inpaint, 창 rect 헬퍼, 양쪽 반쪽 재앵커, 숫자·감산·인장·불씨 포함 검사, 역방향 RED,
CI/프리푸시 목록 등재, 두 해상도 Vulkan 캡처와 v4 픽셀 분석을 이 후보에 포함한다.
7-B의 `ember_victory_fx_host.gd`, 상단 띠, 이름·푸터의 런타임 문구, 새 효과음은 변경하지 않았다.
오래된 씰의 `한미량` 기대값만 현재 이름 소유자의 `미카`에 맞췄으며 제품 문구는 바꾸지 않았다.

## v2와 실측 좌표

런타임: `godot/assets/sprites/hud/round_result_hwangyeokjeon_scroll_imagegen_v2.png`.
같은 폴더에 `_source.png`, `_alpha.png`와 각 `.import`를 함께 보존한다.
v1은 그대로 남아 있다.
기본 생성 도구 `image_gen`으로 v1 inpaint 후 폭만 수정하는 두 번째 편집을 수행했다.
생성 원본 1676×940은 [imagegen_raw.png](qa_evidence/ember_scroll_single_window/imagegen_raw.png)에 그대로 보존했다.
`_source.png`는 이를 1601×897로 정규화한 생성 소스이며, 오프라인 마스크 합성 결과가 `_alpha.png`와 런타임 PNG다.
알파는 v1 그대로이고, 16px 이음 완화는 지정 마스크 내부에만 적용된다.

| 항목 | v2 픽셀 Rect2(x, y, w, h) | 정규화 Rect2 |
|---|---|---|
| 바깥 먹선 | `(407, 281, 787, 346)` | `(407/1601, 281/897, 787/1601, 346/897)` |
| 매듭을 제외한 안쪽 종이 | `(414, 324, 773, 263)` | `(414/1601, 324/897, 773/1601, 263/897)` |
| 플레이어 반쪽 | `(429.460, 324, 359.445, 263)` | 위 픽셀값 / `(1601, 897)` |
| 보스 반쪽 | `(812.095, 324, 359.445, 263)` | 위 픽셀값 / `(1601, 897)` |

바깥선 좌/우/상/하 = `0.254216 / 0.745784 / 0.313266 / 0.698997`이며 요청한 각 변 ±0.02 안이다.
안쪽 rect는 여섯 매듭의 먹선 끝까지 제외한 보수적인 종이 사각형이다.
처음 후보의 y=310..598은 모서리 매듭과 겹쳐 폐기했고 최종 y=324..587로 다시 검증했다.
최종 안쪽 영역의 평균 RGB < 140/255인 먹선 픽셀은 0이다.

`I=get_score_window_inner_rect(board_rect)`를 정본으로 `m=.02*I.width`, `g=.03*I.width`,
`w=(I.width-g)/2-m`을 사용한다.
좌측 시작 x=`I.left+m`, 우측 시작 x=`I.center.x+g/2`, 높이와 y는 I와 같다.
중앙 gap은 원본에서 23.19px이다.
7-B의 창 비율 상수는 착지 시 이 실측 바깥/안쪽 rect에 맞춰야 한다.

중앙 세로선과 꽃잎은 모두 끄고 비트맵의 여섯 매듭만 남겼다.
분위기 레이어는 각 반쪽의 `grow(-6)` 안에 그린다.
득/승 인장은 앞선 반쪽 우상단을 유지한다.
감산의 두 숫자와 잔상은 각 반쪽, 중앙 빼기 기호는 창 중앙, 최종 획득 숫자·장식은 승리 반쪽을 쓴다.

## 게이트 변화

| 검사/계약 | 전 | 후 | 근거 |
|---|---|---|---|
| 5:2 painted 몸체 높이 | ≥.28H | **유지** | 두 해상도 실제 알파 35% bbox 통과 |
| 7:3 두 행 몸체 높이 | ≥.21H | **유지** | 공통 정사각 쿼드·양쪽 같은 크기 유지 |
| painted 정지 draw | 12:7에서 19 | 기존 19 유지, 14:8에서 22 추가 | 최대 불씨 수 확장에 따른 정확한 개수 |
| painted 소멸 draw | ≤50 | **유지** | 14:8도 ≤50 |
| 행수 | `ceil(count/6)` | 1..2행, 14개는 7열×2행 | 세 번째 행이 인장/창을 넘지 않음 |
| 7열 가용 폭·피치 | .95W | .93W | Vulkan 경계 2픽셀 침범을 제거; 6열 이하는 .95W 유지 |
| 두 행 y 오프셋 | .06H | .13H | 실측 매듭 안전 rect에서 인장+3px guard 침범 0 |
| 단일 붓숫자 cap/H | .79..81 | .60..66 | 투명 쿼드 전체와 잔상까지 반쪽 안; 실제 캡처 제공 |
| 두 자리 붓숫자 cap/H | .71..73 | .50..60 | 10:9 쿼드 폭과 먹 번짐 포함 검사 |
| 숫자 1 optical 폭/W | ≥.33 | ≥.24 | 좁은 반쪽의 실제 높이에 맞춘 폭; 확대 캡처 확인 |
| legacy 후보/기준 픽셀 | 전체 동일 | 편집 영역 밖 동일, 안쪽 차이 >0 | 이번 요청 자체가 legacy 판 레이아웃도 변경 |

v4 painted 임계치는 v3 그대로다(몸체·색 차이 허용 4px·소멸 높이 비 >1.05·창 밖/인장 침범 0).
v4 분석 좌표는 런타임 헬퍼가 기록한 `score_half_rects`를 읽는다.
별도 `.165/.532/.303/.420` 상수는 과거 v3 분석 경로에만 남아 있다.
프리웜 캐시 47스텝, 8 baked roles와 legacy flame 해시는 불변이다.
부트 모듈 키·프리웜 플랜·`battle_resources.gd`는 변경하지 않았다.

## 증거와 재현

정/역 씰, 경고, 로드, Vulkan wrapper, 픽셀 분석 로그는 [logs](qa_evidence/ember_scroll_single_window/logs)에 있다.
정방향 새 씰은 마스크·매듭·반쪽·14:8/7:3/1:1/5:2 painted 포함·10:9 숫자·감산 3단계를 검사한다.
v1 헬퍼 임시 복원은 불씨/숫자 포함 검사를 RED로 만들었고, 원복 후 GREEN을 확인했다.
기준선 비교는 HEAD의 overlay/panel/frame/test를 `.godot/ember_batch6/baseline_*`로 물질화해 실행했다.
스모크는 실제 wrapper exit와 terminal summary로 판정했다.

| 최종 검사 | 실제 exit | 결과 |
|---|---|---|
| 관련 7개 씰 묶음 | **1** | `PASS=6 FAIL=1 TOTAL=7`; 기존 두루마리 씰의 기준선 프리웜 누락 6건만 실패 |
| 새 단일 창 씰 | 0 | `checks=784 failures=0` |
| 불씨 나열 씰 | 0 | 7,116 checks; 묶음의 해당 씰 통과 |
| v1 헬퍼 역방향 | **1 (의도한 RED)** | 새 씰 784개 중 647개 실패; 원복 후 exit 0 |
| 터치 `.gd` 경고 스캔 | 0 | 7 scripts; GDScript 경고와 심각 오류 없음 |
| 헤드리스 로드 | 0 | `Godot headless load check passed.` |
| Vulkan 760×750 / 2020×1246 | 각각 0 | 각 68 captures, `EMBER_PANEL_QA_PASS engine_exit=0 priority=BelowNormal` |
| 최종 v4 픽셀 집계 | 0 | `EMBER_PANEL_PIXEL_QA_OK runs=2 failed=[]` |
| 작업 allowlist diff 검사 | 0 | 기존 WIP 제외한 정확한 작업 경로 검사 |
| 전체 diff 검사 | **2 (기존 WIP)** | `LEGENDARY_ITEM_TEMPLATE.md:23` trailing whitespace; 보존 |
| 하네스 검증 | 0 | `agent harness verification: ok` |
| CI/프리푸시 불변 트리 목록 | 0 | 494개 일치; 기존 허용 누락 5개, 새 누락 0, 오류 0 |

최종 판정 로그는 이름에 `_accepted`가 있는 파일이다.
목록 검사 트리는 `3b6470f58924e903b17b8680fc0febcf91debf0e`이며 이후 변경은 보고서·증거 파일뿐이다.
전체 nightly 스모크와 성능 인과 검증은 수행하지 않았다.
5:2 몸체/H 최솟값은 760×750에서 0.379954, 2020×1246에서 0.379346이다.
최대 14:8을 포함한 창 밖 내용물과 인장+3px guard 침범은 모두 0이다.

두 해상도 캡처는 각각 [760×750](qa_evidence/ember_scroll_single_window/760x750)와 [2020×1246](qa_evidence/ember_scroll_single_window/2020x1246)에 있다.
각 폴더의 `receipt.json`은 원본 68개 캡처의 위치·소스 해시·렌더러·프리웜 수를 기록한다.
대표 캡처 목록은 두 폴더에 동일하다.

| 캡처 | 파일 |
|---|---|
| 5:2 가독성 | `reference_5_2.png` |
| 최대 14:8 | `maximum_14_8.png` |
| 7점제 일반 라운드 1:0 | `legacy_candidate.png` |
| 7점제 10:9 숫자 폭 상한 | `legacy_round_10_9.png` |
| 감산 1단계 | `legacy_minus_reveal.png` |
| 감산 2단계 | `legacy_score_mirage.png` |
| 감산 3단계 | `legacy_deduction_reveal.png` |
| 7:3 정지 | `ember_7_3_static.png` |
| 7:3 소멸 시작 후 .35초 | `ember_7_3_burn_0_35.png` |
| 7:3 정착 | `ember_7_3_settled.png` |
| 기존 최종 승리 수렴 | `ember_victory_transform.png` |
| 변환 중 창 비움 | `ember_victory_empty_window.png` |

두 해상도 폴더의 `legacy_candidate_panel_2x.png`, `legacy_round_10_9_panel_2x.png`,
`legacy_deduction_reveal_panel_2x.png`는 동일 Vulkan 캡처의 창 부분을 2배 확대한 숫자 가독성 증거다.

[pixels/pixel_metrics.json](qa_evidence/ember_scroll_single_window/pixels/pixel_metrics.json)에 최종 두 실행의 측정값이 있다.
각 실행 하위 폴더의 `reference_5_2_panel_2x.png`와 `evaporation_30_frames.gif`는 실제 Vulkan 캡처를 확대한/묶은 증거다.
이전 rect 실행은 소스 해시가 다른 중간 결과로 보존되며 최종 집계에는 포함하지 않는다.
정지·소멸·최대 배열, legacy 3단계, 최종 수렴 모두 창 밖 픽셀 0이며 인장+3px guard 겹침도 0이다.
68개 전체 원본은 각 wrapper가 출력한 `.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_*` 폴더에 남아 있다.

주의: QA는 아틀라스를 명시적으로 캐시 로드한다.
따라서 픽셀 통과는 기준선의 실제 부트 등록 누락을 해결했다는 증거가 아니다.
승리 캡처의 빈 초상화 판 역시 그 기준선 문제이며 이 배치에서 감추지 않았다.
관제탑의 최종 육안 수용은 별도이며 이 보고서가 대신하지 않는다.

마스크는 픽셀 중심 기준 x `[.14,.86)`, y `[.28,.75)`로, 정수 영역 x=224..1376 / y=251..672이다.
마스크 밖 RGBA byte SHA-256(v1=v2):
`6738e483e8f88d6d55b8a21966a107df0cfce810eb0d0cc487196a025df3f311`.
마스크 밖 변경 0픽셀, 알파 변경 0픽셀; [mask_receipt.json](qa_evidence/ember_scroll_single_window/mask_receipt.json).
런타임 PNG SHA-256: `efdeac2c8f59e203b663e3e56f1d3cd9ebb4fd79e6dbf6aafa3cf486ca50d781`.
임포트는 격리 scratch 프로젝트에서만 수행했고 3종 sidecar/ctex를 확인했다.
모든 v2 import의 `[params]`는 v1과 동일하다.

재현 명령(격리 트리의 `godot/` 기준):

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/scoreboard_scroll_single_window_smoke.gd','res://tests/ember_scoreboard_flame_panel_smoke.gd','res://tests/scoreboard_hwangyeokjeon_scroll_smoke.gd','res://tests/scoreboard_overlay_renderer_budget_smoke.gd','res://tests/scoreboard_result_focus_side_smoke.gd','res://tests/ember_scoreboard_currency_smoke.gd')
./tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 760x750 -SkipPerf
./tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 2020x1246 -SkipPerf
py ./tools/analyze_ember_scoreboard_flame_panel_qa.py --revision v4 --folders <760 capture folder> <2020 capture folder>
```

실행은 트리당 Godot 1개, 레인 플래그 부재 확인, 고유 로그, BelowNormal 우선순위로 진행했다.
`-SkipPerf`이므로 성능 인과 측정은 수행하지 않았다.
작업 범위 diff 검사는 통과한다.
전체 `git diff --check`는 기존 `LEGENDARY_ITEM_TEMPLATE.md:23`의 trailing whitespace로 실패하며 파일을 보존했다.
기존 296개 변경은 staging 대상에서 제외한다.

## 생성 프롬프트

첫 편집: v1의 x224..1377/y251..672 중앙만 inpaint, 두 창과 꽃잎을 제거하고
전체 이미지 x.25..75/y.30..68의 단일 빈 한지 창, 기존 계열의 얇은 먹선,
네 모서리 및 상하 중앙의 작은 금빛 한국 매듭 6곳, 외부 축·명판·인장·알파 보존,
창 내부 글자·숫자·불꽃·구슬·분할선 없음.
폭 보정 편집: 첫 결과의 x.18..82였던 창을 x.25..75로만 좁히고,
높이·중앙·여섯 매듭 크기·나머지 두루마리·종이 결은 유지하며 지운 자리의 한지 결을 이어 붙인다.
