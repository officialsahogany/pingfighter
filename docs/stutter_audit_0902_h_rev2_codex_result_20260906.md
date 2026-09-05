# 끊김조사 0902 배치 H 수정2 결과 — 전환 정지 해결, 600프레임·빈손 비율 RED

작성 2026-09-06 KST. H 수정2 지시문과 관제탑 중간 리뷰 1~5에 대한 후보 보고다.
**H2-1 전환 최대 단일 프레임은 3/3 GREEN. H 수정2 전체 수락은 RED다.**
600프레임은 0/3, 빈손 ≤20%도 0/3이다. 이 문서를 전체 수락이나 사용자 실플레이 인증으로 사용하지 않는다.

## 1. 후보와 측정 기준

- 후보 브랜치: `codex/stutter-h-rev2-36cfa0b0e-20260905`.
- 편집 트리: `D:\codex_tmp\bosspong_stutter_h_rev2_36cfa0b0e`.
- 시작 HEAD: `36cfa0b0ea4995d2114f6efa84de5a2df0791ac1`. G 게이트를 이 HEAD로 갱신하고 후보 변경만 적용했다.
- 측정 트리: `D:\codex_tmp\bosspong_g_gate_4e6817c99`. 본 트리 WIP는 가져오지 않았다.
- `battle_resources.gd`는 시작 HEAD 그대로다. 후보·게이트·HEAD blob 모두 `13fca588907692d57b9b67b0fc587cd640db3c08`.
- 재확인 시 본 트리 HEAD는 `081ea7fb04b96f5a10955b21a4a107ded19306e2`로 진행해 있었다. 후보를 그 새 HEAD에 재기반하거나 착지하지 않았다.
- Godot 4.6.2 / Vulkan Mobile / RTX 5070 / Ryzen 7800X3D, D 드라이브 exFAT. 기존 import/shader 캐시를 재사용한 fresh process 측정이다. OS·GPU 캐시를 지운 cold-disk 실험은 아니다.
- 엔진은 다른 Godot과 순차 실행했다. 최종 G 전 레그 `companion_before=[]`, `companion_during=[]`, engine exit 0, serious 0, exit leak lines 0.
- G 래퍼가 BelowNormal을 감시·재적용했다. 각 레그의 엔진 초기화 중 AboveNormal 변경 1회가 기록됐으며 확정 전 복구됐다. 원시 `run.json`에 이 기록을 남겼다.
- 증거 루트: `D:\tmp\stutter_audit_0902\h_rev2_20260905`. 아래 raw 디렉터리는 게이트의 `godot/.godot/codex_captures/` 기준이다.

## 2. 최종 연속 3레그

동일 최종 소스, attribution / `-Repeat 3 -StopAtWarmup`, Smasher S1 / dwell 1초.
최종 matrix: `stutter_g_matrix_21488_20260905180946322`.

| 레그 | 프레임 | 벽시계 s | p50 ms | 전체 최대 ms | 확정→첫 로딩 렌더 구간 최대 ms | sync script 최대 ms | 빈손/분류 가능 | companion |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 691 | 14.160 | 14.127 | 177.155 | 177.155 | 0.011 | 269/544 = 49.45% | 0 |
| 2 | 729 | 13.969 | 13.914 | 145.538 | 125.913 | 0.009 | 315/581 = 54.22% | 0 |
| 3 | 700 | 13.434 | 13.912 | 147.982 | 128.326 | 0.012 | 286/553 = 51.72% | 0 |

Raw: `stutter_g_43992_20260905180949843`, `stutter_g_26140_20260905181012402`, `stutter_g_47996_20260905181034387`.
수집 성공과 수락 판정을 구분하도록 분석기는 임계치 미달을 종료 코드에 반영한다.
`final_analysis.json` の `--require-h-rev2` は exit **2**、`h_rev2_acceptance_3_of_3=false`。
수집 래퍼의 terminal은 `STUTTER_G_MATRIX_COLLECTED exit=0 matrix=attribution legs=3 acceptance=diagnostic_only`다.

첫 로딩 화면은 실제 loading renderer의 draw 뒤 render-server 제출과 다음 wall-frame 경계까지 확인한다.
이 구간의 **최대 단일 프레임**을 250ms와 비교한다. 로고를 포함한 확정→첫 loading 렌더의 총 경과는
5.818/5.843/5.823초다. 250ms 안에 loading 화면으로 진입했다는 의미가 아니다. 모니터 광학 측정도 아니다.
FPS·물리 틱·로고/전투 연출 시간은 바꾸지 않았다.

앞선 소스의 `final_seal`, `final_owner`, `final_cached_owner` 행렬은 최종 표에 섞지 않았다.
Node 소유권 및 반복 조회 수정 이전 자료이며, p50/벽시계가 실패한 행도 원시 로그에 보존했다.

## 3. 전환 프레임 원인과 분해

| 계측 구간 ms | 시작 HEAD 진단 1회 | 최종 1 | 최종 2 | 최종 3 |
|---|---:|---:|---:|---:|
| entry 등록 전체 | 358.789 | 4.128 | 4.189 | 4.139 |
| PackedScene 획득 | 355.041 | 0.003 | 0.004 | 0.004 |
| instantiate | 1.938 | 0.225 | 0.216 | 0.193 |
| scene commit | 0.788 | 0.599 | 0.563 | 0.559 |
| startup lookup | 196.193 | 0.047 | 0.040 | 0.044 |
| ready chain 전체 | 4742.268 | 29.318 | 24.434 | 26.783 |
| first-draw 모듈 lookup | 4324.932 | 0.239 | 0.225 | 0.228 |
| boot step 0 등록 | 미분리 | 0.001 | 0.001 | 0.001 |
| 첫 process | 112.165 | 24.828 | 18.871 | 9.897 |
| 실제 첫 loading draw | 미분리 | 8.262 | 8.544 | 8.400 |

중첩 구간이므로 합산하지 않는다. 시작 HEAD의 주원인은 인스턴스화 자체가 아니라 ready의 cold script lookup이었다.
특히 `battle_perf_logger`의 동기 load가 약 4.323초를 점유했다. 기준 raw는 `stutter_g_32648_20260905133257158`이며,
834프레임 / 29.627초 / 최대 6.293초다. 계측만 추가한 1회 진단이므로 동일 HEAD 전후 3/3 A/B로 부르지 않는다.
발행된 H 수정1 3레그(579/636/641, 최대 3.59/4.18/3.74초)는 별도 시점의 참고치다.

최종 등록 내부는 script metadata 2.230~2.522ms, audio metadata 0.601~0.699ms다.
334 script와 213 audio의 큐 등록 ≤2프레임, script/audio 8개 한도, terminal get 소유권은 전 레그 GREEN이다.
등록 시각과 실제 엔진 admission 시각을 혼동하지 않는다. 요청이 큐에 등록됐다고 모든 컴파일이 동시에 시작하는 것은 아니다.

전환 준비를 끈 역검증에서는 최대 4.201초가 재현됐다(`stutter_g_32408_20260905174517793`).
PackedScene 1797.466ms, startup lookup 1588.348ms, ready 2054.183ms, perf logger lookup 276.997ms였다.
459프레임이라는 작은 숫자는 화면이 갱신되지 않은 4.2초가 포함된 결과이므로 개선으로 해석하지 않는다.

## 4. 구현과 소유권

- 메뉴 root requester가 main PackedScene, 첫 프레임 script bundle, 로고를 소유한다. 캐릭터 선택 준비 중 시작하고,
  메뉴 재진입·취소에도 요청 소유권과 완료 자원을 유지한다. 씬 변경은 보관한 PackedScene으로 실행한다.
- 추가 준비 목록은 boot/update plan, active/mythic helper registry, HUD/actor/stage/Lingpet/core catalog,
  result service registry에서 파생·중복 제거한다. 남은 기둥 렌더러도 이 catalog 경로로 포함했다.
  `stage1_pillar_ui_renderer`, `pillar_status_orb_renderer`, `stage1_fallback_pillar_renderer` 등의
  script 요청·완료를 최종 세 레그에서 확인했다. 이들의 준비 worker 시간과 render-thread sync 시간을 구분한다.
  선택 캐릭터·현재 스테이지 필터를 유지하고, 기존 plan이 명시한 공통 의존성은 보존했다.
- 실제 lazy perk 소비자와 준비 경로가 `runtime_perk_lazy_script_registry.gd`를 공유한다.
  PSO script 경로는 warmup plan 소유이며 result services 앞에서 요청한다. PSO 노드·렌더 장벽은 원래 위치다.
- 하나의 지속 worker가 완전한 script root를 순차로 끝내고 preload/base-script graph를 공개한다.
  완료되지 않은 자식 Script를 캐시에서 조기에 인스턴스화하지 않는다. 초기 병렬 root 실험은 부분 컴파일된
  자식의 `GDScript.new` 오류 340건을 냈으므로 폐기했다. 이를 하드웨어 컴파일 락의 증명으로 부르지는 않는다.
- 준비된 독립 자산 캐시를 loading 24ms / 기존 logo callback 8ms의 협력식 예산에서 진행한다.
  update/ball/draw 순서, owner context 적용, 노드 연결, intro/PSO, 초기화·첫 redraw 장벽은 유지한다.
- 텍스처는 최대 24 요청·imported storage 64MiB admission, 초과 자원 1개 단독 허용이다.
  이 크기는 파일 저장량이며 RAM/VRAM 상한이 아니다. rail/egg/acquire 시트를 그룹 요청하고 준비된 큰 항목을 먼저 제출한다.
- boot audio header/intake 검사는 기존 terminal harvester에서 실행하며 결과를 원래 job에 돌려준다.
  `.import`가 없는 WAV의 기존 fallback도 유지한다. 캐시 확인은 재동기 load 대신 완료한 자원의 참조를 사용한다.
- boot 중 ESC·gamepad pause·마우스 입력은 cold modal을 만들기 전에 소비한다. F11 등 system shortcut은 유지하고
  boot 완료 후 기존 입력 라우팅으로 돌아간다. 실제 input controller 호출과 반대 상태로 스모크에서 확인했다.
- 레지스트리 준비는 실제 script의 native base가 RefCounted인 경우만 detached instance worker에 넘긴다.
  Node/Control은 script 준비에서 멈추고 씬 소유자가 생성·연결한다. 완료·타입 결과는 캐시해 반복 조회하지 않는다.
  이 경계 누락으로 중간 후보 F에서 prologue Control 1개가 잔류했으며, 상세 로그로 소유자를 찾고 수정했다.

## 5. 빈손 프레임과 직렬 하한

| 관측량 | 최종 1 | 최종 2 | 최종 3 |
|---|---:|---:|---:|
| 직렬 root load 누적 ms | 15685.942 | 15576.443 | 15185.896 |
| 그중 확정 전에 끝낸 부분 ms | 1935.420 | 1886.129 | 1923.574 |
| 확정 이후 남은 직렬 service ms | 13750.522 | 13690.314 | 13262.322 |
| 계측 step 작업 누적 ms | 5832.248 | 5115.929 | 5023.761 |
| 빈손 중 독립 작업 모두 완료 | 159 | 159 | 154 |
| 빈손 중 script worker root 실행 중 | 244 | 299 | 278 |
| 빈손 중 PSO 렌더 장벽 대기 | 31 | 31 | 31 |
| 빈손 중 logo callback | 3 | 6 | 14 |
| 빈손에서 egg runtime root 관측 | 46 | 51 | 44 |
| 빈손에서 stage1 actor renderer root 관측 | 18 | 20 | 19 |

빈손 분류들은 겹치므로 합산하지 않는다. 남은 독립 자산 캐시가 있지만 해당 script/texture를 기다리는 프레임과,
준비 목록의 독립 작업이 모두 끝나 더 채울 작업이 없는 프레임을 `empty_wait_inventory`로 구분했다.
현재 카운터에는 logo의 독립 작업 callback도 포함하므로 H 수정1의 분모와 완전히 같은 관측 범위는 아니다.

**조건부 이론 하한:** 측정한 root service 시간을 고정하고 현재의 root 직렬 정책 및 전체 요청 완료 계약을 유지하면,
확정 뒤 전체 큐 완료에는 최소 13.26~13.75초의 남은 service가 필요하다. root graph 공개·main 처리 등은 이 밖의 비용이다.
현재 실행의 PSO root는 확정 후 11.462~11.900초에 시작해 255~278ms 걸렸다. PSO node는 그 뒤 기존 장벽을 통과한다.
따라서 독립 작업만 더 채워 이 직렬 총량을 없앨 수는 없다. 빈손 20%를 맞추려고 작업을 잘게 지연하거나 첫 사용으로 미루지 않았다.

이 값은 **현재 정책의 조건부 하한**이다. 순수 compiler CPU, compiler lock, 디스크 대기 시간을 ETW 등으로 분리하지 않았다.
전역 최적 스케줄의 하한이나 하드웨어상 600프레임 불가능 증명으로 확대하지 않는다. p50은 일정 frame interval이 아니므로
13.9ms로 나눠 엄밀한 최소 프레임 수를 만들지도 않는다. 600프레임과 빈손 20%는 미달 상태 그대로 남긴다.

대표 남은 poll 라벨은 perk overlay asset readiness 189/228/210프레임(누적 작업 약 18ms), active assets_02 77/77/77,
character info 65/65/65, stage resources weather 표면 라벨 49/52/53, PSO 34/34/34다.
weather 라벨에는 등록 소비자의 script/instance 장벽도 포함된다. 표면 이름만 보고 날씨 계산 비용으로 해석하지 않는다.
큰 root는 perk overlay 1.51~1.60초, transition bundle 1.47~1.48초, Tower flow 1.01~1.16초였다.
자세한 경로·시각·대기 목록은 `stutter_g_matrix_21488_20260905180946322_compact.json`에 있다.

## 6. 회귀 검사와 남은 기준 실패

수류탄 실제 획득→서브→KEY_1 첫 사용을 Node 소유권·완료 캐시 수정 후 확인했다.
F raw `stutter_f_probe_battle_22964_20260905180503656`은 wrapper exit 0,
leaf 0.138ms, 실제 호출 1회, 첫 사용 sample 및 전체 12개 log window의 ≥250ms component label-window 0이었다.
140프레임 첫 사용 ring과 Vulkan `final.png`를 확인했다. 전투 필러·캐릭터·HUD가 렌더됐다.
display owner의 실제 출력은 3072×1670이므로 760×750 캡처나 픽셀 전후 동일성으로 인증하지 않는다.
이후 마지막 변경은 준비 중인 consumer의 native-base 판정 결과를 보관하는 캐시 추가다.
그 변경까지 포함한 소스의 최종 G 3레그·focused smoke·warning·headless load는 완료했지만 F 첫 사용 재실행은 아래 사유로 유예했다.
따라서 F 결과를 마지막 source revision의 전체 전투 회귀 통과로 확대하지 않는다.

- H2 전환/재진입/terminal owner/캐릭터 필터/입력/로고 예산/audio negative intake/Node 소유권 스모크 GREEN.
- H loading frame count, H rev1 requests, E rev1 pacing, battle boot resource prewarm, pause menu input, system shortcut input GREEN.
  E rev1의 예전 정확한 함수 선언 문자열 검사는 선택 인자 추가를 허용하는 접두 비교로 수정했고 재검사했다.
- 인접 pre-intro stage input 스모크는 HEAD 그대로의 F9 5점 기대값 3건이 RED다. 현재 HEAD의 승리 점수는 7이며
  해당 router/test/점수 owner는 후보에서 수정하지 않았다.
- import preference 스모크는 28건 모두 기존 PNG의 committed `.import` sidecar 누락이다. 후보 외 자산/sidecar는 수정하지 않았다.
- 수정한 `.gd` 28개 warning scan GREEN. full warning scan 및 전체 nightly 412개를 실행한 것으로 부르지 않는다.
- CI와 pre-push focused 목록 412/412 일치. `godot-ci.yml`의 실제 diff는 **+1/-0**이며 줄바꿈 전체 정규화가 아니다.
- `git diff --check` GREEN. 최종 source headless는 `headless_final_type_cache.log`의
  `Godot headless load check passed.` / wrapper exit 0이다.
- 최종 H2 전환 및 boot resources 재검사는 `smoke_final_type_cache.log`의
  `Smoke summary: PASS=2 FAIL=0 TOTAL=2` / `All Godot smoke tests passed.` / wrapper exit 0이다.

F 시작 HEAD 비교 `stutter_f_probe_battle_25520_20260905175443271`은 leaf 0.157ms였으나 다른 `GDScript.new` 오류로 wrapper RED다.
후보의 중간 prologue 잔류를 이 기준 오류와 같다고 처리하지 않았다. 비교는 후보 소스 21파일만 임시 역패치했고,
검사 후 전부 복원하여 검사 전 SHA256 일치를 확인했다. 본 트리 WIP와 게이트의 기존 asset/cache는 보존했다.

### 실행 유예와 미검증

마지막 F 재실행·F clear·마지막 source의 transition-off 추가 재실행에 앞서 다른 세션의 본 트리 editor/game이 시작됐다.
순차 실행 지시에 따라 추가 엔진을 띄우지 않았다. preflight raw `stutter_g_7648_20260905181736366`은
`STUTTER_G_BLOCKED exit=3 reason=exclusive_environment_required`다. 에디터/게임을 종료시키거나 import를 경쟁 실행하지 않았다.
앞서 F 재실행 명령 2건은 PowerShell 배열 조합 오류로 `invalid arguments`에서 종료됐으며 측정 자료에서 제외했다
(`stutter_f_probe_battle_32420_20260905181157236`, `stutter_f_probe_battle_32420_20260905181200216`).
수정한 명령의 실행은 위 preflight에서 차단됐다.

F clear 하이라이트 첫 프레임은 이번 최종 source에서 미검증이다. H 수정1 발행 보고서의 HEAD/후보 양쪽
`highlight never became active; no first-frame proof`, wrapper exit 1 / serious 6은 기존 기준 실패 기록으로만 인용한다.
이번 후보의 새 실행 결과로 제시하지 않는다. 전체 item/character/stage 행렬, 전체 nightly, 사용자 실플레이도 미검증이다.

## 7. 재현과 인계 범위

게이트 `godot/`에서 다른 Godot이 없는 것을 확인하고 다음을 실행한다.

```powershell
./tools/run_stutter_g_matrix.ps1 -Matrix attribution -Repeat 3 -StopAtWarmup
py -X utf8 ./tools/analyze_stutter_h_loading.py <leg1> <leg2> <leg3> --require-h-rev2 --output <unique-analysis.json>
./tools/run_stutter_g_matrix.ps1 -Matrix attribution -Repeat 1 -StopAtWarmup -HRev2Variant transition_off
```

수집 로그는 `final_type_cache.log`, 분석은 `final_analysis.json`, 대기 요약 재현 스크립트는 증거 루트의
`compact_final_evidence.py`다. `events.tsv`, `wall_frames.tsv`, `loading.json`, `run.json`을 함께 보존했다.
후보 브랜치 커밋만 제공한다. 착지·push·F5 사용자 실플레이는 관제탑 소관이며 이 작업에서 수행하지 않았다.
