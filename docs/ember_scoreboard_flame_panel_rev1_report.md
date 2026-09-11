# 불씨 전광판 배치 6 rev1 — 픽셀 반려 수리

기능 합산 **`Smoke summary: PASS=9 FAIL=0 TOTAL=9`**, 실제 wrapper **exit 0**.
새 형태·공통 크기·발광·인장 여백·7점제 픽셀 검증 GREEN. 관제탑 검토용 후보이며 착지는 관제탑 소유입니다.

- 부모 후보: `805df50a85b960b7b92c392b923aee60dee41070`
- 브랜치: `claude/ember-scoreboard-flames-20260911`
- 재사용 워크트리: `D:/claude_tmp/bosspong_v2_gate_45e53995`
- 같은 브랜치에 이어서 커밋합니다. 리베이스·본 트리 편집·통합·푸시는 수행하지 않았습니다.
- 지시서는 본 트리의 `docs/ember_scoreboard_flame_panel_rev1_claude_handoff.md`를 읽기 전용으로 확인했습니다.

## 수정과 소유 경계

`ember_presentation_texture_cache.gd`에 판 전용 `PIECE_FLAME_PANEL`을 추가했습니다.
그리드는 **(cols=3, rows=1, frames=3), cell=160, atlas=480×160**입니다. 가운데 혀의 높이는 고정하고 양옆 높이
0.56~0.65, 기울기 16.7~22.8°의 세 자세를 고정값으로 굽습니다. 본체/심지 모두 세 갈래 채움이며,
심지는 밑동 기준 0.55배, 가장자리 페더는 2~3px입니다. 별도 비트맵 자산·음원·문구는 추가하지 않았습니다.

기존 `PIECE_ROLES` 사다리만 확장했습니다. 전투 부트의
`battle_boot_resource_prewarm_controller.prewarm_runtime_perk_overlay_assets_step`와 지도의
`tower_ascent_flow_renderer.prewarm_boot_assets_step`가 같은 `prewarm_step`을 소비합니다.
스텝당 상한 6144px를 유지하며 새 역할은 480×12=5760px 행 밴드로 **14스텝 추가**,
전체 **9→23스텝**, 베이크 역할 **4→5**입니다. 지시문의 약 13스텝과 달리 정수 행 밴드 때문에 실제 14스텝입니다.
새 부트 소유자·draw 중 베이크는 없습니다.

판 드로어가 패배 측의 `from`을 포함한 양쪽 최대 표시 개수로 크기를 한 번 계산해 전달합니다.
한 줄은 본체 높이 min(0.36H, 폭 맞춤), 두 줄은 0.22H, 줄 간격은 쿼드 높이의 1.05입니다.
양쪽 크기를 늘리거나 줄이는 별도 계산은 제거했습니다.
헤일로는 본체 쿼드의 1.9×1.4, 알파 0.24이며 본체와 같은 위치/회전/증발 알파를 사용합니다.
한지 위 밝기를 위해 편색에 백색 광량을 더하고, 본체의 1.0 심지는 흰색으로 남으며 0.76 본체/0.55 가장자리는 편색을 유지하도록 정점 색을 구성했습니다.
두 줄 그룹은 넓어진 헤일로까지 인장 여백을 피하도록 0.06H 아래에 놓습니다.

타임라인 0.50/0.70/1.00/1.45/1.50초, 이벤트 스냅샷, `draw_context.ember_panel`,
score-panel 위임, 인장/명판/푸터, 7점제 경로, 상단 줄/지도/픽업 소비자, 승리 변환은 유지했습니다.
LOD는 흔들림/일시 FX를 생략하고 본체와 함께 사라지는 기본 헤일로를 유지합니다.

## 형태 씰과 기존 조각 보존

| 프레임 | 55~75% 높이 밴드의 분리 행 | 최대 가로 구간 | 심지 휘도 | 본체 휘도 | 가장자리 4px 최대 알파 |
|---|---:|---:|---:|---:|---:|
| 0 | 10 | 3 | 1.000000 | 0.756863 | 0 |
| 1 | 11 | 3 | 1.000000 | 0.756863 | 0 |
| 2 | 12 | 2 | 1.000000 | 0.756863 | 0 |

밴드의 최소 허용값은 2구간이며 세 프레임 모두 통과했습니다.
[프레임 0 ×4](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/panel_frame_0_4x.png) ·
[프레임 1 ×4](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/panel_frame_1_4x.png) ·
[프레임 2 ×4](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/panel_frame_2_4x.png).
확대본은 160px 셀을 nearest 방식으로 640px로 표시한 RGBA 검토 이미지입니다.

기준 805df50a8의 캐시 스크립트를 QA 전용 무시 경로에 물질화해 양쪽에서 실제 베이크했습니다.
기존 `PIECE_FLAME`의 RGBA+밉맵 바이트 SHA-256은 **기준/후보 동일**합니다.

```text
b5c8ada96ef6253de93f082edb89cb3a1efba57284265fdcebf43c42f2c82000
```

스모크에 이 해시를 고정했습니다. 기존 flame/halo/smoke/spark 베이크와 pickup 드로어의
6개 함수 본문도 기준과 문자 단위 동일함을 확인했습니다. 상단 줄은 기존 930검사로 회귀 확인했습니다.

## 픽셀 판정 5축

실제 windowed Vulkan, Forward Mobile, RTX 5070, native framebuffer,
`content_scale_mode=DISABLED` 캡처입니다. [전체 수치 JSON](qa_evidence/ember_scoreboard_flame_panel_rev1_20260911/pixel_metrics.json).

| 판정 축 | 760×750 | 2020×1246 |
|---|---|---|
| 3갈래 형태 | 위 베이크 3프레임 모두 분리 밴드 통과, 실제 크기 캡처 확인 | 같은 판 전용 3프레임, 실제 크기 캡처 확인 |
| 흰 심지 / 색 몸통 | 심지 휘도 P 0.99199 / B 0.97239; 심지−몸통 0.05241 / 0.10905 | 심지 P 0.99162 / B 0.97195; 차이 0.05273 / 0.10958 |
| 공통 크기 | 7:3 본체 P=B=31px; 5:2 P=B=52px, ≥0.33H (0.36297H) | 7:3 P=B=52px; 5:2 P=B=85px, 0.35730H |
| 한지 위 발광 | 12px 링 휘도 증가 P +0.010168 / B +0.004159 | P +0.013641 / B +0.006760 |
| 기존 7점제 | 기준과 RGBA 다른 픽셀 **0** | **0** |

7:3의 동일 본체 높이는 알파 > 최대 알파의 0.35 기준입니다. 약한 AA 경계까지 포함한 0.04 기준은
760에서 P32/B31px로 1px 반올림 차이가 있으며 2020은 52/52px입니다.
생산 draw 쿼드의 크기는 양쪽 부동소수 값까지 동일합니다.
5:2의 판 대비 비율은 알파 0.04 경계의 최소 본체 높이로 계산했습니다.
휘도는 표시 RGB의 Rec.709 가중합이며, 발광 링은 본체 바깥 유클리드 거리 12px 안쪽의
**같은 종이 픽셀**을 불꽃 제거 캡처와 비교했습니다. 몸통 채도(max RGB−min RGB)는 P/B 각각
760에서 0.14946/0.18736, 2020에서 0.14858/0.18867입니다.

헤일로 포함 최대 배열과 0.85초 FX의 field 바깥 픽셀 **0**,
기존 인장 rect + 3 game-px 여백과 겹친 알파>4 픽셀 **0**입니다.
증발 본체 높이 비율은 760에서 **1.32258**, 2020에서 **1.30769**이며 위로 늘어나고 밑동을 유지합니다.

## 캡처 9종 × 2해상도와 움직임

| 장면 | 760×750 | 2020×1246 |
|---|---|---|
| 보스 패배 0.35 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/boss_loss_0.35.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/boss_loss_0.35.png) |
| 보스 패배 0.60 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/boss_loss_0.60.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/boss_loss_0.60.png) |
| 보스 패배 0.85 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/boss_loss_0.85.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/boss_loss_0.85.png) |
| 보스 패배 1.60 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/boss_loss_1.60.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/boss_loss_1.60.png) |
| 플레이어 패배 0.85 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/player_loss_0.85.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/player_loss_0.85.png) |
| 최대 12:7 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/maximum_12_7.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/maximum_12_7.png) |
| 최종 보스 0개 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/final_empty_boss.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/final_empty_boss.png) |
| 기존 7점제 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/legacy_candidate.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/legacy_candidate.png) |
| 레퍼런스 5:2 | [760×750](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/reference_5_2.png) | [2020×1246](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/reference_5_2.png) |

[760×750 30프레임 GIF](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/evaporation_30_frames.gif) ·
[2020×1246 30프레임 GIF](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/evaporation_30_frames.gif).
각 실행은 전체 캡처 48장 + atlas/프레임 확대 4장을 저장합니다.
48장에는 30프레임 시퀀스, 기준 숫자 화면, 종이 단독/본체 단독/헤일로 포함 계측 캡처가 포함됩니다.
원본 PNG/GIF/로그는 이 후보 워크트리의 `godot/.godot/ember_batch6_rev1/`에 보존하며 커밋에는 넣지 않습니다.

## draw 수와 프레임 비용

| 배치 | 정지 | 정착 후 | 연출 최대 |
|---|---:|---:|---:|
| 보통 7:3 → 7:2 또는 6:3 | 20 | 18 | 28 |
| 최대 12:7 → 12:6 | 38 | 36 | 46 |
| 허용 상한 | 38 | 38 | 50 |

`scoreboard.overlay.score_panel`만 측정했습니다. 각 프로세스에서 **A→B→B→A**,
구간당 121프레임 중 사전 선언한 첫 1프레임을 제외하고 120개를 보존했습니다.
A는 기존 배치와 같은 **6625b3ada 숫자 panel/overlay**, B는 rev1입니다.
해상도별 채택 2회, arm당 **480개**, 동일 timer 시퀀스/renderer/해상도/BelowNormal을 사용했습니다.
입장 시 다른 Godot는 본 트리 editor PID 12064였으며 종료하지 않았습니다.

최종 코드 첫 회차의 2020 프로세스와 하네스 검증이 겹쳤습니다
(QA 로그 14:19:14~14:19:42 UTC, 하네스 14:19:39~14:19:50).
따라서 **첫 회차 두 해상도를 함께 성능 집계에서 격리**했습니다. 픽셀 증거는 유지합니다.
둘째/추가 셋째 회차를 성능 집계에 사용하며, 격리/이전 구현의 raw 샘플도 삭제하지 않았습니다.
분석 도구의 기본 픽셀 입장은 현재 drawer/cache 소스 해시 일치로 결정하며 성능값으로 선택하지 않습니다.

| 버전/해상도 | A 평균 ms | B 평균 ms | B−A ms | B 단일 샘플 최대 ms |
|---|---:|---:|---:|---:|
| 805df50a8 / 760 (이전 보고서) | 0.291704 | 0.334598 | +0.042894 | 이전 raw 보존 |
| rev1 / 760 채택 2회 | 0.282475 | 0.353675 | +0.071200 | 0.728 |
| 805df50a8 / 2020 (이전 보고서) | 0.293094 | 0.341621 | +0.048527 | 이전 raw 보존 |
| rev1 / 2020 채택 2회 | 0.282750 | 0.351392 | +0.068642 | 0.754 |

기존과 같은 **구간 평균 0.5ms 게이트**를 통과했습니다.
개별 샘플은 위 최대값까지 상승했으며, 격리 회차에는 **0.962ms**도 있습니다.
평균 통과를 모든 프레임 0.5ms 이하로 해석하지 않습니다.
이 측정은 실제 panel CPU draw 구간의 비교이며 GPU/present 비용이나 전체 게임 성능의 인과 판정은 아닙니다.

아래는 모든 완료된 rev1 QA 프로세스의 보존 표입니다. 각 링크의 receipt에 120개 배열 전체와
제외 첫 샘플이 있습니다. 순서는 시간순이며 평균 열은 **A / B / B / A (ms)**입니다.

| 실행 | 해상도 | raw receipt (UTC 토큰) | 네 구간 평균 ms | B 최대 ms | 판정 |
|---|---|---|---|---:|---|
| 1 | 760×750 | [20260911140743400](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_1700_20260911140743400/receipt.json) | 0.282692 / 0.344308 / 0.353425 / 0.293233 | 0.569 | 이전 구현 보존 |
| 2 | 760×750 | [20260911141035627](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_49060_20260911141035627/receipt.json) | 0.288592 / 0.355475 / 0.348842 / 0.276275 | 0.547 | 이전 구현 보존 |
| 3 | 760×750 | [20260911141321228](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_15440_20260911141321228/receipt.json) | 0.284050 / 0.357950 / 0.345608 / 0.292308 | 0.573 | 이전 구현 보존 |
| 4 | 2020×1246 | [20260911141345386](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_15440_20260911141345386/receipt.json) | 0.281700 / 0.359750 / 0.356108 / 0.292033 | 0.715 | 이전 구현 보존 |
| 5 | 760×750 | [20260911141505716](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_57124_20260911141505716/receipt.json) | 0.288017 / 0.353767 / 0.355517 / 0.285483 | 0.586 | 이전 구현 보존 |
| 6 | 2020×1246 | [20260911141529059](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_57124_20260911141529059/receipt.json) | 0.292592 / 0.354425 / 0.349125 / 0.280250 | 0.640 | 이전 구현 보존 |
| 7 | 760×750 | [20260911141555985](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_57124_20260911141555985/receipt.json) | 0.285183 / 0.355667 / 0.346592 / 0.277733 | 0.628 | 이전 구현 보존 |
| 8 | 2020×1246 | [20260911141619248](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_57124_20260911141619248/receipt.json) | 0.287308 / 0.358492 / 0.355183 / 0.277783 | 0.619 | 이전 구현 보존 |
| 9 | 760×750 | [20260911141739585](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_9016_20260911141739585/receipt.json) | 0.286000 / 0.344392 / 0.346225 / 0.285258 | 0.610 | 이전 구현 보존 |
| 10 | 760×750 | [20260911141902854](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141902854/receipt.json) | 0.282283 / 0.356275 / 0.367050 / 0.287017 | 0.586 | 픽셀 채택 / perf 격리 |
| 11 | 2020×1246 | [20260911141926152](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_55460_20260911141926152/receipt.json) | 0.280425 / 0.366642 / 0.367158 / 0.284342 | 0.962 | 픽셀 채택 / perf 격리 |
| 12 | 760×750 | [20260911142331917](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_29060_20260911142331917/receipt.json) | 0.290633 / 0.360758 / 0.355417 / 0.280733 | 0.728 | 픽셀·perf 채택 |
| 13 | 2020×1246 | [20260911142354800](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_29060_20260911142354800/receipt.json) | 0.285867 / 0.346492 / 0.351717 / 0.282350 | 0.562 | 픽셀·perf 채택 |
| 14 | 760×750 | [20260911142815896](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_58768_20260911142815896/receipt.json) | 0.276250 / 0.345658 / 0.352867 / 0.282283 | 0.538 | 픽셀·perf 채택 |
| 15 | 2020×1246 | [20260911142838755](../godot/.godot/ember_batch6_rev1/stutter_f_probe_ember_panel_58768_20260911142838755/receipt.json) | 0.287483 / 0.350100 / 0.357258 / 0.275300 | 0.754 | 픽셀·perf 채택 |

## 정·역 및 회귀 게이트

| 검사 | 실제 terminal | wrapper exit |
|---|---|---:|
| 불씨 판 | `ok checks=491 failures=0` | 0 |
| 통화/전광판 | `ok checks=160` | 0 |
| panel budget | `ok` | 0 |
| J1 | `PASS=105 FAIL=0 TOTAL=105`, `ok` | 0 |
| FB24-E | `PASS=44 FAIL=0`, `ok` | 0 |
| focus-side / timing | 각각 `ok` | 0 |
| round presentation | `175 checks`, `ok` (역할 동적 순회 유지) | 0 |
| top-mini row | `ok checks=930` | 0 |
| 위 9종 최종 합산 | `PASS=9 FAIL=0 TOTAL=9`, `All Godot smoke tests passed.` | **0** |
| 기존 물방울 조각으로 형태 검사 | `FAILED checks=490 failures=7`, 세 프레임 분리 밴드 RED | **1, 의도된 RED** |
| 편별 크기 계산 임시 복원 | `FAILED checks=490 failures=20`, 7:3·3:7·12:7·5:2 공통 크기 RED | **1, 의도된 RED** |
| 변경 `.gd` 4개 경고 검사 | `checked 4/4`, `passed with no GDScript warnings` | 0 |
| headless load | `graceful headless shutdown complete`, `Godot headless load check passed.` | 0 |
| 하네스 | `agent harness verification: ok` | 0 |
| CI/pre-push | `FOCUSED_LOCKSTEP_OK CI=477 PRE_PUSH=477 ORDER=equal` | 0 |
| diff / Python·PowerShell AST | 진단 없음 / 2개·1개 통과 | 0 |
| 최종 소스의 Vulkan 픽셀 검사 6회 | `EMBER_PANEL_PIXEL_QA_OK runs=6` | 0 |

[최종 9종 로그](../godot/.godot/ember_batch6_rev1/smoke_final_nine.log) ·
[형태 역방향](../godot/.godot/ember_batch6_rev1/reverse_shape.log) · [크기 역방향](../godot/.godot/ember_batch6_rev1/reverse_size.log) ·
[경고](../godot/.godot/ember_batch6_rev1/warnings_final.log) · [load](../godot/.godot/ember_batch6_rev1/load_final.log) · [하네스](../godot/.godot/ember_batch6_rev1/harness.log).

크기 임시 패치는 apply_patch로 원복하고 최종 9종을 통과했습니다.
형태 역방향은 테스트 전용 `EMBER_PANEL_REVERSE_SHAPE=1`로 기존 조각에 동일 검사를 적용하며 최종 실행은 비활성입니다.
본 트리의 480개 목록은 가져오지 않았고 후보 기준 477개 순서를 유지했습니다. nightly 전체는 미실행입니다.

첫 QA 도구 실행의 잘못된 PackedByteArray 해시 API는 parse exit 1 후 HashingContext로 고쳤습니다.
작업 중 붉은 헤일로의 음수 휘도 차이, 몸통/심지 대비 부족, 최대 헤일로의 인장 여백 겹침을 검출하고 수정했습니다.
이전 캡처와 실패 로그를 보존했습니다. `prepare_...` 실제 실행은 copied=0/reused=406/skipped=1,
headless import 없이 기존 해시 일치 캐시를 재사용했습니다.

이전 배치의 scroll/inventory 기준선 RED와 실전 프로브의 1.75초 checkpoint 한계는
[기존 배치 보고서](ember_scoreboard_flame_panel_batch6_report.md)에 남아 있습니다.
해당 영역은 변경하지 않았고 이번에는 지정 9종만 재실행했습니다. 실전 프로브(waiting 겹침 0프레임)는
지시서가 이미 통과로 지정한 기존 증거를 재사용하며 서브 재개 완료를 새로 주장하지 않습니다.

## 재현과 변경 범위

`godot/`에서 `py -3 -B tools/prepare_ember_scoreboard_flame_panel_qa.py`로 QA 기준 스크립트를 준비하고,
`./tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 760x750`,
동일 명령의 `-Resolution 2020x1246`를 실행합니다.
레인 점유 시 wrapper를 우회하지 않고 대기합니다. wrapper는 `-AllowDuringPlay`,
확인된 BelowNormal, 고유 로그, 분리 APPDATA, finally 복원을 사용합니다.
`py -3 -B tools/analyze_ember_scoreboard_flame_panel_qa.py`가 현재 소스 해시와 일치하는 실행만
픽셀 집계하고 30프레임 GIF를 생성합니다. `--folders <경로>`로 이전/반려 실행을 명시해 재검사할 수 있습니다.

최종 drawer 소스 SHA-256:
`8261a8d8875929e3d4f4d07839ae79b0fc604fe071a3d58e31b1e943c0eced5b`.
캐시 소스:
`31d2a22ebc56d80b912e261ea86c29904b6a842332ca508ac65b42dfee71c6c8`.

정확히 11경로: runtime 2, 기존 smoke 1, 기존 QA/분석/준비/wrapper 도구 4,
architecture/ledger 2, 이 보고서와 계측 JSON 2입니다.
측정 레인은 마지막 자기 Godot 종료를 확인한 뒤 자기 토큰이 일치할 때만 해제했습니다.
