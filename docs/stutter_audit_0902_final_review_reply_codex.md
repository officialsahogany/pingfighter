# 끊김조사 0902 종합 리뷰 회신 — 결정 A~F

- 작성: 2026-09-03 Codex
- 기준선: `323ed25242821b5bc65d8906c24859d667631dcc`
- 격리 브랜치: `codex/stutter-final-review-20260903-323ed2524`

이 회신은 `docs/stutter_audit_0902_final_review_packet_codex.md`의 결정 A~F만 다룬다. 본 트리는
읽기 전용으로 조사했고 구현·통합·푸시·워크트리 삭제는 하지 않았다.

## 결정 요약

| 항목 | 결정 | 한 줄 결론 |
|---|---|---|
| A | 수정안 | B 코드 배치는 종결하되 사용자 체감 종결은 B의 유효한 실창 통과 뒤 확정한다. E는 지금 만들지 않는다. |
| B | 수정안 | 실창 1판 조건은 유지하되 환경 전제, 절대 상한, 최대 단일 프레임, 유휴 `>50ms` 0건을 추가한다. |
| C | 수정안 | 소유자별 원자적 착지를 요구하되, 최신 HEAD CI가 이미 깨졌다는 진술은 철회한다. 깨진 것은 본 트리 WIP 조합이다. |
| D | 채택 | 유효한 실창 로그 회수 직후 본 트리의 성능 플래그 2개를 함께 제거한다. |
| E | 수정안 | clean rev5 worktree만 제거 승인 대상으로 삼고 브랜치는 남긴다. 더티 3개는 소유자 확인 전 보존한다. |
| F | 수정안 | 현재 푸시는 기각한다. C-4만이 아니라 플래그·LFS·전체 스모크 분리와 새 사용자 승인을 모두 선행한다. |

## A. B 계열 종결 vs 로딩 총시간 배치 E 신설

**결정: 수정안 — B의 코드 변경 범위는 종결, 끊김 사건은 B 실창 통과 전까지 조건부 종결, E는 미신설.**

- B rev4/5의 동일 트리 교대 실측은 적용 전 24.8~25.0초와 적용 후 25.1~25.2초로 중립이고, 최대
  프레임도 양쪽 모두 startup 잡음 범위였다. 성능 개선을 과장할 수는 없지만 재사용 수확 워커, 동기
  고아 슬롯 종결 유지, 단계형 생성과 18/18 오너 스모크는 B가 고치려던 구조적 결함을 닫는다.
- 이번 최신 HEAD 반복 실측은 56.76초와 33.76초로 68% 차이가 났다. 실행 직전마다 에디터·사용자
  실창·별도 headless 2쌍이 함께 있었으므로 총시간은 경합에 크게 종속됨을 재확인했을 뿐, E의 필요성이나
  `≤15s`를 판정할 대표 기준선이 아니다.
- 6월 9초와 현재 22~25초는 스크립트 폐쇄와 자산 집합이 다른 교차 버전 값이다. 사용자 체감상 로딩
  총시간이 별도 문제로 확인되기 전 preload→lazy 또는 프리웜 지연을 시작하면 첫 사용 프레임으로 비용을
  이동시킬 위험이 있다.

E가 필요해지는 조건은 B의 유효한 실창에서 아래 B 조건 중 **로딩 총시간만** 실패하고 단일 프레임 조건은
통과하는 경우로 한정한다. 그때는 먼저 미라벨 startup 첫 프레임을 라벨링하고, 무경합 clean+LFS 실파일
3회 중앙값을 새 기준선으로 잡은 뒤 목표값을 정한다. `≤15s`는 그 전까지 희망 목표이지 수용 게이트가 아니다.

> 후속 지시문 초안: "배치 E는 실창에서 총시간만 실패한 로그를 입력으로 시작한다. startup 미라벨 구간,
> step 12~13 스크립트 준비, step 17 런타임 프리웜을 각각 계측하고, 지연한 비용이 첫 전투/첫 UI 사용
> 프레임으로 이동하지 않는 역경로 씰을 포함하라."

## B. 라이브(에디터 F5 실창) 재측정 통과 조건

**결정: 수정안 — 실제 F5 Vulkan 1판은 필수지만 제안된 네 지표만으로는 종결하지 않는다.**

기존 `(b) >250ms 프레임 ≤2`는 5분짜리 프레임 하나도 건수상 통과시킬 수 있고, `p95 ≤17ms`만으로는
유휴 60초 중 소수의 큰 끊김을 놓칠 수 있다. 다음을 모두 만족해야 한다.

| 구간 | 수정 수용 조건 |
|---|---|
| 실행 전제 | 최신 landing tip, LFS 실파일, import 완료. 다른 smoke/headless/캡처 작업 0개. 실행 직전 tasklist, 실제 FPS cap·vsync·refresh rate, 플래그 상태, 고유 로그 경로를 기록한다. |
| 동반 headless | 같은 tip의 무경합 headless 2회 중앙값을 `H`로 둔다. 실창 로딩 총시간은 `≤1.5×H`와 `≤40s`를 모두 만족한다. 경합이나 auto-60 설정이면 무효 측정이지 제품 실패가 아니다. |
| 캐릭터 선택 유휴 | `entry_background_prewarm` 완료 후 입력 없이 60초. p95 `≤17ms` **그리고** `>50ms` 0건. 전환 첫 프레임은 이 모집단에서 제외해 별도 기록한다. |
| 선택→워밍업 완료 | 캐릭터 선택 확정부터 `_is_boot_warmup_finished`까지 최대 단일 프레임 `≤500ms`, `>250ms` `≤2`, `>1s` 0건. startup 첫 프레임도 포함한다. |
| 전투 시작 | 플레이 가능 시점부터 첫 3초 `>100ms` 0건. 첫 process·첫 physics·첫 draw를 별도 라벨로 남긴다. |
| 생산 경로 | 캐릭터 선택→스테이지 1→첫 득점까지 실제 에디터 F5 비헤드리스 Vulkan 1판. 사용자가 직접 플레이하며 자동화가 사용자 세션을 종료하지 않는다. |

유효한 콜드 1판이 전 항목을 통과하면 종결할 수 있다. 환경 전제가 깨졌거나 경계값 10% 이내이면 같은
에디터 세션에서 1회 더 재현해 판정한다. headless 성공은 이 실창 판정을 대체하지 않는다.

이번 턴에는 사용자의 현재 실창을 종료·재시작하거나 대신 조작하지 않았으므로 B의 라이브 판정은
**미검증**이다. 아래 §7 재현은 기준 검토용 headless 진단일 뿐이다.

> 후속 지시문 초안: "BattlePerf 구간 경계를 charselect idle, selection confirm, boot warmup finished,
> battle playable, first score로 고정하고, 위 표의 모집단과 임계값을 한 JSON에 출력하라. 실패 프레임의
> top-N 라벨과 실제 display 설정을 반드시 동봉하라."

## C. 본 트리 WIP 충돌 4건의 소유자 조치

**결정: 수정안 — 1~3은 권고 취지를 채택하고, 4는 최신 HEAD와 본 트리 WIP를 구분해 교정한다.**

1. `godot/scripts/resources/battle_resources.gd`: 본 트리 WIP는 컨트롤러 위임 리팩터 중이고
   `get_transition_texture_prewarm_debug_label()`을 다시 정의한다. HEAD의 같은 이름 구현을 함수 하나로
   덧붙이면 중복 파스 에러가 난다. WIP 소유자는 owner 파일, 새 transition/spec-store 컨트롤러,
   `battle_resources_transition_prewarm_smoke`와 boss-victory smoke를 한 묶음으로 3-way 해야 한다.
2. `godot/scripts/items/mythic_item_acquisition_cinematic_v2.gd`: 현재 WIP는 `+268/-903`의
   `PresentationFactory` 분리다. B의 v2 슬라이싱 제외를 유지하고, 이 리팩터가 자체 오너 스모크와 Vulkan
   경로로 착지한 뒤 별도 성능 라운드로 다룬다.
3. `godot/tests/game_audio_setup_controller_owner_smoke.gd`: 현재도 미추적 WIP이며
   `STREAM_COMPLETION_TIME_BUDGET_USEC := 8000` 시간 예산 계약을 담는다. 소유자가 source 변경,
   smoke와 `.uid`, CI/pre-push 등재를 원자적으로 착지해야 한다. 이 회신 브랜치로 회수하지 않는다.
4. 최신 clean HEAD의 CI와 pre-push는 각각 **350개**, 목록 동일, 부재 파일 **0개**다. 따라서 "HEAD CI가
   파일 부재로 깨진다"는 진술은 최신 기준선에는 맞지 않는다. 본 트리 WIP가 두 목록에 8개를 추가했고,
   그중 캐릭터 선택 6종은 미추적 파일이라 이 WIP 조합이 깨진 상태다. 소유자는 6개 test+`.uid`와 두
   목록 hunk를 함께 검증·착지하거나, 착지 준비가 안 됐으면 두 목록에서 같은 6개를 함께 되돌려야 한다.
   한쪽 목록만 고치거나 clean HEAD에서 기존 항목을 해제해서는 안 된다.

미추적 `player_rain_wetness.gdshader`·`vfx_forge_preview.gdshader`로 인한 더티 셰이더 커버리지 RED와
WIP data v38의 viper-start RED도 해당 소유자 착지 세트에서 해소한다. 둘은 B 후보 회귀나 clean HEAD
CI 실패로 합산하지 않는다.

## D. 성능 플래그 파일 제거

**결정: 채택 — B의 유효한 라이브 로그를 회수한 직후 두 파일을 함께 제거한다.**

- 본 트리에는 `godot/battle_perf_log.flag`와 `godot/battle_perf_samples.flag`가 실제로 존재하며, 두 파일
  모두 측정 뒤 삭제하라는 자체 주석을 가진다. 하나만 남기면 정상 사용자 실행에 계측 비용 또는 로그가
  계속 섞인다.
- 제거 후 `Test-Path` 두 건이 모두 false인지 확인하고, 다음 정상 실행 로그에 `[BattlePerf-Samples]`가
  자동 활성화되지 않는지 확인한다. 라이브 재측정 전에 지우면 B 증거를 잃으므로 순서는 바꾸지 않는다.
- 이번 headless 재현용 플래그는 격리 worktree에만 임시 생성했고 프로브와 함께 삭제했다. 본 트리 플래그는
  건드리지 않았다.

## E. 워크트리 정리

**결정: 수정안 — clean 1개는 worktree만 제거 가능, 더티 3개는 지금 제거 금지.**

| worktree | 읽기 전용 조사 | 결정 |
|---|---|---|
| `C:/Users/woduq/.codex/tmp/bosspong_stutter_b_rev1_9d1a289be` | tip `4fcb65dbc`, status 0건. rev5 최종 후보이고 패킷이 전부 착지됐음을 명시한다. | worktree 제거 가능. `codex/stutter-b-rev5-20260903-cc8bb7ba7` 브랜치는 보존한다. 이 회신에서는 실행하지 않음. |
| `C:/Users/woduq/.codex/tmp/bosspong_stutter_b_7537c6e97_c` | status 17,475건(추적 16,679, 미추적 796). | 자동 삭제 금지. 소유자가 보존/폐기 판정할 때까지 유지. |
| `C:/Users/woduq/.codex/tmp/bosspong_stutter_b_7537c6e9_moved` | status 372건(추적 370, 미추적 루트 2). 미추적 루트는 실패한 hydration cache와 `_tmp_import_project`; 비자산 diff는 `LEGENDARY_ITEM_TEMPLATE.md` 줄바꿈 변화지만 자산 상태가 대량 존재한다. | 폐기 가능성이 높아도 소유자 확인 전 유지. 확인 시 worktree와 두 임시 루트의 정확한 절대 경로를 재검증한 뒤 제거. |
| `D:/codex_tmp/bosspong_stutter_c_rev1_62f8f3e2b` | status 89건. 네쿠링 스킬 아이콘/카드 4개는 단순 hydrate가 아니라 HEAD와 다른 LFS OID·크기의 포인터 변경이다. | 보존 가치가 없다고 추정할 수 없다. 소유자가 4 OID를 승인·별도 커밋하거나 명시적으로 폐기하기 전 제거 금지. |

clean worktree 제거 승인은 브랜치 삭제 승인과 다르다. 향후 정리 작업도 `git worktree remove`와 branch
삭제를 한 명령 묶음으로 취급하지 않는다.

## F. 푸시

**결정: 수정안 — 현재 푸시는 기각, 다음 조건을 모두 충족한 새 tip에 대해 다시 승인받는다.**

- 최신 기준선 `323ed2524`는 로컬 tracking ref `origin/fix/plaza-lingpet-egg-full-roster-test` 대비
  **0 behind / 186 ahead**다. 패킷의 185는 패킷 커밋 전 수치다. 이 수치는 fetch하지 않은 로컬 origin
  스냅샷 기준이므로 실제 원격 상태 확인을 대신하지 않는다.
- C-4의 WIP CI/pre-push 원자성, D의 플래그 제거, 추적/미추적 테스트 감사, LFS pointer와 로컬 실파일
  OID 대조가 먼저다. CI와 pre-push 목록은 같은 순서·같은 집합이어야 한다.
- 야간 전체 스모크 36 RED는 기준선 RED와 신규 RED를 실행 로그·terminal line으로 분리해야 한다.
  "기존 실패"라는 서술만으로 신규 실패를 면제하지 않는다.
- 위 게이트 뒤 HEAD/index/scoped diff를 다시 스냅샷하고 사용자의 **새 명시적 푸시 승인**을 받는다.
  이번 요청은 푸시를 명시적으로 금지했으므로 원격 변경은 0건이다.

## §7 방식 재현 결과

### 환경과 절차

- 격리 tree `D:/codex_tmp/bosspong_stutter_final_review_323ed2524`, HEAD `323ed2524`.
- `git lfs checkout`: 2,135개 / 8.9GB 완료. rev5 측정 tree의 호환 `.godot` cache를 task-local로
  복제했고, rev5→HEAD import 차이 1건(Viper glyph v4)은 본 트리 소스·`.import`가 HEAD와 동일함을
  확인한 뒤 해당 `.ctex`만 보완했다. 로그에는 import 실행 신호가 없었다.
- 패킷의 임시 `SceneTree` 프로브를 재작성해 스매셔/스테이지 1/champion, logo skip,
  `_is_boot_warmup_finished`까지 매 프레임 delta를 수집했다. 각 실행 직전 tasklist를 저장했다.
- 사용자 실창 PID 17792를 대상으로 guard를 `-AllowDuringPlay`로 호출했고, launcher와 Godot child가
  `BelowNormal`임을 확인했으며 종료 후 caller priority를 `Normal`로 복원했다. 로그 경로는 실행마다
  고유했다.
- 프로브는 `Engine.max_fps=72`를 설정했으나 실제 BattlePerf display 기록은 사용자 설정에 의해
  `Stable_60_FPS`, `max_fps=60`, vsync on이었다. 따라서 아래 값은 72-cap 라이브 수용값이 아니다.

### 결과

| 실행 | 프레임 | 벽시계 | p50 / p90 / p99 | 최대 | >100ms | >250ms | >500ms | >1s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| HEAD run 1 | 2,939 | 56.756s | 16.667 / 17.224 / 75.037ms | 1,389.387ms | 22 | 3 | 1 | 1 |
| HEAD run 2 | 1,738 | 33.759s | 16.666 / 18.664 / 92.889ms | 581.848ms | 13 | 3 | 1 | 0 |

핵심 배치 라벨의 `n`과 `avg×n` 합은 다음과 같다.

| 실행 | step 12 | step 13 | step 17 |
|---|---:|---:|---:|
| run 1 | 905f / 7,324.9ms | 653f / 1,847.7ms | 574f / 9,796.4ms |
| run 2 | 463f / 1,504.5ms | 285f / 761.8ms | 525f / 9,584.0ms |

run 1 직전에는 프로브 자신을 제외하고 Godot 프로세스 6개(에디터, 사용자 실창, 별도 headless 2쌍)가
있었고 run 2도 같은 구성이다. step 12~13은 두 번째 실행에서 크게 줄었지만 step 17은 거의 같아
프로세스/OS 캐시와 지속 경합이 함께 작용했음을 보인다. 전체 최대는 라벨된 step 17 최대
254.7/340.6ms보다 커서 패킷의 미라벨 startup 잔여와도 일치한다.

로그:

- `D:/tmp/stutter_audit_0902/final_review_codex/boot_warmup_headless_head323_run1_20260903_034937_063.log`
- `D:/tmp/stutter_audit_0902/final_review_codex/boot_warmup_headless_head323_run1_20260903_034937_063.tasklist.txt`
- `D:/tmp/stutter_audit_0902/final_review_codex/boot_warmup_headless_head323_run2_20260903_035122_508.log`
- `D:/tmp/stutter_audit_0902/final_review_codex/boot_warmup_headless_head323_run2_20260903_035122_508.tasklist.txt`

두 실행 모두 `__BOOT_WARMUP_PROBE_JSON` terminal line은 회수했다. 다만 PowerShell `Start-Process`
어댑터가 종료 뒤 native `ExitCode`를 빈 값으로 반환했고 종료 시 기존 RID/ObjectDB 경고도 있어, 이
재현을 게이트 GREEN으로 격상하지 않는다. 생산 파일 변경을 비교하는 리뷰가 아니므로 역패치 레그는
적용 대상이 없었고, 현행 HEAD를 2회 반복했다. 결론적으로 이 재현은 A의 "경합 총시간으로 E를 결정하지
말라"는 근거이고 B의 실창 통과 증거는 아니다.

## 실행하지 않은 작업

- 본 트리 파일 수정, stage, commit, integration, push: 0건.
- 사용자 소유 Godot 에디터/게임/기타 headless 종료: 0건.
- 기존 worktree 또는 branch 삭제: 0건.
- B의 실제 에디터 F5 비헤드리스 Vulkan 1판: 미실행, 후속 수용 게이트로 남음.
