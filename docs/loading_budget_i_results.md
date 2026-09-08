# 로딩 배치 I 후보 검증

기준 `dcde9b488bcefb982ce2d21e77d5a019a4462287`, 격리 브랜치
`codex/loading-i-dcde9b488`, 작업 트리 `D:/codex_tmp/bosspong_loading_i_dcde9b488`.
본 트리 편집/통합/push 없음. F 수정5 이후 관제탑 재기반 신호를 기다리는 후보다.

## I-1: 예산 트립와이어

`loading_i_budget_tripwire_smoke.gd`는 확정 등록에 사용하는 실제 메타데이터
수집기와 실제 워밍업 스케줄러를 사용한다. 자산 요청/로드 없이 Smasher,
S1/Dalji, 결과 시트 제외 기준을 고정했다.

| 지표 | 기준 상한 | 의미 |
|---|---:|---|
| script | 338 | `collect_script_requests`의 고유 경로, 캐시 여부 무관 |
| audio | 214 | 확정 오디오 등록의 고유 경로 |
| texture | 59 | 선택 캐릭터/층의 전환 텍스처 계획, 확정 순간 GPU 요청 수 아님 |
| 합성 프레임 | 4 | 4프레임 자원 지연 + 3단계 아이템 픽스처를 실제 스케줄러로 실행 |

인계서의 277/213은 이전 실행의 큐 관측값이다. 현재 기준에서 재현되는 위
메타데이터 개수를 사용한다. 프레임 픽스처는 벽시계 성능 수용 근거가 아니다.

- GREEN: `loading_i_budget_tripwire_smoke: ok failures=0`,
  `Smoke summary: PASS=1 FAIL=0 TOTAL=1`.
- RED: `LOADING_I_BUDGET_REVERSE=script|audio|texture|frames` 각각
  `PASS=0 FAIL=1 TOTAL=1`. 프레임 역방향은 독립 작업을 끄면 4 → 6.
- 경고 검사 2파일 GREEN. `git diff --check` GREEN.
- CI/pre-push에 같은 테스트 경로 추가. 나이틀리 전체 실행 주장은 없음.
- 첫 전체 로드 시도는 sparse 자산 미보충 상태에서 누락 리소스 오류.
  해시 호환 캐시 보충 후 최종 headless load GREEN으로 해소했다.
- 원시 로그: `D:/tmp/loading_i_dcde9b488/i1_*.log`.

## I-2: 배포 토큰 비교 — 과거 실행 전 차단 기록

**후속 확정:** [J1 배포 로딩 기준선](loading_release_baseline_j1.md)이 이 절의
실행 전 차단 및 재개 안내를 대체한다. 플레이어 기준은 Release OFF 10.3초이며,
에디터 17.1초는 개발 환경 비용이다. 바이너리 토큰은 편차 이하·이득 없음으로
종료했고 같은 OFF/ON 재시도는 금지한다. 아래 내용은 최초 I 후보 당시의 이력이다.

Windows 4.6.2 release/debug 템플릿은 설치되어 있다. 설치 요청은 불필요하다.
본 프로젝트 에디터 PID 42000과 다른 세션 Godot가 실행 중이다.
에디터가 열린 동안 import를 실체화하는 export를 실행하지 않는 저장소 규칙과
companion 0 측정 조건 때문에 배포 생성 및 성능 레그를 시작하지 않았다.
`check_loading_i_export_preflight.ps1`가 현재 조건을 JSON으로 재기록한다.

| 실행 종류 | 레그 | 확정→워밍업 벽시계 | 프레임 | 최대 단일 프레임 |
|---|---:|---:|---:|---:|
| 에디터 바이너리, 독립 게임 실행 | 0/3 | 미측정 | 미측정 | 미측정 |
| 배포 Release, 토큰 OFF | 0/3 | 미측정 | 미측정 | 미측정 |
| 배포 Release, 토큰 ON | 0/3 | 미측정 | 미측정 | 미측정 |

재개 시 같은 고정 소스/캐시에서 `tools/build_windows.ps1 -Mode Release`를 사용한다.
격리 export preset의 **`[preset.N]` 섹션**에 OFF=`script_export_mode=0`,
ON=`script_export_mode=2`를 설정하고 출력 EXE/PCK 해시와 실제 포함된 `.gd`/
`.gdc`를 검증한다. 2는 압축 바이너리 토큰이다.
근거: [Godot 4.6.2 enum](https://github.com/godotengine/godot/blob/4.6.2-stable/editor/export/editor_export_preset.h#L52),
[preset read/write](https://github.com/godotengine/godot/blob/4.6.2-stable/editor/export/editor_export.cpp#L312).
옵션 섹션에 쓰면 올바른 비교가 아니다.

배포에는 기본 제외된 `tools/stutter_g_loading_probe.gd`와 해당 probe 의존성의
진단용 포함이 필요하다. 실제 배포 리소스에서 probe가 실행되는지 확인한 뒤,
H attribution, `-StopAtWarmup`, Smasher S1, dwell 1초, 각 3레그로 실행한다.
에디터 F5 관찰 또는 PCK fallback을 배포 Release 결과로 대신하지 않는다.
현재 `performance_legs=0`, `performance_accepted=false`,
`measurement_window_opened=false`. I-3 소스 작업은 계속한다.

## I-3: 공용·현재·다음 층 준비 — 기능 후보, 성능 미수용

공용 메타데이터와 층 귀속은 `battle_stage_asset_scope.gd`가 소유한다.
현재 층이 S7이면 다음 층을 S1로 순환시키지 않는다. `stage1_pillar_ui_renderer`는
공용 HUD, `stage3_boss_skill_state`는 모든 층의 플레이어 제어 문맥 의존성이므로
공용으로 유지했다. S6/S7 런타임 필터의 전 층 통과 및 S7의 S1 fallback도 교정했다.

| 귀속 | 층 스크립트 루트 | 층 오디오 고유 경로 | 기본 보스 시트 | 확정 script | 확정 audio |
|---|---:|---:|---:|---:|---:|
| 공용 | 선택 캐릭터·문맥 계획 유지 | 169 | 기존 공용/캐릭터 계획 유지 | — | — |
| S1 | 26 | 3 | 9 | 397 | 184 |
| S2 | 59 | 13 | 5 | 376 | 191 |
| S3 | 6 | 11 | 3 | 337 | 188 |
| S4 | 20 | 8 | 0 | 343 | 183 |
| S5 | 12 | 6 | 4 | 330 | 181 |
| S6 | 7 | 6 | 0 | 329 | 181 |
| S7 | 11 | 6 | 0 | 322 | 175 |

오른쪽 두 열은 Smasher의 **공용+현재+다음** 고유 등록 계획이다. 오디오 경로는
공용/층 사이에 중복되므로 단순 합산하지 않는다. 기본 보스 시트 0은 그림이 없다는
뜻이 아니다. S4/S6/S7 등의 전용 렌더러 경로는 해당 층 스크립트 상수에서 투영한다.
미래 층의 기본 시트는 전역 경로 캐시에만 보관하고 라이브 보스 별칭을 덮어쓰지 않는다.

| Smasher S1 지표 | 기준 dcde9b488 / I-1 | I-3 후보 | 전 층 복원 RED |
|---|---:|---:|---:|
| 확정 script 고유 계획 | 338 | 397 | 453 |
| 확정 audio 고유 계획 | 214 | 184 | 220 |
| 현재 층 전환 텍스처 계획 | 59 | 59 | — |
| 다음 층 기본 보스 시트 계획 | 별도 계획 없음 | 5 | — |
| 합성 워밍업 프레임 | 4 | 4 | 독립 작업 제거 시 6 |

기준은 이미 현재 층 스크립트를 제한하므로 다음 층 59루트를 추가한 결과 script가
늘었다. audio는 30경로 줄었다. 전 층 복원 220에는 기존 전역 메타데이터에서 빠졌던
S6 WAV 6개도 포함된다. 위 수치는 캐시 상태에 따라 달라지는 실제 미준비 큐 길이나
로딩 시간 감소율이 아니다. I-1 상한을 I-3 커밋에서 397/184로 명시적으로 갱신하고
다음 층 기본 시트 상한 5를 추가했다. 미래 층 렌더러에서 뒤에 발견하는 텍스처는
이 확정 메타데이터 씰의 합계에 포함되지 않는다. 실제 S2 QA에서는 기본 5개를 포함한
37개 경로가 준비됐으며, 이 추가 준비 비용을 측정 없이 8초 목표 달성으로 해석하지 않는다.

실행 소유자는 `battle_stage_lazy_prewarm.gd`다. 기존 스크립트 레지스트리와 텍스처
배치 수거기를 사용하고, GameAudio는 스트림 준비 후 층 오디오 플레이어를 만든다.
활성 승천탑의 `ROUTE_AIM`, `MAP_TRANSITION`, `NODE_MODAL`, `MAP_OVERLAY`에서만
24ms 협력식 유휴 작업을 허용한다. 전투/비활성 탑에서는 제출하지 않는다. 24ms는
이미 실행 중인 엔진 호출을 선점하는 상한이 아니며 새 로딩 페이싱 캡도 아니다.
유휴 시간에 이미 시작한 먼 층은 전환 전에 끝내 공유 오디오 요청 그룹을 버리지 않는다.

부트 step 17과 실제 층 전환 step 5가 같은 현재·다음 층 장벽을 거친다. 미래 층의
게임플레이 인스턴스, 라이브 층 변경, 영상 시작, 게임 RNG 소비는 하지 않는다.
현재 변형 보스 그림, 수호령 재검증, 인트로/영상, PSO, BGM prime은 기존 전환 소유자가
완료한다. 이번 준비 경로의 범위와 실제 전투 전체 준비 완료를 구분해야 한다.

### 기능 검증

- `i3_focused_green.log`: `Smoke summary: PASS=7 FAIL=0 TOTAL=7`.
  I 예산·7층 장벽, H rev2 실제 전환 요청, F 수호령 전환/동일 층 재검증,
  숙련 비약 47사례·좌표 20사례, S7 오디오, update 계획 소유권 검사.
- `i3_stage7_owner_final.log`: `PASS=3 FAIL=0 TOTAL=3`; S7 귀속·계획·실제 update 드라이버.
- RED: `LOADING_I_ALL_STAGES_REVERSE=1`, `LOADING_I_SKIP_STAGE_BARRIER_REVERSE=1`,
  `LOADING_I_BUDGET_REVERSE=next_texture` 각각 `PASS=0 FAIL=1 TOTAL=1`.
  초기 I-1의 script/audio/texture/frames RED 4개도 별도 로그에 보존했다.
- 실제 registry의 스크립트 종결·캐시 채택, preloaded 텍스처의 중앙 캐시 보관,
  pending 오디오 차단, 미래 인스턴스 미생성을 헤드리스에서 검증했다.
- Vulkan: `LOADING_I_ASSET_VULKAN_QA_OK exit=0 performance_accepted=false`.
  S1을 유지한 실제 S2 준비 경로, 15개 오디오 큐, 미래 게임플레이 인스턴스 0,
  760×750 픽셀 캡처를 확인했다. 증거:
  `D:/tmp/loading_i_dcde9b488/i3_asset_qa_34300_20260907111729808/`.
  첫 캡처의 프로젝트 기본 stretch 문제는 QA 좌표계만 교정해 재촬영했다.
- 전체 headless load GREEN, touched `.gd` 경고 스캔 GREEN, harness verifier GREEN,
  CI/pre-push 두 목록 동일. 전체 경고 스캔·전체 나이틀리 완료 주장은 없다.
- `battle_boot_resource_prewarm_smoke`의 기존 perk overlay 8실패,
  `game_audio_lingpet_acquisition_audio_owner_smoke`의 기존 lazy recovery 3실패는
  별도 `dcde9b488` 기준 트리에서도 동일하게 재현했다. 이 실패를 I 회귀로 합산하지 않는다.
  Smasher 오디오 소유권 검사의 구식 facade 문자열 기대 3개도 기준 소스 실패다.
- 전체 보스 진입 Vulkan wrapper는 `_prepare_battle_scene -> _initialize_battle ->
  GameAudio.setup` 동기 초기화 호출에서 진행이 멈췄다. 소유가 확인된 QA 자식만
  종료했다. 따라서 전체 보스 전환의 실제 렌더 완료는 **미검증**이며 위 S2 자산 QA와
  혼동하지 않는다. 이 기존 wrapper의 실제 게임 자식이 AboveNormal로 바뀐 것도
  관측했다. 새 자산 QA wrapper는 직접 소유한 렌더러의 BelowNormal을 반복 확인하고
  고유 로그를 보존하며 `finally`에서 호출자 우선순위를 복구한다.
  사용자 에디터 PID 42000에는 손대지 않았다.

### 성능 수용 표

| 측정 | 기준 | I-3 | 판정 |
|---|---|---|---|
| 확정→워밍업 벽시계 / 프레임 / 최대 프레임, 각 3레그 | 미측정 | 미측정 | ≤8초 미검증 |
| S1→S2 / S2→S3 / S3→S4 전환, 전후 | 미측정 | 미측정 | +1초 이하 미검증 |
| S4→S5 / S5→S6 / S6→S7 전환, 전후 | 미측정 | 미측정 | +1초 이하 미검증 |
| F1 31종 첫 사용 / 전투 첫 5초 | 미측정 | 미측정 | ≤4ms 및 첫 5초 예산 미검증 |

독점 레인을 확보하지 않았으므로 성능 레그 0, `performance_accepted=false`다.
관제탑 재기반 뒤 동일 소스/캐시 전후 각 3레그를 실행해야 한다. 추가 다음 층 준비와
이미 시작한 먼 층 수거가 전환 비용을 늘릴 수 있으며, 현재 수치로 하한을 추정할 수 없다.
공용·아이템·수호령 준비를 전투 첫 사용으로 미루지는 않았다.

### 후보/트리 상태

I-1 `0a57a6eb6645b7cffa7a1479c1a54f1191524590`, I-2 `ebeb04f27` 뒤에 I-3를
별도 커밋한다. F 수정5 중첩 부트 파일은 작은 연결 헝크로 유지했다. 본 트리 HEAD는
작업 중 `b1aa3b84adf9`로 이동했지만 재기반/착지 신호로 해석하지 않았다.
격리 후보만 커밋하며 본 트리 편집·통합·push는 없다.

검증용 자산·임포트는 기준 Git/LFS 원문 및 원본/sidecar 해시 일치분만 복사했다.
일부 LFS 필터 경로는 이 실체화 때문에 작업 트리에서 M으로 보인다. 자산 변경을
커밋하지 않으며 `.godot` 캐시도 스테이징하지 않는다. 기준 비교 트리는
`D:/codex_tmp/bosspong_loading_i_baseline`의 detached `dcde9b488`이며 보존했다.
모든 원시 로그/역검증/차단 영수증은 `D:/tmp/loading_i_dcde9b488`에 있다.

## 가정과 수용 경계

질문 없이 보수적으로 진행한다. 기존 코드에는 스크립트 및 기본 보스 텍스처의
현재 층 필터가 이미 있다. 모든 큐가 전 층이라는 인계서 가정은 그대로 채택하지
않는다. 공용 콘텐츠를 첫 전투로 미루거나 로딩 페이싱 캡을 추가하지 않는다.
단독 성능 측정은 토큰 소유, companion 0, 03:00 이후 당일 나이틀리 종료 증명,
세트 사이 10분 해제가 모두 충족된 경우에만 유효하다.
