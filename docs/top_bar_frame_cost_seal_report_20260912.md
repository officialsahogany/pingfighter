# 상단 띠 프레임 비용 씰 — D1 소유 후보

**현재 판정은 아래 [D1 rev2.1](#d1-rev21--제품-48fps-준비-캡-교정) 참고.**
제품 48fps 하네스와 준비 캡 78.24µs / 경고 74.328µs로 교정했다.
다음 rev2 본문은 이전 실행의 실패·제약을 포함한 당시 기록으로 보존한다.

작성 2026-09-12, 최종 검증 2026-09-13. 지시문:
[top_bar_frame_cost_seal_codex_handoff.md](top_bar_frame_cost_seal_codex_handoff.md).

**판정: 기능·픽셀·계수 및 144Hz 기준 예산 GREEN, 전체 실판 성능은 미봉인.**
상단 미니판은 D1 환경변수가 없는 제품 기본 조건에서도 자체 CanvasItem을
리테인한다. D1 전체는 여전히 `PILLAR_HUD_RETAINED_ENABLE=1` 옵트인이다.
48fps에서 준비 비용 60µs 초과가 남았으며, 무경쟁 실판 검증도 확보하지 못했다.
이 후보는 D1 rev6 전투 합계 1.0ms 달성 또는 rev7 기본 ON 승인이 아니다.

## 후보와 보존 범위

- 워크트리: `E:/codex_tmp/bosspong_top_bar_cost_20260912`
- 브랜치: `codex/d1-top-bar-cost-seal-rev2-20260913`
- 기준: `14a8a35420d78edbe77ddc2a38e65184ce153e57`
- 이전 미완 WIP 보존 SHA: `c1760a172b23ac6c91de0d36f6a7c30701b8ff2a`.
  이전 브랜치는 그대로 두고, 재개 시점의 기존 격리 트리 HEAD에서 새 후보 브랜치를 만들었다.
- 본 트리 편집·통합·푸시 없음. 이미 존재한 에셋 WIP, 캐시, 외부 scratch probe는 커밋 제외.
- 현재 F1/F2의 불투명 표면 뒤 단일 띠 패스와 늦은 툴팁 호출을 보존했다.
  `prepare_top_bar_currency(context, registry, offset, size)`의 공개 4인자 계약도 유지한다.
  후속 본 트리 L1 prewarm 변경은 이 기준 이후의 다른 소유 변경이므로 포함하지 않는다.

증거 루트는 `E:/codex_tmp/d1_top_bar_cost_evidence_20260912`이다.
이 문서의 로그·캡처 경로는 이 루트 기준이다. 최종 SHA는 커밋 후 사용자 보고에 기재한다.

## 구현과 계수 경계

`scoreboard_renderer`에서 D1 OFF일 때 즉시 그리기로 빠지던 분기를 제거했다.
기존 자체 호스트를 사용하며 D1 ON에서는 기존 metrics/parts 계수에 합류한다.
즉시 패스·전면 오버레이·현재 프레임 툴팁은 호스트를 그 프레임에 숨긴다.
보상/지도 등의 순서 제어와 NODE_MODAL의 단일 늦은 패스는 현재 소유 계약을 따른다.

`top_bar_frame_cost.gd`는 생산자 구간, 늦은 금화 준비/툴팁, 분리 CanvasItem의
실제 `_draw` 콜백을 같은 렌더 프레임에 모은다. Vulkan에서는 `frame_post_draw`에서
발행하고, 이 신호가 없는 headless dummy는 deferred flush를 사용한다.
상위는 실제 생산자 벽시계 시간과 분리 렌더 CPU 시간을 더하며, 미분류 제어·키 구성은
`presentation`, 렌더 디스패치 잔여 비용은 `redraw.chrome`에 귀속한다.
타이밍 라벨 외에 각 라벨의 `.sum_usec` 카운터를 기존 D2 `sum=` 문법으로 남긴다.
0인 redraw 프레임도 57프레임의 동일 분모에 포함한다. `redraw`는 소계이므로
상위 합계에는 아래 네 자식만 한 번씩 더한다.

```text
stage1.pillar.top_mini_scoreboard
  = prepare + presentation + hint + tooltip
  + redraw.chrome + redraw.currency + redraw.row + redraw.digits
```

준비 캐시는 화면/게임 좌표, 캐릭터·스테이지, 슬롯 수, 실제 보스 카드 충돌 rect,
렌더러·폰트 및 통화 레이아웃 입력을 포함한다. 금화·무혼·슬롯 수는 매 프레임 peek한다.
전체 skill snapshot과 경제 export 복사를 피한다. 통화 숫자는 기존 텍스트 폭에 영향을
주므로 실제 값이 바뀌면 준비 키를 무효화한다. 펄스는 키 밖에서 갱신한다.
늦은 금화 패스는 별도 LOD context를 받더라도 같은 canvas/프레임에 실제 제출된
준비 결과를 재사용한다. 빌려 온 충돌 rect 배열의 변경도 검출한다.

## F4: 정지 60회 redraw의 재현된 원인

원본 scratch probe를 읽어 확인했다. `Fixture.new(7, 3, 7, true)`와 기본 round state를
사용하며 `waiting_for_serve=false`나 전투 등장 시각 초기화를 하지 않는다.
최종 씰은 이 입력을 별도 재현한다. 서브 대기와 전투 시작 시각이 있으면
HP envelope의 `hp_animating`(기존 키 인덱스 34)이 true다.

```text
TOP_BAR_F4 intro_waiting=true hp_animating=true redraw_requests=60
hp_requests=60 unchanged_keys=59/59 combat_redraw_requests=0
```

점수가 같아도 등장 애니메이션의 픽셀은 정지가 아니다. 이 사례는 키가 매 프레임
달라진 것이 아니라 연속 애니메이션 플래그로 60회 요청한 것이다.
전투 정지 픽스처는 `waiting_for_serve=false`, `battle_started_msec=0`이며,
3프레임 워밍 후 57프레임에 redraw 요청 0이다. 기존 121 draws / 1 initial redraw
씰과 모순되지 않는다. 원본 probe는 읽기만 했고 저장소에 넣지 않았다.

## 최종 Vulkan 기준 결과

Godot 4.6.2, Vulkan Mobile, Ryzen 7 7800X3D, 실제 QA 엔진 BelowNormal.
두 환경변수 조건, 60프레임 중 첫 3프레임 제외, 측정 n=57, 고정 7/7,
포인터 바깥·툴팁 없음. c07/프레임/글로우/숫자 텍스처를 실제 prewarm하고
생산 `draw_top_bar` + 늦은 금화/툴팁 경로를 창에 표시했다.
하네스는 144fps 상한 및 vsync OFF를 명시한다. 제품 `project.godot`의 48fps는 바꾸지 않았다.

최종 로그: `vulkan_acceptance_20260913/godot_11252_20260913123057381.log`.
래퍼: `vulkan_acceptance_wrapper_20260913.log`, **wrapper 0 / engine 0**,
`TOP_BAR_FRAME_COST_SEAL_OK`. 모든 수치는 CPU 평균 µs이다.

| D1 환경 | 해상도 | prepare | presentation | hint | tooltip | chrome | currency | row | digits | 합계 |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 미설정 | 1280×720 | 54.614 | 182.421 | 9.070 | 8.000 | 0 | 0 | 0 | 0 | 254.105 |
| 미설정 | 1920×1080 | 53.649 | 170.263 | 9.719 | 8.246 | 0 | 0 | 0 | 0 | 241.877 |
| 미설정 | 2020×1246 | 45.649 | 149.070 | 8.070 | 7.474 | 0 | 0 | 0 | 0 | 210.263 |
| =1 | 1280×720 | 51.596 | 162.702 | 11.000 | 8.596 | 0 | 0 | 0 | 0 | 233.895 |
| =1 | 1920×1080 | 50.263 | 155.737 | 9.070 | 8.281 | 0 | 0 | 0 | 0 | 223.351 |
| =1 | 2020×1246 | 49.211 | 144.649 | 9.421 | 7.825 | 0 | 0 | 0 | 0 | 211.105 |

모든 창이 350µs 예산 및 332µs 경고선 아래이고 prepare ≤60µs다.
정적 redraw 요청=0, 레이아웃 재생성=0, 원시 정수 child sum−parent=0.
표의 반올림 값 대신 `report.json`과 `.sum_usec` 원시 카운터로 합계를 판정한다.
별도 강제 invalidation 프레임에서는 네 redraw 라벨 모두 양수이며 부모 합계 오차=0이다.
정적 0만 넣어 통과하는 계측이 아님을 이 실제 렌더 콜백으로 확인한다.

같은 144fps 하네스의 즉시 경로 역방향은 1080p 미설정 **832.070µs**, =1
**810.088µs**였다. 최종 리테인드 값은 각각 241.877µs, 223.351µs다.
별도 실행이고 다른 게임/진단 프로세스도 있어 무경쟁 인과 비교로 해석하지 않는다.
사용자 제공 실판 1,068µs 역시 동일 실행의 paired baseline이 아니다.

## 픽셀·역방향·D2

- 최종 Vulkan 디렉터리의 `{unset,enable1}_{1280x720,1920x1080,2020x1246}_{retained,immediate}.png`:
  **6쌍 전체 RGBA 픽셀 차이 0**. 한 canvas에서 역방향을 전환한 대응 캡처다.
  `capture_sha256.json`에 12개 PNG의 SHA256/크기를 보관했다. 1080p 실제 캡처를 열어
  c07 크롬, 7/7 불씨·숫자 및 금화/무혼이 비어 있지 않음도 확인했다.
- `reverse_immediate_144_20260913.log`: **wrapper 1 / engine 1**, 정확히 6개의
  `BUDGET_RED`, 평균 793.912–848.632µs. D1 호스트까지 즉시 경로로 강제하여
  통화 레이어를 남기는 불완전한 역방향을 배제했다. prepare 초과는 없다.
- `reverse_sum_144_20260913.log`: **wrapper 1 / engine 1**, 정확히 6개의
  `PARTITION_RED child_sum-parent=1us`. 힌트 카운터 합계에 1µs를 주입해 검출했다.
- `d2_acceptance_20260913.log`: 실제 `analyze_live_play.py.read_log`로 최종 정방향 및
  즉시 역방향 총 12창 파싱. unknown labels=0, 자식 합계 오차=0,
  `TOP_BAR_D2_PARSE_OK`. 합계 주입 역방향은 의도적으로 이 정상 조건 대상에서 제외한다.

## 실행별 한계와 남은 판정

아래 이전 실행은 삭제하거나 이상치로 제외하지 않았다. 144Hz로 조건을 바꾼 것을
성능 수정으로 간주하지 않는다. 기준 실행의 통과와 제품 cadence의 미달성을 분리한다.

| 실행 | 결과 / 미달성 |
|---|---|
| 9/12 `vulkan_frame_reuse` | 이전 fcd8 계열 코드에서 GREEN. 현 후보 최종 증거로 대체하지 않음 |
| 9/12 `vulkan_final` | 총합/픽셀 통과, prepare 68.105/62.561µs RED |
| `vulkan_resumed_20260913` (48fps) | 일부 총합 394–419µs 및 prepare 98µs RED, 픽셀 0 |
| `vulkan_single_frame_20260913` (48fps) | 총합 173–209µs, 미설정 1080p prepare 60.281µs RED |
| `vulkan_cached_peeks_20260913` (48fps) | 총합 205–287µs, 4창 prepare 62.6–72.9µs RED, 픽셀 0 |
| `vulkan_144_20260913` | 144fps, 총합 133.8–149.0µs / prepare 30.7–35.4µs GREEN, 픽셀 0 |
| `vulkan_acceptance_20260913` | 최종 코드, 위 표의 210.3–254.1µs GREEN, 픽셀 0 |

실행 사이 변동이 크다. 마지막 두 실행의 차이를 특정 코드 개선/회귀로 단정하지 않는다.
진행 중 게임/다른 진단 프로세스를 종료하지 않았다. companion=0 전용 실행 시도는
시작 전 새 비에디터 Godot를 발견해 실행하지 않았고 독점 lane을 얻지 않았다.
따라서 48fps 준비 비용의 안정적 ≤60µs, 무경쟁 실판, D1 전체 전투 합계 ≤1.0ms는
**미봉인**이다. 전체 리테인드 기본 ON은 계속 금지된 상태로 남긴다.

## 관련 게이트

- `focused_recovery_20260913.log`: 기존 retained host / Ember row / NODE_MODAL 3종 GREEN.
  당시 신규 비용 테스트의 dummy callback·prepare RED는 아래 최종 테스트로 구분한다.
- `focused_contracts_20260913.log`: 통화, 승리 무혼, 통화 툴팁, M 힌트, TAB 힌트,
  pillar retained, boss gauge cover 7종 GREEN. 당시 표면 경계 2종 RED를 수정했다.
- `focused_boundary_20260913.log`: 최종 비용, NODE_MODAL over-surface, noncombat surfaces
  **PASS=3 FAIL=0 TOTAL=3, wrapper 0**, `All Godot smoke tests passed.`
  공개 4인자 API와 dummy deferred 계측 발행을 현 F1 테스트로 확인했다.
- `warning_acceptance_20260913.log`: 변경 18개 GDScript의 최종 focused warning scan,
  **wrapper 0**, checked 18/18, `passed with no GDScript warnings`.
- `harness_20260913.log`: wrapper 0, `verify_agent_harness` 통과.
  신규 smoke를 CI/pre-push 같은 위치에 등재했다. 전체 nightly 실행으로 주장하지 않는다.
- `inventory_acceptance_20260913.log`: 실제 stage된 Git tree의 목록 검증 통과.
  tests=516, missing=5는 기존 allowlist 5건과 일치, new=0 / stale=0 / errors=0.
- `headless_load_20260913.log`: **wrapper 1 / engine 0, 환경 RED**. 152회 원본 이미지 decode
  오류와 import 누락. SCRIPT ERROR/Parse Error는 0. 대표 Han Miryang PNG가 실제 PNG 대신
  HEAD와 동일한 LFS pointer(`4784e072…`)이고 해당 ctex도 없다.
  관련 없는 에셋 전체 복사나 에디터와 충돌하는 headless import는 하지 않았다.
  graceful shutdown은 완료했지만 전체 프로젝트 로드 GREEN으로 보고하지 않는다.
- 변경 범위 `git diff --check` 통과. 사용자 지정 기존 4개 BASELINE RED/WIP 테스트는 수정하지 않았다.

재실행은 `godot/`에서 `tools/run_top_bar_frame_cost_seal.ps1 -OutputDir <고유 외부 경로>`.
`-ReverseImmediate`, `-ReverseSum`은 각각 별도 출력 경로로 실행하며 종료 1이 기대값이다.
래퍼는 `-AllowDuringPlay`, 독점 lane 확인, 실제 엔진 BelowNormal 영수증, 고유 로그,
호출자 우선순위 복구를 수행한다. 다른 세션 프로세스를 종료하지 않는다.

## D1 rev2.1 — 제품 48fps 준비 캡 교정

요청: 관제탑 제품 조건(48fps)에서 합계 220–277µs와 픽셀 0은 통과했으나,
1280×720 / D1 미설정의 prepare 65.2µs가 기존 60µs 캡에서 RED였다.
사용자가 허용한 두 경로 중 **실측 기반 캡 교정**을 적용했다. 런타임 최적화로
60µs를 안정적으로 보장했다고 주장하지 않는다.

기준 커밋은 `53f7c39d871621a6e337caf55e1d94421643c75c`, 브랜치는
`codex/d1-top-bar-cost-seal-rev2-20260913`이며 같은 격리 트리를 재사용한다.
이 revision은 테스트·래퍼·문서만 바꾼다. 통화/슬롯 peek, rect 키의 입력 검증,
부모/자식 시간 범위, 실제 HUD 생산 경로는 기준 커밋 그대로다.

### 교정 근거와 고정 상수

현재 준비 경로를 확인했다. 경제/무혼 peek의 결과는 값이 같으면 이미 읽기 전용
Dictionary를 재사용하며, 슬롯은 전체 스냅샷 대신 슬롯 수만 읽는다. 정지 구간의
레이아웃 재생성·skill snapshot 호출은 계속 0이다. 남은 통화/슬롯 읽기와 rect 키
검증을 생략하면 실제 변경 감지를 잃으므로, 미검증 캐시를 추가하지 않았다.

런타임을 바꾸지 않은 새 48fps 3해상도 × 2환경 기준 행렬은 아래와 같다.
모두 60프레임 중 첫 3프레임 제외(n=57)의 prepare/상단 합계 평균 µs다.

| 환경 | 해상도 | 교정 전 prepare | 교정 전 합계 | 교정 후 prepare | 교정 후 합계 |
|---|---|---:|---:|---:|---:|
| 미설정 | 1280×720 | 58.439 | 234.474 | 32.070 | 136.070 |
| 미설정 | 1920×1080 | 52.386 | 212.667 | 33.211 | 139.228 |
| 미설정 | 2020×1246 | 59.316 | 247.982 | 32.737 | 136.842 |
| =1 | 1280×720 | 39.088 | 162.246 | 28.474 | 124.404 |
| =1 | 1920×1080 | 52.702 | 225.193 | 27.754 | 144.614 |
| =1 | 2020×1246 | 45.684 | 189.456 | 30.281 | 129.228 |

이 행렬의 기준 최대 59.315789µs와 **사용자가 전달한 관제탑 제품 행렬의 초과값
65.2µs**를 함께 포함하여 최대 65.2µs를 채택한다. 관제탑 수치는 사용자 제공
측정값이며 이 세션에서 원시 로그를 다시 읽은 값은 아니다.

```text
prepare cap     = max(local matrix 59.315789, control-tower matrix 65.2) × 1.2
                = 78.24 µs
prepare warning = 78.24 × 0.95 = 74.328 µs
top-mini total cap = 350 µs, warning = 332 µs (기존 그대로)
pixel difference = 0 (기존 그대로)
```

`PREPARE_BUDGET_USEC`와 `PREPARE_WARN_USEC`는 고정 상수다. 실행 결과에 따라
자동으로 캡을 키우거나 실패 프레임을 버리지 않는다. 최대는 개별 프레임 max가
아닌 **행렬 각 창의 57프레임 평균 중 최대**이며, 원래 prepare 평균 게이트와 같은 단위다.
교정 후 실행의 낮은 값으로 관제탑 65.2µs를 제외하거나 캡을 다시 낮추지 않는다.
런타임이 같으므로 표의 실행별 차이를 최적화 성과로 해석하지 않는다.
이전 rev2의 62–98µs와 실패 로그도 위에 보존한다. 서로 다른 중간 코드/조건의
기록이며 현 기준 코드의 재측정을 대체하지 않는다.

### 48fps 실행·픽셀·역방향

하네스의 `QA_FPS`를 144에서 **48**로 바꿨다. `report.json`에 fps/두 캡/두 경고선을
기록하고, 각 창에는 실제 측정 시간과 draw cadence도 남긴다. 교정 후 Vulkan
행렬의 관측 cadence는 **47.9998–48.0092fps**다. 두 환경 모두 명시적으로 확인한다.
48fps 계측을 144fps로 보정하거나 다른 분모로 나누지 않는다.

- `rev2_1_baseline48.wrapper.log`: wrapper 0 / engine 0, 원래 60µs 캡의 새 48fps
  행렬. 최대 prepare 59.315789µs, 모든 픽셀 차이 0. 57µs 경고도 실제 출력됐다.
- `rev2_1_calibrated48.wrapper.log`: wrapper 0 / engine 0,
  `TOP_BAR_FRAME_COST_SEAL_OK`. 고정 교정 캡의 6개 창 모두 통과.
  세 해상도 × 두 환경의 대응 retained/immediate 캡처 **6쌍 픽셀 차이 0**.
  정적 redraw 요청·레이아웃 재생성·원시 자식 합계 오차 모두 0이다.
- `rev2_1_reverse_prepare48.wrapper.log`: wrapper 1 / engine 1. 새 `-ReversePrepare`로
  평균 79.245614µs를 주입하고 부모·`.sum_usec`·peak도 일관되게 조정했다.
  **정확히 6개 PREPARE_RED**, 경고 `warning=74.328us limit=78.240us`도 6회 출력.
  합계는 169.789–186.596µs, 자식 합계 오차 0이므로 교정 캡만 초과한 반증이다.
- `rev2_1_reverse_immediate48.wrapper.log`: wrapper 1 / engine 1,
  **정확히 6개 BUDGET_RED**, 합계 848.614–956.070µs. 준비 캡 초과는 없다.
- `rev2_1_reverse_sum48.wrapper.log`: wrapper 1 / engine 1,
  **정확히 6개 PARTITION_RED child_sum-parent=1us**. 다른 예산 초과는 없다.
- `rev2_1_evidence_check.log`: 실제 D2 파서로 5개 실행 / 30창을 읽어 unknown labels=0,
  의도한 오류 종류와 수, 나머지 합계·픽셀 불변식을 확인했다.
  `TOP_BAR_REV2_1_EVIDENCE_OK windows=30`. 교정 후 12개 PNG 해시는
  `rev2_1_calibrated48/capture_sha256.json`에 보관했다.

이번에는 생산 `.gd`·리소스·import 설정 변경이 없다. 이전 관련 기능 스모크,
18파일 경고 검사, 환경 RED였던 전체 headless load 기록은 위 rev2에 보존한다.
새 하네스의 headless smoke/경고와 실제 Vulkan/역방향은 이번 코드로 검증했다.
`rev2_1_smoke.log`: wrapper 0, PASS=1 FAIL=0 TOTAL=1, `All Godot smoke tests passed.`
`rev2_1_warning.log`: wrapper 0, 변경 1파일 checked 1/1, GDScript 경고 없음.
`rev2_1_harness.log`: wrapper 0, `agent harness verification: ok`.
래퍼 PowerShell AST 구문 검사와 변경 범위 `git diff --check`도 통과했다.
본 트리 편집·통합·푸시는 하지 않는다. D1 전체 전투 1.0ms와 rev7 기본 ON은
이 준비 캡 교정의 범위 밖이며, D1 옵트인은 유지한다.
