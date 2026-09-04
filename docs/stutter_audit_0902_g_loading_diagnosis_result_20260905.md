# 끊김조사 0902 배치 G — 진단 후보와 보존 로그 정정

결론: **미확정(무경합 실창 교차 반복과 에디터 관찰자 행렬이 더 필요함)**.
E 수정1, 에디터, 계측 플래그 중 어느 것도 원인으로 확정하지 않는다.
본 트리 착지·push·게임 로직 수정은 하지 않았다. 이 문서는 진단 도구 후보와
실제로 확인한 사실을 구분해 기록한다.

## 기준 및 실행 조건

- 기준 HEAD: `4e6817c9929eb5b73a55c4e99c66dacc7d83221c`.
- 편집 후보: `D:/codex_tmp/bosspong_stutter_g_4e6817c99`,
  `codex/stutter-g-loading-diagnosis-20260905`.
- 전체 체크아웃: `D:/codex_tmp/bosspong_g_gate_4e6817c99`.
  F 소유 트리는 수정하지 않았다.
- 증거 폴더: `D:/tmp/stutter_audit_0902/g_loading_20260905`.
- 사용자 에디터 PID `6940`, F5 게임 PID `38544`가 계속 실행 중이다.
  다른 세션의 QA/경고 프로세스도 간헐적으로 관측됐다. 종료하지 않았다.
- G 측정은 실제로 0회 실행했다. routine smoke/warning 검증은 별도이며
  `-AllowDuringPlay`, BelowNormal, 고유 로그를 쓰는 표준 래퍼로 실행했다.
- `run_stutter_g_probe.ps1 -PreflightOnly`의 실제 자식 래퍼 exit **3**.
  최종 라인: `STUTTER_G_BLOCKED exit=3 reason=exclusive_environment_required ...`.
  `preflight.log`와 해당 `preflight_processes.json`이 경합 증거다.
- matrix의 같은 검사도 실제 실행했다. 내부 probe exit 3 → matrix exit 1,
  `G matrix waiting: companion Godot or F harness exists; no source/cache mutation performed`.
  `matrix_blocked.log`의 마지막 스냅샷은 사용자 두 프로세스만 포함한다.

## 확정: 132초와 103초는 서로 다른 시간 지표

정본 보존 로그 `D:/tmp/stutter_audit_0902/live_play_20260905_0126/godot.log`를
읽기 전용으로 재계산했다. SHA-256:
`b6c8c14d82307b11a37a4f8449ad45749ea2bb4feb9c5a6f426262dbc0caff3a`.

| 경계/표본 | 결과 | 의미 |
|---|---:|---|
| selection_confirm 단조시각 | 68,889,707 µs | 보존 JSON boundary |
| boot_warmup_finished 단조시각 | 201,109,100 µs | 보존 JSON boundary |
| battle_playable 단조시각 | 235,391,428 µs | 보존 JSON boundary |
| 확정→워밍업 경계 차 | **132.219393 s** | 단조 벽시계 |
| 워밍업→플레이 가능 경계 차 | **34.282328 s** | 단조 벽시계 |
| 확정→플레이 가능 경계 차 | **166.501721 s** | 단조 벽시계 |
| selection_to_warmup total | **102.995185 s** | 엔진 delta 1,700개 합 |
| 같은 엔진 표본 p50 / p95 / max | 58.968 / 106.577 / 123.926 ms | 벽시계 프레임 분위수 아님 |
| 경계 차와 delta 합의 차 | **29.224208 s** | 원인 미귀속; GPU 시간이라고 단정 불가 |

LiveGate evaluator의 `loading_total_ms`는 원래
`selection_confirm→boot_warmup_finished`를 뜻한다. 따라서 기존 132.2초 값을
플레이 가능까지의 전체 시간으로 읽거나, 103초를 같은 경계의 벽시계 시간으로
읽으면 잘못된 귀속이 된다. LiveGate 판정 자체는 여전히 무효이며 변경하지 않았다.

`BootWarmup-Slice`의 두 발행자는 **50,000µs 이상**에서만 로그를 출력한다.
96건 합 13.344090초는 threshold를 넘은 호출의 합이며, 전체 워밍업 작업의 합이
아니다. 상위/하위 호출 포함 가능성도 있어 다른 라벨과 무조건 더할 수 없다.

다음은 첫 playfield 표본 전, `process.intro.boot_warmup*`가 있는 53개 Samples
창의 `avg × n` 재계산이다. 반올림 평균과 섞인 창 경계 때문에 정확한 프레임 귀속은 아니다.

| 라벨 | n | 근사 합계 s | 개별 호출 max ms |
|---|---:|---:|---:|
| process.shell.delta | 1,535 | 100.344356 | 123.926 |
| process.shell.total | 1,535 | 31.924722 | 681.714 |
| physics.shell.total | 7,225 | 0.622012 | 124.760 |
| draw.shell.total | 1,535 | 1.049781 | 14.504 |
| process.intro.boot_warmup_step | 1,531 | 30.992557 | 681.504 |

`boot_warmup_step`은 `process.shell.total`의 내부 라벨이다. 이 표는
“13.3초가 모든 작업”이라는 가정을 반박하지만, 나머지 시간을 에디터/GPU/OS/페이싱으로
확정하지 못한다. 정확한 귀속에는 G2의 동일 프레임 링이 필요하다.

재현: `py -3 godot/tools/analyze_stutter_g_loading.py <보존 로그> --historic --output <json>`.
실행 산출물 `historical.json`, 분석기 self-test exit 0,
`analyze_stutter_g_loading: self-test ok`.

## G1 — 교차 반복 준비 / 실측 차단

| 순서 | E 수정1 커밋 단위 상태 | 경계 총시간 | n | p50 / p95 / max | 캐시·경합 |
|---:|---|---|---|---|---|
| 1 | 제거 | 미측정 | — | — | companion 0 미충족 |
| 2 | 유지 | 미측정 | — | — | 동일 |
| 3 | 유지 | 미측정 | — | — | 동일 |
| 4 | 제거 | 미측정 | — | — | 동일 |
| 5 | 제거 | 미측정 | — | — | 동일 |
| 6 | 유지 | 미측정 | — | — | 동일 |

- `prepare_stutter_g_reverse.py`가 `bd89c816c`의 정확한 16경로에 대해 현재 후보와
  3-way 역패치를 생성한다. 후속 F 링 연결은 보존하며 E lookahead/batch 함수와
  그 안의 G 진단 괄호만 제거하는 충돌 해소를 명시했다. 예상 밖 충돌은 실패한다.
- 산출물 `e_reverse/e_removed.patch`, `e_reverse/manifest.json`.
  `STUTTER_G_REVERSE_READY paths=16 ...`, `git apply --check` exit 0.
  이것은 제거 빌드의 실제 로딩 통과 증거가 아니다.
- 컴포넌트 레인은 `pacing_off`, `batch_off`, `lookahead_off` 각각에 대해 같은
  6회 교차 순서를 준비했다. 기존 환경변수 세 개만 사용하며, 비활성 레그에서는
  변수를 삭제한다. 존재 기반 fixture에 `0`을 설정하지 않는다.
- `run_stutter_g_matrix.ps1`: 커밋 6회, 컴포넌트 18회, 단독 observer 6회,
  attribution 1회를 분리한다. 실제 character_select의 `_confirm_selection()`을
  호출해 확정 인트로와 main 진입을 통과한다. smasher/champion/S1, 메뉴 dwell 1초 고정.
- matrix는 전용 G gate에서만 역패치를 적용하고 `finally`에서 복구한다.
  매 레그 shader_cache seed를 복원하고 imported 이름/크기/mtime 변화를 거부한다.
  새 프로세스·새 APPDATA 사용. OS 페이지 캐시와 GPU 드라이버 전역 캐시는
  비우지 않으며, seed가 같은 프로세스 콜드 측정으로 명시한다.
- 래퍼는 시작 전과 실행 중 Godot 및 F 하네스 경합을 확인한다. 수집 도중 다른
  프로세스가 나타나면 결과를 거부한다. `-WaitSeconds`로 순차 대기 가능하다.
- **GREEN(E 제거 개선)/RED(재활성화 악화) 판정은 아직 없다.**

## G2 — 계측 후보 / 과거 90초의 원인 귀속 미확정

- `BattlePerfLogger.set_scene_owner()`에서 명시적 G 진단 환경일 때만 로딩 링을 arm.
  기존 `_store_sample→frame_ring.observe_sample` 퍼널을 그대로 쓰고, 전투 진입이
  로딩 링을 지우지 않도록 한다. 32,768 process/65,536 physics capacity.
- 진단 collector는 자원 작업의 시작/끝 단조시각을 메모리에 보관한다. 파일 쓰기는
  측정 경계 뒤다. loading ring은 frame ID, 단조시각, wall/delta, process/draw/physics,
  physics tick을 그대로 출력한다.
- 라벨: main/worker texture get, texture cache commit, ImageTexture 생성 제출,
  완료 worker join, sync script load, script get/request, lookahead 중 script request,
  lookahead 호출, RenderingServer frame_pre_draw→frame_post_draw 구간.
- `script_request` 수는 엔진 요청 호출 수다. 내부 컴파일된 dependency 개수와
  동일하지 않으며, 그 개수는 아직 미계측이다. Renderer 신호/생성 호출 시간도
  GPU 실행 시간 자체나 GPU fence 계측으로 표현하지 않는다.
- 초당 `Engine.max_fps`, VSync, loading-active 관측값을 버퍼링하며 G2에서 로그로
  출력한다. 실제 240 적용 여부 표는 아직 미측정이다.
- 분석기는 warmup 경계 안의 완전한 프레임만 골라 200개 여부, wall 합계,
  process/draw/physics를 제외한 중립 residual 비율을 계산한다. 이벤트별 합계,
  호출 수, 프레임당 최대 시간/호출 수를 분리한다. worker/중첩 라벨을 shell에 더하지 않는다.
- 소스 확인: `try_resolve_finished_threaded_prewarm()`의 직접 get은 `LOADED`에서만
  실행된다. `IN_PROGRESS`는 유지되며, 살아 있는 harvester는 join하지 않는다.
  집중 스모크에서 IN_PROGRESS fixture의 owner 유지 및 get/join 이벤트 0을 확인했다.
- **200개 이상의 실제 워밍업 프레임과 G2 귀속 표는 미수집**이다. 스모크의 합성
  240개 프레임을 실창 측정으로 대체하지 않는다.

## G3 — 관찰자 행렬 미측정

원문은 `2×2×2`라고 쓰였지만 플래그 선택지는 세 가지다. 명시된 선택지를 모두
보존하면 실행 방식 2 × 플래그 3 × 반복 2 = 12회다. F5 창 상태를 가림/최소화로
따로 채우면 아래 18회가 된다. 두 상태를 같은 F5 표본으로 합치지 않는다.

| 실행 방식 / 에디터 창 상태 | 플래그 | 요구 반복 | 총 로딩 / 프레임 p50 |
|---|---|---:|---|
| 단독 | 5종 ON | 2 | 미측정 |
| 단독 | perf 로그·samples | 2 | 미측정 |
| 단독 | 모두 OFF | 2 | 미측정 |
| F5 / 가림 | 5종 ON | 2 | 미측정 |
| F5 / 가림 | perf 로그·samples | 2 | 미측정 |
| F5 / 가림 | 모두 OFF | 2 | 미측정 |
| F5 / 최소화 | 5종 ON | 2 | 미측정 |
| F5 / 최소화 | perf 로그·samples | 2 | 미측정 |
| F5 / 최소화 | 모두 OFF | 2 | 미측정 |

현재 자동 matrix는 **단독 실행 6회만** 준비되어 있다. 실제 F5/창 상태 자동화는
미구현이며 `--editor-pid` 등을 흉내 낸 실행으로 대체하지 않는다. OFF 레인에서도
최소 경계/벽시계 probe는 남으며 이를 완전 무관찰 실행이라고 부르지 않는다.

## G4 및 기능 검증

G4는 **후보 구현·집중 검증 완료 / 본 트리 미착지 / 실제 headless A/B 미측정**이다.
`battle_perf_live_gate_headless_probe.gd`의 매 프레임 72fps 핀은 production pacing이
활성일 때 멈추고 `loading_pacing_observed`와 관측 cap을 JSON에 남긴다.
로딩이 끝나면 기존 72fps/72 physics 핀을 유지한다. L 판정 코드는 수정하지 않았다.

| 검증 | 결과 및 증거 |
|---|---|
| G + 기존 ring + E pacing 집중 스모크 | exit 0, `Smoke summary: PASS=3 FAIL=0 TOTAL=3`, `All Godot smoke tests passed.` |
| G4 핀 보호 제거 RED | exit 1, `FAIL: G4 probe must not overwrite active loading cap` |
| G2 set_scene_owner arm 연결 제거 RED | exit 1, `FAIL: loading ring collects 240 frames through logger funnel` 등 3개 |
| RED 복원 | 실제 파일 복구 후 위 3개 GREEN 재확인 |
| touched warning | 9/9, exit 0, `Godot warning scan passed with no GDScript warnings.` |
| 하네스 / CI·pre-push 등록 | exit 0, `agent harness verification: ok` |
| PowerShell 구문 | `G_POWERSHELL_PARSE_OK` |
| 전체 headless load | exit 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| 실창 Vulkan 원인 측정 | 미실행, companion 0 조건 미충족 |

기존 E pacing smoke는 exit 0이지만 `ObjectDB instances leaked at exit` 경고가
남는다. 이를 경고 없는 전체 suite로 부르지 않는다. 새 G smoke에서는 해당 경고가 없다.
nightly 전체 suite와 사용자 전체 플레이 검증은 하지 않았다.
최종 smoke/warning/load는 명시적 BelowNormal 부모에서 재실행하고 `finally`에서
Normal로 복구했다. 각각 `focused_below_normal.log`, `warning_below_normal.log`,
`headless_below_normal.log`에 보존했다. 검증한 9개 `.gd`의 후보/gate SHA 일치도 확인했다.
추가 priority 스냅샷에서는 실제 console PID 31196과 Godot PID 35556 모두 BelowNormal을
확인했다(`validation_priority_snapshot.json`). 그 실행의 래퍼 출력은
`headless_priority_verified.log`다.

## 환경 실패 및 재개 조건

- pristine full gate의 표준 OpenGL editor import: wrapper exit 1,
  engine exit `-1073741819`(접근 위반). Vulkan editor import 재시도는 진행이 멈춰
  정확한 G gate 명령행/부모 PID를 확인한 작업 소유 임포터만 종료했다.
  사용자 에디터와 게임은 유지했다. headless `--import`는 실행하지 않았다.
- 그 뒤 F full gate를 읽기 전용 donor로 삼아 원본과 `.import` SHA-256이 모두
  일치하는 파생 파일만 G gate에 복사했다. `.godot` 전체 복사나 main cache 수정은 없다.
  상세 목록은 `cache_seed.json`, 단회 도구는 증거 폴더의 `seed_matching_cache.py`.
- donor 일치 sidecar 2,365개, 파생 파일 2,646개 복사, source/import 불일치 0.
  공백 포함 `character select.wav` artifact는 별도로 동일 SHA 재확인 후 복사했다.
  donor에 없는 신규 이미지 sidecar 2개는 복사하지 않았다. 전체 headless load는
  이 상태에서 실제 통과했다. OpenGL 임포트 실패를 후보 동작 실패로 합치지 않는다.
- 외부 Godot 0 및 F 하네스 종료가 확인되면 commit→components→attribution→observer
  순서로 실행할 수 있다. 실제 F5 행렬은 별도 실행 환경/창 상태 제어가 필요하다.
- 두 트리는 착지 전이므로 잠금 상태로 보존한다. 착지·push·트리 삭제는 관제탑 소유다.
  현재 파일 합계: sparse 후보 **0.430 GiB**(9,254개), full gate **22.238 GiB**(22,559개).
  `.git` 공용 객체 저장소는 이 수치에 포함하지 않았다.

실행 예시(전용 gate에 후보 파일을 배치하고, 역패치를 현재 후보에서 재생성한 후):

```powershell
py -3 godot/tools/prepare_stutter_g_reverse.py <candidate-root> <reverse-output>
./godot/tools/run_stutter_g_matrix.ps1 -ProjectPath <gate-godot> `
  -GodotExe <godot-console> -ReversePatch <reverse-output>/e_removed.patch `
  -Matrix commit -WaitSeconds 3600
```
