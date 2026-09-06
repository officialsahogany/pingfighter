# 배치 F 수정3 — 토큰 독점 레인 재측정 (2026-09-06)

요청된 독점 재측정 완료. **배치 F 수정3 전체 수용 FAIL**이다.
정본 AFTER 두 레그 모두 <15%는 S4만 충족했고, S1/S2/S3 및 F4 잔여 2개와 F5가 미달이다.
H2 이번 단독 1회 PASS, F1 31종 ≤4ms PASS, 첫 접촉 정리 개선은 교차 반복에서 재현됐다.
사용자 실플레이 GREEN은 없다. 이전 결과/후보는 `stutter_audit_0902_f_rev3_followup_20260906.md`를 따른다.
이번 순서는 사용자 지시대로 H2 단독 1회 → 대기열 3(타원) → 4(접촉/진입) →
5(S1~4 정본/F1/F8)이다. 유효 FAIL을 재시도로 대체하지 않으며, 침입/오류 레그는
무효로 분리하고 명령줄을 보존한다.

## 소스와 BEFORE 유효성

- H2/타원 측정은 런타임 `b1d483fd7`, 문서 포함 후보 HEAD `881289531`이다.
  타원 철회 후 접촉·진입·정본·F1의 고정 런타임은 **58ef944c5**다.
- gate `D:/codex_tmp/bosspong_g_gate_4e6817c99`는 6eda3b726 위에 후보 오버레이가 있다.
  최초 오버레이 0 BEFORE와 현재 후보를 혼동하지 않는다. `battle_resources.gd`는 기준과 같다.
- 관제탑의 `e8b46383f`는 `tests/tower_training_timing_judgment_smoke.gd`의
  retired `KEY_TRAINING_STORAGE_RUN_LIMIT` 참조 1개를 `...NODE_LIMIT`로 바꾼 테스트 수정이다.
- `61ea208f2`는 `tools/assert_no_interactive_godot_game.ps1`에 실행 전 레인 검사만 추가한다.
  두 커밋의 diff를 확인했으며 생산 `.gd`, 자산, 프로젝트 설정, 프레임 profiler 변경은 없다.
  **기존 6eda3b726 BEFORE는 유효하다.** 이 두 커밋 때문에 원본 BEFORE를 다시 수집하지 않는다.
- 새 전/후 교차의 before는 후보 correctness 수리를 유지하고 각 manifest에 명시한
  reverse만 켠 대조군이다. 원본 HEAD BEFORE라고 부르지 않는다.

## 레인 프로토콜

15:51:26 KST, 랜덤 토큰을 비어 있지 않은
`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`에 원자적으로 생성했다.
각 소유 셸은 같은 `PINGFIGHTER_MEASUREMENT_LANE_TOKEN`을 자식에게 상속한다.
관제탑 guard의 소유 토큰 허용/토큰 없는 호출 차단을 실제 호출로 확인했다.
토큰 원문은 보고서에 복제하지 않고 로컬 소유자/실행 receipt에 보존한다.

예약 시 이미 시작된 main 임포트 3216/43908과 호란 QA 22480/1628은 자연 종료를 기다렸다.
이것들은 측정 시작 전 프로세스이며 침입 레그로 세지 않는다. 실제 Godot 0 확인 시각부터
측정 창을 기록한다. 종료 시 소유 프로세스 0을 확인하고 플래그를 삭제한다.

증거 루트: `D:/tmp/stutter_audit_0902/f_rev3_6eda3b726_20260906`.
예약/토큰 소유: `lane_guarded_owner.json`.

## H2 단독 1회

실제 측정 창 시작 **15:55:15.039 KST**, H2 종료 **15:55:46.044**.
`lane_guarded_1_h2_run.json`: wrapper exit **0**, companion before/during **0**.
`lane_guarded_1_h2_stdout.log`: `stutter_h_rev2_transition_smoke: ok failures=0`,
`Smoke summary: PASS=1 FAIL=0 TOTAL=1`, terminal 확인. **이번 단독 H2 PASS**.
표준 wrapper의 중간 helper를 포함한 부모 체인을 수집했으며 종료 코드 handle을 유지했다.
이전 139/175단언 RED와 오염된 118단언 레그는 보존한다. 단독 PASS만으로 이전 실패의
원인을 외부 프로세스라고 확정하거나 원본 RED를 삭제하지 않는다.

## 대기열 3/4/5

### 3 — 타원 후보 제외

`lane_guarded_draw_before1 / after1 / before2 / after2.log`, 15:56–15:58 KST.
네 레그 engine/wrapper 0, serious 0, companion 0, 표본 시작 전 BelowNormal PID 입장 확인.
760×750 실제/논리 해상도, 18장 × 3 비교 **54쌍 RGBA 차이 0**.
`lane_guarded_draw_comparison.json`에 전체 값과 route 호출 수를 보존했다.

p95(usec), 각 칸은 before → after, 두 번 교차:

| 장면 | 1차 | 2차 |
|---|---:|---:|
| S2 72 pose0 | 1045 → 1487 | 914 → 920 |
| S2 72 pose1 | 1157 → 1032 | 970 → 969 |
| S2 72 pose2 | 1124 → 1012 | 1134 → 805 |
| S2 90 pose0 | 988 → 1532 | 1101 → 1120 |
| S2 90 pose1 | 856 → 1075 | 1488 → 1243 |
| S2 90 pose2 | 1117 → 1182 | 1042 → 1106 |
| S2 144 pose0 | 746 → 798 | 847 → 940 |
| S2 144 pose1 | 810 → 931 | 923 → 950 |
| S2 144 pose2 | 798 → 730 | 791 → 1117 |
| S3 72 pose0 | 1139 → 1043 | 1407 → 1966 |
| S3 72 pose1 | 636 → 689 | 817 → 1094 |
| S3 72 pose2 | 1157 → 1235 | 1260 → 1510 |
| S3 90 pose0 | 692 → 855 | 798 → 896 |
| S3 90 pose1 | 649 → 884 | 842 → 919 |
| S3 90 pose2 | 1038 → 1296 | 1300 → 1528 |
| S3 144 pose0 | 970 → 1014 | 1392 → 1184 |
| S3 144 pose1 | 586 → 826 | 632 → 590 |
| S3 144 pose2 | 1371 → 1070 | 1222 → 1033 |

18개 중 두 번 모두 악화 10, 두 번 모두 개선 3, 방향 혼합 5다.
픽셀 동일성과 별도로 **타원 topology 후보 b28ad042d는 최종 조합에서 제외**한다.
`codex/stutter-f-ellipse-experiment-20260906`를 881289531에 보존하고,
기존 renderer 두 파일과 소유권 항목을 좁은 후속 패치로 되돌렸다. 새 helper/UID도 제거했다.
과거 커밋/증거를 재작성하지 않는다. 실험 전용 draw 도구는 최종 트리에서 잘못된
대조군을 수집하지 않도록 보존 브랜치가 필요하다고 명시적으로 실패한다.

이후 접촉/진입/정본은 기존 타원 그리기를 사용한다. canonical 대조 플래그는
소유 texture 검사·companion 정리·scoreboard dispatch·ID 정규화의 **4개**이며,
철회된 ellipse reverse는 새 manifest에서 제거했다.

### 4/5 — 접촉·진입·정본·F1

타원 제외 후 후보 `58ef944c5`. 통합 경고 30경로 단일 호출과 headless load PASS:
`ellipse_retired_all_warning.log`, `ellipse_retired_load.log`.

#### F6 첫 접촉 교차

`lane_guarded_contact_manifest.json`, wrapper PID prefix 19080.
네 레그 모두 engine/wrapper 0, serious/companion 0, BelowNormal 입장 확인,
실제 서브 뒤 메인 physics가 contact_count=1을 처리했다.
`lane_guarded_contact_summary.json`과 각 case의 samples/frame ring을 보존했다.

| 레그 | release_control ms | companion 전체 ms | 관측 physics max ms | case suffix |
|---|---:|---:|---:|---|
| BEFORE 1 | 16.877 | 17.470 | 24.199 | `070443903` |
| AFTER 1 | 0.010 | 0.498 | 7.188 | `070553368` |
| BEFORE 2 | 16.371 | 16.939 | 24.409 | `070708520` |
| AFTER 2 | 0.009 | 0.518 | 6.944 | `070844932` |

수정된 축은 `STUTTER_F_COMPANION_COLD_CLEANUP_REVERSE` 하나이며 양쪽 계측 플래그가 같다.
따라서 **존재하지 않는 Stage 1 whip 생성 제거의 첫 접촉 구간 개선이 교차 반복에서 재현**됐다.
active whip/공/게이지/권위 RNG 동일성 및 역검증 RED는 앞선 smoke 증거와 함께 판단한다.
이 진단 표를 S1~4 정본 더블링 합격이나 사용자 실플레이 합격으로 승격하지 않는다.

#### F4 잔여 진입 4개

`lane_guarded_entry_manifest.json` / `lane_guarded_entry_summary.json`,
16레그 전부 engine/wrapper 0, serious/companion 0, BelowNormal 입장 확인.
아래 값은 `samples`의 **playable 이후 첫 5초** max(ms)다.
각 AFTER가 physics ≤8ms 및 draw ≤12ms를 모두 만족해야 한다.

| 진입 | BEFORE1 physics/draw | AFTER1 physics/draw | BEFORE2 physics/draw | AFTER2 physics/draw | 두 AFTER 판정 |
|---|---:|---:|---:|---:|---|
| 1→2 | 6.142 / 10.865 | 5.028 / 10.404 | 6.391 / 10.821 | 5.343 / 10.245 | PASS |
| 2→3 | 9.007 / 8.483 | 5.209 / 7.803 | 7.735 / 8.149 | 7.256 / 9.321 | PASS |
| 4→5 | 6.744 / 8.122 | 4.984 / **12.023** | 6.374 / 12.157 | 5.396 / 8.242 | FAIL(draw) |
| 5→6 | 6.124 / 9.545 | 6.455 / 7.588 | 5.022 / 10.677 | **8.283** / 11.746 | FAIL(physics) |

허용폭을 넓히거나 유효 초과 레그를 새 PASS로 대체하지 않는다. 따라서 **F4 전체 FAIL**.
별도 `transition_samples`의 playable 전 loading step.6 max(ms):

| 진입 | BEFORE1 → AFTER1 | BEFORE2 → AFTER2 |
|---|---:|---:|
| 1→2 | 90.721 → 8.970 | 9.487 → 0.852 |
| 2→3 | 78.380 → 8.578 | 10.142 → 15.227 |
| 4→5 | 13.121 → 0.890 | 0.601 → 0.654 |
| 5→6 | 13.978 → 0.847 | 0.842 → 0.934 |

1→2 step.6만 두 쌍 모두 낮아졌다. 다른 세 진입의 step.6 개선은 반복 일관성이 없다.
이 값을 첫 5초 physics/draw에 섞거나 로딩 정지 전부 해결로 표현하지 않는다.
접촉이 없어서 `release_control` 라벨이 없는 레그는 미관측이며 0ms가 아니다.

잔여 초과의 동일 frame/tick 연결은 `lane_guarded_entry_residuals.json`에 보존했다.
4→5 AFTER1은 frame **341** / draw **12.023ms** / physics 1tick이다.
그 구간 pillar scene **7.621ms**, 그 안의 stage1 pillar UI renderer **6.921ms**가 관측됐다.
인접 frame 338~344와 모든 하위 라벨을 보존했으며 더 세분화한 역검증은 아직 없다.
5→6 AFTER2는 frame **229**, tick **256**의 **8.283ms**다.
같은 프레임 2tick 합계 15.928ms 중 flow_update 합계 14.184ms이고,
lingpet 3.587 / player 2.929 / ball 2.675ms는 두 tick 합계다.
frame 227부터 2tick, 228~231 더블링, 232에서 1tick으로 돌아온 시퀀스를 기록했다.
이 합계를 한 tick의 비용으로 부르거나 이 순위만으로 catch-up 최초 원인을 확정하지 않는다.

#### 정본 측정 소스 고정

타원 철회 후 런타임 HEAD **58ef944c5**, 34개 변경 경로의 후보/gate LF 정규화 내용 일치,
`battle_resources.gd` 기준 동일, 후보 index clean을 확인했다.
`lane_guarded_58ef_precanonical_source_manifest.json`에 양쪽 SHA256을 기록했다.
4개 도구 파일의 바이트 차이는 CRLF/LF뿐이다. 정본/F1 동안 생산 소스를 바꾸지 않는다.

## 정본 S1~4 최종 교차

각 레그 120초, 기본 smasher 반복 서브 fixture, LOG/SAMPLES=1·DETAIL/RING=0.
분모는 playfield n≥100인 2초 창, 분자는 해당 창의 delta max≥27.776ms다.
프레임 비율로 바꾸어 부르지 않는다. BEFORE는 선언한 reverse 4개를 켠 대조군이다.

| Stage | BEFORE1 | AFTER1 | BEFORE2 | AFTER2 | 두 AFTER 판정 |
|---|---:|---:|---:|---:|---|
| S1 | 16/59 (27.1%) | 5/59 (8.5%) | 4/59 (6.8%) | 13/59 (22.0%) | FAIL |
| S2 | 22/59 (37.3%) | 26/59 (44.1%) | 14/59 (23.7%) | 16/59 (27.1%) | FAIL |
| S3 | 21/59 (35.6%) | 10/59 (16.9%) | 1/59 (1.7%) | 4/59 (6.8%) | FAIL |
| S4 | 10/59 (16.9%) | 3/59 (5.1%) | 1/59 (1.7%) | 8/59 (13.6%) | PASS |

**S1~4 수용 기준 FAIL.** S4의 두 AFTER만 <15%를 만족했다.
S1/S3/S4의 전·후 방향은 두 쌍에서 뒤집혔고, S2는 두 쌍 모두 AFTER가 높았다.
따라서 어느 스테이지도 이번 조합의 정본 더블링 개선을 주장하지 않는다.
S2의 반복 악화는 관측 사실이며, reverse 4개 중 어느 수리의 영향인지는 분리되지 않았다.
후보 조합 전체를 전투 성능 GREEN으로 착지 요청하지 않는다.

### F8 범위 분리

≥250ms 열은 비-delta 컴포넌트가 한 번 이상 초과한 고유 로그 창 수다.
중첩 라벨 합계나 독립 정지 횟수가 아니다. 미관측 Boundary를 0으로 보간하지 않는다.

| Stage/leg | canonical n<100 | Boundary proc max ms | canonical ≥250ms 창 | boot 포함 ≥250ms 창 | intro canonical/whole max ms |
|---|---:|---:|---:|---:|---:|
| S1 before1 | 0 | unobserved | 0 | 1 | 0.732 / 550.978 |
| S1 after1 | 0 | unobserved | 0 | 1 | 0.577 / 279.404 |
| S1 before2 | 0 | unobserved | 0 | 1 | 116.697 / 754.267 |
| S1 after2 | 0 | unobserved | 0 | 0 | 0.785 / 129.346 |
| S2 before1 | 0 | unobserved | 0 | 1 | 0.296 / 666.558 |
| S2 after1 | 0 | unobserved | 0 | 2 | 0.320 / 538.684 |
| S2 before2 | 0 | unobserved | 0 | 2 | 0.237 / 566.447 |
| S2 after2 | 0 | unobserved | 0 | 2 | 0.306 / 550.607 |
| S3 before1 | 0 | unobserved | 0 | 1 | 0.392 / 342.557 |
| S3 after1 | 0 | unobserved | 0 | 1 | 0.336 / 409.592 |
| S3 before2 | 0 | unobserved | 0 | 1 | 0.447 / 440.864 |
| S3 after2 | 0 | unobserved | 0 | 3 | 0.406 / 721.382 |
| S4 before1 | 0 | unobserved | 0 | 0 | 0.636 / 224.980 |
| S4 after1 | 0 | unobserved | 0 | 0 | 0.396 / 130.380 |
| S4 before2 | 0 | unobserved | 0 | 0 | 0.360 / 159.051 |
| S4 after2 | 0 | unobserved | 0 | 1 | 0.237 / 337.180 |

### AFTER 컴포넌트 max (canonical 120초, ms)

각 값은 AFTER 2개에서 관측한 최댓값이다. `unobserved`는 합격 또는 0ms가 아니다.
윈도우 max는 프레임별 p95의 대체 지표가 아니다.

이 fixture는 매치 종료 전에 점수를 되돌려 반복 서브하므로, 활성 보상 카드나 클리어 연출의
수용 시험이 아니다. `tower_reward_pick`의 낮은 관측치는 (b) 활성 카드 p95 합격 근거가 아니다.
S2 playfield **13.129ms**, S3 **8.114ms**로 F5의 단일 하위 컴포넌트 max ≤8ms도 FAIL이다.
최종 120초 정본의 프레임별 draw p95는 DETAIL/RING=0이므로 여기서 산출하지 않는다.

| Component | S1 | S2 | S3 | S4 |
|---|---:|---:|---:|---:|
| `physics.items.active_runtime` | 1.772 | 1.793 | 1.862 | 3.025 |
| `physics.scoreboard_result.victory_presentation` | unobserved | unobserved | unobserved | unobserved |
| `draw.scene.tower_reward_pick` | 0.508 | 0.038 | 0.090 | 0.239 |
| `physics.lingpet.prewarm_step` | unobserved | unobserved | unobserved | unobserved |
| `process.frame.stage_transition_loading.step.6` | unobserved | unobserved | unobserved | unobserved |
| `draw.pillar_overlay.hud` | unobserved | unobserved | unobserved | unobserved |
| `draw.scene.playfield` | 6.116 | 13.129 | 8.114 | 7.508 |
| `draw.scene.pillar_scene` | 5.994 | 6.254 | 0.829 | 0.571 |
| `draw.scene.post_pillar_hud` | 1.775 | 6.089 | 1.006 | 1.750 |
| `physics.update_driver.flow_update` | 10.910 | 8.524 | 10.200 | 9.303 |
| `process.frame.intro` | 0.785 | 0.320 | 0.406 | 0.396 |

### 정본 원본 case

| Stage/leg | case suffix | valid |
|---|---|---|
| S1 before1 | `13240_20260906072458945` | True |
| S1 after1 | `13240_20260906072727184` | True |
| S1 before2 | `13240_20260906072955680` | True |
| S1 after2 | `13240_20260906073229735` | True |
| S2 before1 | `13240_20260906073501744` | True |
| S2 after1 | `13240_20260906073732327` | True |
| S2 before2 | `13240_20260906074002152` | True |
| S2 after2 | `13240_20260906074231449` | True |
| S3 before1 | `13240_20260906074500968` | True |
| S3 after1 | `13240_20260906074734882` | True |
| S3 before2 | `13240_20260906075003144` | True |
| S3 after2 | `13240_20260906075231762` | True |
| S4 before1 | `13240_20260906075507166` | True |
| S4 after1 | `13240_20260906075736442` | True |
| S4 before2 | `13240_20260906080005198` | True |
| S4 after2 | `13240_20260906080233663` | True |

## F1 최종 31종

**31/31 PASS**, wrapper/engine 0, serious/companion 0, BelowNormal 입장 확인.
최대는 `elixir_of_mastery`의 active runtime **2.920ms**, 첫 leaf **2.536ms**다.
`lane_guarded_f1_items_summary.json`에 전체 판정과 원본 로그 SHA256을 보존했다.
이번 표는 최종 조합의 첫 사용 유지 확인이다. 기존 대성영단 `common_bulk_up` 결과 동일성
수리를 성능 숫자로 대체하지 않으며, 허용폭을 늘리거나 프리웜을 첫 사용으로 미루지 않았다.
최종 소스 manifest는 `lane_guarded_58ef_pref1_source_manifest.json`이며
정본 이후에도 34경로 LF 내용 일치/`battle_resources.gd` 기준 동일을 재확인했다.
`lane_guarded_f1_items_source.json`에 reverse 4개와 texture diagnostic=0을 명시했다.
카탈로그의 smasher 획득 가능 31종을 새 프로세스에서 실제 grant/KEY_1/소비 완료로 관측한다.
각 첫 호출 leaf와 `physics.items.active_runtime` 전체 max 모두 ≤4ms가 필요하다.

| item | activation max ms | active runtime max ms | gate | case suffix |
|---|---:|---:|---|---|
| `gauge_charge` | 0.144 | 0.798 | PASS | `41812_20260906080701198` |
| `lingpet_spirit_water` | 0.459 | 0.884 | PASS | `41812_20260906080731752` |
| `lingpet_egg` | 0.409 | 0.829 | PASS | `41812_20260906080803019` |
| `life_elixir` | 0.149 | 0.519 | PASS | `41812_20260906080834293` |
| `vitamin_pill` | 0.144 | 0.507 | PASS | `41812_20260906080905155` |
| `aipill` | 0.106 | 2.035 | PASS | `41812_20260906080935429` |
| `pandora_box` | 0.086 | 1.725 | PASS | `41812_20260906081005273` |
| `mystic_dice` | 0.241 | 0.605 | PASS | `41812_20260906081035531` |
| `grenade` | 0.202 | 0.584 | PASS | `41812_20260906081105639` |
| `flare` | 0.138 | 0.518 | PASS | `41812_20260906081135647` |
| `tear_gas` | 0.174 | 0.575 | PASS | `41812_20260906081205717` |
| `dynamite` | 0.187 | 0.567 | PASS | `41812_20260906081235647` |
| `molotov` | 0.191 | 0.573 | PASS | `41812_20260906081305465` |
| `stopwatch` | 0.183 | 0.559 | PASS | `41812_20260906081335563` |
| `magnet_field` | 0.155 | 0.534 | PASS | `41812_20260906081405951` |
| `long_boost` | 0.171 | 0.573 | PASS | `41812_20260906081436402` |
| `regeneration_potion` | 0.286 | 0.864 | PASS | `41812_20260906081506562` |
| `holy_barrier` | 0.141 | 0.521 | PASS | `41812_20260906081536821` |
| `dash_boost` | 0.155 | 0.573 | PASS | `41812_20260906081606827` |
| `wall` | 0.179 | 0.603 | PASS | `41812_20260906081637095` |
| `trampoline` | 0.129 | 0.553 | PASS | `41812_20260906081706752` |
| `campfire` | 0.130 | 0.510 | PASS | `41812_20260906081736692` |
| `boomerang` | 0.203 | 0.572 | PASS | `41812_20260906081806356` |
| `banana` | 0.191 | 0.623 | PASS | `41812_20260906081836208` |
| `soap` | 0.193 | 0.593 | PASS | `41812_20260906081906046` |
| `spider_mine` | 0.119 | 0.626 | PASS | `41812_20260906081936144` |
| `elixir_of_mastery` | 2.536 | 2.920 | PASS | `41812_20260906082006033` |
| `milk_bottle` | 0.130 | 0.506 | PASS | `41812_20260906082035544` |
| `cheddar_cheese` | 0.149 | 0.515 | PASS | `41812_20260906082105144` |
| `camembert_cheese` | 0.150 | 0.542 | PASS | `41812_20260906082134867` |
| `emmental_cheese` | 0.150 | 0.532 | PASS | `41812_20260906082204627` |

## 보존할 RED·유예와 수리별 범위

- **14:00 통합 경고 RED**: `orb_all_warning.log` 원본 보존.
  `active_item_pokhwatan_rebrand_smoke.gd:26,27`,
  `active_item_throw_dynamite_renderer_smoke.gd:13`에서 preload class에
  `get_script_constant_map()`을 직접 호출한 Parse Error 3건 + 종속 load 2건이다.
  원문: `Cannot call non-static function "get_script_constant_map()" on the class ... directly. Make an instance instead.`
  후보 진단 코드의 결함이었다. `(Renderer as Script)`로 수정한 후의 단일 wrapper PASS가
  원본 RED를 지우거나 기존 VFX API 부재까지 고쳤다는 뜻은 아니다.
- **F7 보류**: 마지막 추가 시도 `f7_lifecycle_3`는 게임 정상 종료/serious 0이지만,
  editor의 `lingpet_mokrin_transform_registration_smoke.gd:313,325,329`
  `is_mokrin_transform_engaged` 부재와 종속 load의 serious 4로 전체 INVALID다.
  추가 실행은 하지 않았다. 가림/최소화 각 2분은 수동 창 배치 대기다.
- **(b) 유예**: 활성 보상 카드 p95 ≤4ms와 픽셀 동일성/교차 반복을 충족하는 재설계가 없다.
  `698ae4b2a`를 재적용하지 않았다.
- **파일 크기 실험 유예**: `9b04085d7`는 전/후 일관성이 없어 별도 브랜치에만 보존한다.
  현재 READ 경로를 유지한다.
- **F-PROD-02/03 및 수호령 정리**: 각각 별도 후보와 역검증 RED/복구 PASS는
  앞선 보고서에 있다. P03은 geometry 주인 분리의 의존성 역검증이며,
  비결정적인 엔진 부트 오류를 reverse에서 반드시 재현했다는 주장은 아니다.
- **F3-2/F5/F6 전체 미완**: 기존 S2/S3 프레임별 주인 표는 이전 보고서가 가리키는
  40768 계열 `_owners.md/json`에 있다. 접촉 정리 개선은 이번 교차에서 재현됐지만,
  상위 draw 3개 및 player/ball 2개를 모두 해결한 것은 아니다. S1~4 전체 수용은 FAIL이다.

## 후보와 종료 기록

후보 브랜치 `codex/stutter-f-rev3-6eda3b726-20260906`, 고정 런타임 `58ef944c5`.
타원 실험 보존: `codex/stutter-f-ellipse-experiment-20260906` (`881289531`).
소스 수리별 기존 커밋은 이전 보고서의 후보 표를 따른다. 타원 철회는 `58ef944c5`로
따로 커밋했으며 기존 실험 커밋/기록을 재작성하지 않았다. 착지·푸시는 관제탑 소관이다.

측정 창 **2026-09-06 15:55:15.039 → 17:24:30 KST**, 예약 플래그 생성은 15:51:26이다.
종료 시 Godot **0**, 소유 토큰 일치, 플래그 삭제/부재를 확인했다.
`lane_guarded_closed.json`에 종료 영수증을 보존했다.

`lane_guarded_receipts_audit.json`: battle/draw **71/71 유효**, serious 0, companion before/during 0,
샘플 입장 후 우선순위 이탈 0. 이번 창의 **침입 프로세스/명령줄 목록은 빈 배열**이다.
H2 단독 wrapper 0도 별도로 포함한다. 이전 무효 창의 침입 명령줄은 이전 보고서/원본 receipt에 남아 있다.

마지막 전체 경로 검사에서 후보 34경로 외 **생성 metadata 78개(import 37·UID 41)**가 확인됐다.
모두 짝 원본이 git에 추적돼 있고, 파일 수정 시각은 가장 늦은 것이 **13:08:50 KST**로
이번 토큰 측정 창 이전이다. 이들을 소스 변경에 조용히 합치거나 삭제하지 않았다.
`lane_guarded_generated_extras.json`에 경로/짝 원본/시각을 기록했고,
`lane_guarded_58ef_final_source_manifest.json`에 각각의 SHA256을 함께 보존했다.
감사한 이 78개를 제외한 실제 변경 경로는 후보의 **34경로와 정확히 일치**하며,
각 후보/gate 내용은 LF 정규화 후 같고 `battle_resources.gd`는 6eda3b726과 동일하다.
현재 gate를 오버레이 0이라고 부르지 않는다. 원본 HEAD BEFORE와 이번 교차의 조건은 위에서 구분했다.

최종 검증은 타원 철회 후 30경로 통합 경고 단일 wrapper PASS, headless load PASS,
71개 독점 runtime receipt 및 문서/소스 diff check다. 생산 소스는 정본/F1 동안 변경하지 않았다.
전투 성능 수리 잔여는 재설계 대상이며, FAIL 레그를 재실행 PASS로 덮지 않았다.
