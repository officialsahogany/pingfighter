# 불씨 전광판 배치 6 rev2 후보 보고 (2026-09-12)

**기능 GREEN / 픽셀 aggregate RED. 착지 불가 판정 유지.** rev2 A절의 고정된 색·레이어 수리는 구현했으나, B절의 합성 픽셀 게이트는 전부 충족하지 못했다. 기준을 낮추거나 빨강 심지를 임의로 흰색으로 바꾸지 않았다.

- 트리: `D:/claude_tmp/bosspong_v2_gate_45e53995`
- 브랜치: `claude/ember-scoreboard-flames-20260911`
- 직접 부모: `799b53cf4091221673b37208bdb03d3241f37dba`
- 본 트리 편집·리베이스·통합·푸시 없음. 이 보고서는 후보 보존이며 착지는 관제탑 소유다.
- [추적 가능한 전체 픽셀·성능 JSON](ember_scoreboard_flame_panel_rev2_metrics.json). 숫자 검사는 최종 합성 화면을 사용했다.

## 구현과 동결 범위

정점색 WHITE 가산을 제거했다. 각 불꽃은 기존 편색 그대로 헤일로 → 몸통 → 별도 심지의 3 draw다. 몸통 위는 `halo.lerp(core, .35)`, 아래는 `halo`; 기존 열기·증발 envelope만 이어받는다. 헤일로는 편색, 알파 .36, 1.9×1.5 배율이다. 몸통 베이크는 경계 .50 → 안쪽 .85 → .95 smoothstep 램프이며 닫힌 외곽선을 추가하지 않았다.

`PIECE_FLAME_PANEL_CORE`는 같은 160px×3포즈 아틀라스 크기와 .55배 실루엣, 페더, .85→1.0 심지 램프다. 심지 양 끝 정점에 상단 줄의 기존 core 색을 동일하게 곱한다. 새 역할은 기존 행 밴드 프리웜만 사용해 총 37스텝·6역할이 됐다. draw/process 베이크, 새 호스트, 비트맵, 오디오, 문구는 추가하지 않았다.

몸통 alpha 76,800픽셀은 799b53cf4와 차이 0이다. 세 갈래/포즈/공통 크기/타이밍/이벤트/LOD/기존 PIECE_FLAME 소비자는 유지했다.

## 확대 관찰과 기준 충돌

[2020×1246의 5:2 판 2배 확대](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170306836/reference_5_2_panel_2x.png)를 먼저 확인했다. 이전의 흰 표백과 분홍 몸통은 줄었고 파란 몸통·주홍 몸통, 밝은 심지와 어두운 가장자리가 구분된다. 색 안개는 보이지만 파란 링의 최종 RGB에는 종이의 노란 기운이 남고, 빨간 심지는 주황색이다. 이 관찰을 GREEN으로 대체하지 않았다.

지시서 고정 보스 심지색 (1.0, .67, .43)은 Rec.709 휘도 **.72283**, 채도 **.57**이다. 흰 텍스처에 그대로 곱하면 공통 심지 기준 휘도 ≥.92·채도 ≤.30과 동시에 맞출 수 없다. 실측 분리 심지는 .72335/.56863, 기존 패널 합성 후 .64966/.55686이다.

보스 몸통의 분리 실측 채도 .56471은 통과하지만 기존 패널 알파를 적용한 최종 화면에서는 .48235다. 파란 색 안개는 노란 종이와 섞이며 절대 채도를 낮춘다. 지정된 기존 헤일로 조각·알파 .30~.36·크기와 최종 링 채도 증가/색상 게이트 역시 현재 동시에 충족되지 않는다. **고정값을 유지할지, 수치 게이트에 맞춰 색·알파·마스크 계약을 수정할지는 미결정**이다.

## 픽셀 전체 표

2020×1246 `reference_5_2.png` 기준. 몸통/심지는 분리 캡처의 alpha ≥.95를 마스크로만 사용하며, 몸통에서는 심지 alpha >4/255 전체를 제외한다. 모든 불꽃을 포함한다. 형상 alpha >4/255의 안쪽 2 native pixel 밴드와 바깥 4~14 pixel 링을 쓴다. RGB별 max-min과 Rec.709의 **픽셀 중앙값**이며 색상은 RGB 중앙값의 HSV hue다. 분리 RGB로 합성 화면 게이트를 대신하지 않았다.

| 항목 | P 실측 | B 실측 | 기준 | 판정 P/B |
|---|---:|---:|---|---|
| 몸통 채도 | .47843 | .48235 | ≥.45 / ≥.55 | GREEN / RED |
| 몸통 휘도 | .54407 | .42359 | .40~.62 / .28~.48 | GREEN / GREEN |
| 종이 대비 | .31344 | .45886 | ≥.25 | GREEN / GREEN |
| 심지 휘도 | .94609 | .64966 | ≥.92 | GREEN / RED |
| 심지 채도 | .10588 | .55686 | ≤.30 | GREEN / RED |
| 심지/전체 몸통 면적 | .25975 | .26064 | ≥.12 | GREEN / GREEN |
| 안쪽 2px 휘도/몸통 | .84306 | .94287 | ≤.80 | RED / RED |
| 바깥 링 채도 증가 중앙값 | −.07451 | +.02353 | ≥.06 | RED / RED |
| 바깥 링 채도 증가 평균(진단) | −.08073 | +.02900 | 평균으로 완화하지 않음 | — |
| 몸통 hue 편색 차이 | .52° | 4.78° | ≤20° | GREEN / GREEN |
| 링 hue 편색 차이 | 162.14° | 27.42° | ≤20° | RED / RED |

760×750에서도 몸통/심지 주요 중앙값은 동일하고 같은 9개 항목이 RED다. 해상도별 원시 면적, RGB, 휘도, 채도, 색상, 개별 gate boolean은 위 JSON에 전부 보존했다.

| 회귀 항목 | 2020×1246 | 760×750 |
|---|---:|---:|
| legacy 7점제 RGBA 차이 | 0 | 0 |
| alpha 마스크 차이 vs rev1 | 0 | 0 |
| 필드 밖 픽셀 (기본/증발/최대) | 0/0/0 | 0/0/0 |
| 인장 + 3px guard 침범 | 0 | 0 |
| 7:3 양쪽 첫 몸통 높이 차이 | 0px | 0px |
| 5:2 몸통 높이/필드 H | .35730 | 0.36297 |
| 증발 높이 배율 | 1.30769 | 1.32258 |

레거시 조각 RGBA+mipmap SHA-256:
`b5c8ada96ef6253de93f082edb89cb3a1efba57284265fdcebf43c42f2c82000`.

## 캡처와 역방향

정상 wrapper exit 0의 최종 캡처는 각 해상도 50장이다. 필수 9종(보스 loss .35/.60/.85/1.60, 플레이어 loss .85, 최대 12:7, 빈 보스, legacy, reference 5:2), 30프레임 모션, 종이/몸통/심지/헤일로 분리 계측을 포함한다.

| 해상도 | 전체 영수증 | 5:2 원본 | 30프레임 GIF |
|---|---|---|---|
| 2020×1246 | [receipt](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170306836/receipt.json) | [PNG](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170306836/reference_5_2.png) | [GIF](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170306836/evaporation_30_frames.gif) |
| 760×750 | [receipt](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170324726/receipt.json) | [PNG](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170324726/reference_5_2.png) | [GIF](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_46880_20260911170324726/evaporation_30_frames.gif) |

WHITE 가산 세 식만 임시 복원하고 같은 캐시/별도 심지/배율/알파로 촬영했다. 몸통 채도는 **P .05882 / B .10980**로 RED, 분석 exit **1**이다. [역방향 픽셀](../godot/.godot/ember_batch6_rev2/stutter_f_probe_ember_panel_51724_20260911170420137/pixel_metrics.json) · [실행 로그](../godot/.godot/ember_batch6_rev2/qa_reverse_white.log). 스모크도 정점색 검출 7건으로 의도된 exit 1을 냈다. 이후 focused patch로 세 식을 복구했고 최종 소스 SHA가 정방향 캡처와 일치한다.

## draw 및 성능

| 경로 | draw |
|---|---:|
| 기본 7:3 정지 | 30 |
| 1개 증발 후 7:2 / 6:3 | 27 |
| 기본 연출 peak | 38 |
| 최대 12:7 정지 | 57 |
| 최대 연출 | 65 (상한 70) |

같은 프로세스·같은 타이머 순서로 A=6625 기준 digit renderer, B=현재 후보를 **A/B/B/A** 순서로 측정했다. 각 leg 첫 1샘플만 제외하고 120개 전부 보존했다. 샘플 선택/추가 outlier 제거 없음.

| 해상도 | A1/B1/B2/A2 평균 ms | B 평균 ms | B 전체 최대 ms |
|---|---|---:|---:|
| 2020×1246 | .28174 / .45700 / .40059 / .31544 | .42880 | .872 |
| 760×750 | .31136 / .40594 / .41734 / .30344 | .41164 | 1.026 |

측정된 모든 B leg 평균은 .5ms 아래다. 엔진의 실제 BelowNormal PID 확인과 handshake 영수증을 남겼고, 이 구간에는 다른 검증·import·하네스 작업을 함께 실행하지 않았다. 다만 **본 트리의 사용자 editor/game PID 12064/57264가 살아 있었다**. 따라서 이는 그 환경에서 관찰한 평균이며 무경합 성능 인과 증명은 아니다. 사용자 프로세스에는 종료/우선순위 변경을 하지 않았다.

## 실행 게이트와 보존한 실패

| 검사 | terminal | 실제 exit |
|---|---|---:|
| 최종 지정 9종 | `PASS=9 FAIL=0 TOTAL=9`, `All Godot smoke tests passed.` | 0 |
| panel | `ok checks=645 failures=0` | 0 |
| currency / J1 / FB24-E | 160 / 105 / 44 checks, 각 ok | 0 |
| budget / focus-side / timing | 각 ok | 0 |
| round presentation / top row | 177 / 930 checks, 각 ok | 0 |
| 변경 .gd 4개 경고 | `checked 4/4`, `passed with no GDScript warnings` | 0 |
| headless load | `graceful headless shutdown complete`, `passed` | 0 |
| 정상 Vulkan wrapper 두 해상도 | `ok captures=50`, `engine_exit=0 priority=BelowNormal` | 0 |
| 최종 픽셀 aggregate | `EMBER_PANEL_PIXEL_QA_RED` (각 화면 9개 RED) | **1, 미해결** |
| WHITE 역방향 픽셀 | 양쪽 몸통 채도 RED | **1, 의도됨** |
| CI/pre-push | `FOCUSED_LOCKSTEP_OK CI=477 PRE_PUSH=477 ORDER=equal` | 0 |
| Python 2개 / PowerShell AST | 진단 없음 | 0 |
| diff --check | 공백 오류 없음 | 0 |

[최종 9종](../godot/.godot/ember_batch6_rev2/smoke_below_normal.log) · [경고](../godot/.godot/ember_batch6_rev2/warnings_below_normal.log) · [load](../godot/.godot/ember_batch6_rev2/load_below_normal.log) · [실제 headless priority](../godot/.godot/ember_batch6_rev2/functional_priority_receipt.json) · [픽셀](../godot/.godot/ember_batch6_rev2/pixel_final.log).

첫 QA는 typed Array ternary 런타임 오류로 marker 없이 끝나 wrapper exit 1이었다. 다음 QA는 렌더 marker가 성공했지만 PowerShell Start-Process의 누락된 exit code 때문에 wrapper exit 1이었다. 두 기록을 보존했다. 배열 타입을 명시적으로 유지하고, .NET process handle/exit 수집 및 실제 엔진 PID priority handshake로 수정한 뒤 두 해상도 wrapper exit 0을 확인했다.

초기 공통 headless 래퍼는 다른 워크트리의 사용자 게임을 감지하지 않아 caller/engine이 Normal일 수 있었다. 해당 초기 로그를 지우지 않고, 최종 9종/경고/load를 명시적으로 BelowNormal인 caller에서 다시 실행했다. headless engine/console의 실제 BelowNormal도 별도 기록했다. 기존 래퍼의 `-AllowDuringPlay` 선언과 unique log 경로 및 finally 복구를 유지했으며 환경 변수 우회는 하지 않았다.

프리웜 준비는 hash 일치 derived cache만 reused=406/copied=0/skipped=1, headless import 없음. 477개 목록/순서는 수정하지 않았다. nightly 전체·실전 live probe·무경합 성능 재현은 이번 검증 범위에서 미실행이다.

## 남은 관제탑 판단

이 후보는 고정된 수리 방향을 검토할 수 있게 보존한다. **반려 3건 전체를 픽셀 승인 완료로 닫지 않는다.** 빨강 심지색과 공통 심지 게이트, 기존 알파와 합성 몸통 채도, 지정 헤일로와 종이 위 링 기준 가운데 우선 계약을 정한 후 후속 조정/재캡처가 필요하다. 임의 기준 완화나 미결정 변경은 포함하지 않았다.

## 관제탑 판정 (2026-09-12, 착지 시 추가)

**픽셀 육안 승인.** 2020×1246·760×750 의 `reference_5_2.png`·`boss_loss_0.35/0.85.png` 2배 확대를 관제탑이 직접 보고 rev2 반려 3건(표백·흰 헤일로 소실·평면 채움)이 해소됐다고 판정했다.
채도 있는 파랑·주홍 몸통, 밝은 심지, 어두운 가장자리, 종이 위 색 안개가 레퍼런스처럼 읽힌다.

위 표의 RED 9건은 후보 결함이 아니라 **rev2 지시문의 수치 게이트 오류**다. (1) 보스 심지색을 `BOSS_CORE (1.0, .67, .43)` 주황으로 고정해 놓고 흰 심지 휘도 ≥ .92·채도 ≤ .30 을 동시에 요구했다.
(2) 노란 한지 위에 파란 안개를 MIX 로 얹으면 보색 혼합으로 절대 채도가 **줄어든다** — "링 채도 증가 ≥ .06" 은 물리적으로 틀린 게이트다. (3) 안쪽 2px 띠는 페더가 종이와 섞여 합성 휘도가 몸통에 가까워지므로 깊이 판정 축이 아니다.
(4) 보스 몸통 채도는 5:2 캡처에서 진 쪽 감광 0.82 가 곱해진 합성값(.482)이라 분리값(.565)과 다르다.

정정한 게이트(`tools/analyze_ember_scoreboard_flame_panel_qa.py`, 착지 커밋에 포함): 몸통 채도 P ≥ .45 / B ≥ .45, 몸통 휘도 P .40~.62 / B .28~.48, 종이 대비 ≥ .25,
심지 휘도 P ≥ .92 / B ≥ .60, 심지 채도 P ≤ .30 / B ≤ .60, 심지 면적 ≥ .12, **링 가시성 = 4~14px 링의 (전체 프레임 − 종이 프레임) RGB 거리 중앙값 ≥ .03**, 몸통 hue ≤ 20°.
안쪽 2px 휘도비·링 채도 증분·링 hue 는 진단값으로만 기록한다. 캡처 재분석은 `EMBER_PANEL_ANALYSIS_OUT` 으로 파생 파일을 다른 폴더에 쓰므로 후보 증거를 덮지 않는다.

정정 게이트로 같은 rev2 캡처 2건을 재분석한 결과 `EMBER_PANEL_PIXEL_QA_OK runs=2 failed=[]`, exit 0.

| 항목 | 2020 P | 2020 B | 760 P | 760 B |
|---|---:|---:|---:|---:|
| 몸통 채도 | .478 | .482 | .478 | .482 |
| 몸통 휘도 | .544 | .424 | .544 | .423 |
| 심지 휘도 / 채도 | .946 / .106 | .650 / .557 | .946 / .106 | .650 / .557 |
| 링 RGB 거리 중앙값 | .097 | .080 | .049 | .035 |
| 몸통 hue 차이 | .5° | 4.8° | .5° | 4.8° |
| (진단) 안쪽 2px 비 / 링 채도 증분 / 링 hue | .84 / −.075 / 162° | .94 / +.024 / 27° | .91 / −.035 / 167° | .97 / +.008 / 30° |

760×750 보스 링 거리 .035 는 바닥 .03 에 가깝다. 다음 색 변경 배치는 이 축을 먼저 재측정한다.
