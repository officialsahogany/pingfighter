# 불씨 최종 승리 무혼 나열 — 배치 7-B 후보 보고

2026-09-12. 요청된 회귀 묶음은 **PASS=6 FAIL=2 TOTAL=8, wrapper exit=1**이다. 두 실패는 기준 트리의 GRT-062 씰 문제이며, 후보 복원 후 정방향 6개는 **PASS=6 FAIL=0, exit=0**이다. 기능·픽셀·호스트 CPU 예산은 확인했지만, GRT-062 전체 GREEN과 아래 실제 N 기준 총 노드 예산은 미충족이다. 이 보고는 격리 후보의 증거이며 착지 승인이 아니다.

## 소스와 소유 범위

- 트리: `C:/codex_gate_trees/fb24_e_fx_20260911`.
- 브랜치: `claude/ember-victory-muhon-row-20260912`.
- 기준: 발행 커밋 `a4570a570aa12334308822aa8c4b5f718bf914bf`의 부모 **`ad68b4484c7353d028ac92e93c0d522f381a1c3d`**이다.
- 기존 트리 tip `7ae4417dc20866717ea9747d41abc92b01583669`에서 승인된 기준으로 신규 브랜치를 만들었다. 기존 추적 M 367건은 보존하고 작업 경로만 커밋한다. 본 트리 편집·통합·푸시는 수행하지 않았다.
- 변경된 기존 import의 `dest_files` 195개를 본 트리의 해당 파생 캐시에서만 시딩했다. robocopy exit=1(복사 성공). 본 트리 에디터에 대한 import 실행·종료는 없었다.
- 새 런타임 비트맵·효과음·플레이어 문구가 없다. 부트 프리웜 호출 경로와 용량 16을 유지한다.

## 구현

`battle_scene_match_flow_driver`의 기존 경제 선지급/보상 기록을 그대로 사용한다. `ember_victory_fx_host`가 상단 보스 소켓의 불씨를 차례로 발췌하고, 각 Sprite2D를 무혼 보옥으로 재사용해 창 가운데 나열한 뒤 왼쪽부터 HUD에 귀속한다. 기존 `+N` 라벨은 제거했다.

`battle_scene_scoreboard_update_driver`의 process 경로가 연출 시간을 소유한다. 완료 시에는 pending만 세우고 `battle_frame_flow_controller`의 physics 경로에서 기존 게임 진행 callback을 한 번 소비한다. 두 경로의 이중 시간 진행을 씰로 검출한다. 기존 7점제 경로는 기존 update 호출을 유지한다.

| 항목 | 후보 동작 |
| --- | --- |
| 발췌 | 0.25초 시작, 0.16초 간격, 점등 0.18초와 비행 0.42초 |
| 변환·홀드 | 각 보옥 변환 0.18초, 마지막 변환 뒤 0.35초 |
| 귀속 | 0.20초 간격, 비행 0.48초, 마지막 도착 뒤 0.40초 |
| N=3 | 총 2.98초, 도착 `[2.18, 2.38, 2.58]` |
| N=8 | 총 4.78초, 도착 `[2.98, 3.18, 3.38, 3.58, 3.78, 3.98, 4.18, 4.38]` |
| N=1~16 | C 간격 압축으로 모두 5.2초 이내, 보옥 생략 없음 |
| HUD | 실제 draw와 공개 center/radius helper가 같은 식 사용, 도착마다 표시 +1·아이콘/숫자 0.25초 펄스 |
| 발광·소리 | 보라→청록→금 HSV 발광 0.35초, 불티 8개, 기존 보상 큐는 첫 도착에 한 번 |
| 스킵 | 즉시 settled와 마지막 발광 1회로 스냅, 0.4초 꼬리 뒤 finish 1회, 중복 입력 재생 없음 |
| LOD | 발췌·나열·귀속·수치 유지, 불티 억제 및 단색 보라 발광 |
| HUD 부재 방어 | 창 왼쪽 위로 귀속, 숫자는 증가하며 HUD 펄스·도착 발광은 억제 |
| 정리 | 기존 등록 스코프와 tear_down 경계 유지, 자식 가시성·도착/생성/버스트 카운터 초기화 |

샘플러에는 컨테이너·노드·리소스·Tween 생성이 없다(소스 검사 및 샘플 전후 노드 수 고정 확인; 힙 할당 추적기를 돌린 결과는 아니다). 즉시 드로우로 FX를 추가하지 않았다. 기존 필러 드로어만 아이콘/숫자 펄스를 그린다. 전체 뷰포트 폭의 클립을 실제 framebuffer px로 변환하고 GPU tail의 visibility_rect도 같은 캔버스 범위를 사용한다.

## 검증 결과와 원본 로그

아래 로그와 캡처는 이 격리 트리의 ignored `.godot` 아래에 보존했다. 커밋에는 재현 가능한 probe/wrapper/analyzer와 이 보고를 포함하고, QA 캡처를 새 런타임 비트맵으로 등록하지 않는다.

| 검사 | 실제 결과 | 로그 |
| --- | --- | --- |
| 요청 회귀 8개 | PASS=6 FAIL=2, exit=1 | [aggregate](../godot/.godot/ember_7b_focused_green.txt) — 파일명과 달리 실제 RED 로그 |
| 후보 복원 후 정방향 6개 | PASS=6 FAIL=0, exit=0 | [positive](../godot/.godot/ember_7b_positive_final.txt) |
| 신규 나열 씰 | PASS=482 FAIL=0, N=3/8 × 외부/내부 HUD | 위 positive |
| 기존 승리 씰 | PASS=45 FAIL=0, 기존 취소/7점제 포함 | 위 positive |
| 역방향 | +1 투영을 임시로 끊으면 PASS=437 FAIL=45, suite PASS=0 FAIL=1, exit=1; 복원 후 GREEN | [intentional RED](../godot/.godot/ember_7b_reverse.txt) |
| GRT-062 맵 경계 기준 재현 | 기준 runtime에서도 같은 오류 12개, 후보 오류와 차이 0, exit=1 | [baseline](../godot/.godot/ember_7b_map_baseline.txt) |
| 터치 GDScript 경고 | 11개, warning=0, exit=0 | [warning](../godot/.godot/ember_7b_warning_final.txt) |
| 최종 headless load | graceful headless shutdown complete, exit=0 | [load](../godot/.godot/ember_7b_headless_final.txt) |
| harness | mirror 64 files, 10 tests, `agent harness verification: ok`, exit=0 | [harness](../godot/.godot/ember_7b_harness.txt) |
| CI/pre-push | 두 목록 494개, 차이 0; 불변 Git tree 검증 exit=0 | 아래 인벤토리 영수증 |

정방향 6개는 `ember_victory_muhon_row_smoke`, `feedback24_e_ember_victory_smoke`, `tower_battle_muhon_hud_smoke`, `tower_victory_margin_muhon_reward_smoke`, `scoreboard_update_driver_smoke`, `ember_scoreboard_burn_out_audio_smoke`이다. nightly/full-suite는 실행하지 않았다.

GRT-062의 `battle_fx_scope_contract_smoke.gd`는 기준에 없으며 기존 `focused_smoke_inventory_allowlist.txt`에 유예 등록되어 있다. `battle_fx_map_boundary_smoke.gd`의 12개 실패는 Hermes/electrocution/molotov 정리, rain 생성 2건, web 정리/재사용, supply/warp/meteor_locked/EMP 경계 확인이다. 후보의 정확한 runtime diff만 apply_patch로 잠시 역적용하여 기준 결과를 얻고 다시 복원했다. 별도 소유자의 기존 결함을 이번 커밋에서 확장 수리하지 않았다.

## 실창 Vulkan 픽셀

Godot 4.6.2, Vulkan Forward Mobile, RTX 5070. 실제 MainScene·사설 userdata·정상 durable checkpoint fixture로 득점을 주입하고 실제 최종 승리 진입과 경제 정산을 확인했다. 그 뒤에만 시간을 정지해 같은 시점의 ON/OFF 캡처를 얻고, 마지막에 시간을 복구해 실제 finish handoff를 확인했다. 프레임 사이 자연 재생 전체를 영상으로 검증했다는 뜻은 아니다.

| 실행 | 실창 크기 | 실제 득점 | 실루엣 | 도착 환형 채도 차이 | 좌 필러 비행 픽셀 | 종료 보옥/숫자 | 결과 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| R3 | 2020×1246 | 3 | 3 | +0.106206 | 747 | 0 / 3 | wrapper=0, analyzer=0 |
| R8 | 2020×1246 | 8 | 8 | +0.106199 | 571 | 0 / 8 | wrapper=0, analyzer=0 |
| L3 | 760×750, LOD 강제 | 3 | 3 | +0.116493 | 해당 없음(내부 HUD) | 0 / 3 | wrapper=0, analyzer=0 |

세 실행 모두 나열 완료 시 잠정 창 바깥의 변경된 보라 픽셀 0, 종료 시 창 안 보라 픽셀 0이다. 나열/확대 캡처를 직접 확인했으며 `+N` 보상 문구가 없다. 귀속 중/도착 시 아직 비행하는 보옥은 창 밖으로 이동하는 정상 상태다.

캡처 디렉터리(각 디렉터리의 `battle.json`, `priority_receipt.json`, `stdout.txt`, `stderr.txt`, `pixel_metrics.json`도 보존):

- R3: [나열](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_63164_20260912010710952/row.png), [비행](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_63164_20260912010710952/flight.png), [도착](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_63164_20260912010710952/arrival.png), [종료](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_63164_20260912010710952/end.png), [2배 확대](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_63164_20260912010710952/row_window_2x.png).
- R8: [나열](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_64160_20260912010825736/row.png), [비행](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_64160_20260912010825736/flight.png), [도착](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_64160_20260912010825736/arrival.png), [종료](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_64160_20260912010825736/end.png), [2배 확대](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_64160_20260912010825736/row_window_2x.png).
- L3: [나열](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_23560_20260912010226607/row.png), [비행](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_23560_20260912010226607/flight.png), [도착](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_23560_20260912010226607/arrival.png), [종료](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_23560_20260912010226607/end.png).

각 디렉터리에 `row_off.png`, `flight_off.png`, `arrival_off.png`, 실제 전환 후 `handoff.png`도 있다. OFF는 같은 실제 장면에서 해당 호스트/헤일로만 숨겼다. 플레이필드 밖 비행 판정은 OFF와의 차이 픽셀을 사용하여 필러의 기존 보라 HUD를 오검출하지 않는다.

판정 보정도 보존했다. R8 최초 단순 군집 판정은 8개 몸체(1,523~1,732px) 외에 중앙 매듭에 비친 13px를 세어 9개로 RED였다. 최종 판정은 목표 보옥 원 면적의 10% 이상을 실루엣으로 정의한다(R3 348px, R8 188px, L3 125px). 작은 군집도 `small_components`로 남겼으며 R8 최초 결과는 `pixel_metrics_unfiltered_rejected.json`에 보존했다. 수치나 캡처를 삭제하여 양성 결과만 고르지 않았다.

## 호스트 비용 A/B

[전체 960개 raw sample 및 4개 leg](../godot/.godot/ember_batch7b/stutter_f_probe_ember_row_30404_20260912005702016/battle.json)의 `ember_row_perf`를 참조한다. 같은 실제 장면·해상도·N=8에서 기존 수렴 호스트(기준 소스 복제 fixture)와 후보 호스트를 각각 미리 준비하고, **A-B-B-A** 순으로 각 240개 process frame에 샘플했다. timed leg 중 PNG readback은 없다. 전 구간 보존, 제외 표본 0개다.

| leg | 호스트 | 표본 | 평균 ms | 최대 ms |
| --- | --- | --- | --- | --- |
| 0 | 기준 | 240 | 0.019833 | 0.051 |
| 1 | 후보 | 240 | 0.053096 | 0.203 |
| 2 | 후보 | 240 | 0.051563 | 0.084 |
| 3 | 기준 | 240 | 0.018958 | 0.055 |

평균 합산은 기준 **0.019396ms**, 후보 **0.052329ms**, 차이 **+0.032933ms**다. 새 연출은 더 비싸지만 후보 평균은 0.3ms 이하이다. BattlePerf `process.ember_row_ab.baseline`은 480회/9,501us, `process.ember_row_ab.candidate`는 480회/25,296us(평균 0.0527ms, 라벨 마감 오버헤드 포함)다.

이 증거는 정지된 실제 장면에서 시간축을 순차 샘플한 **process 호스트 CPU 비용**이다. 전체 프레임 시간·GPU·스턱 개선이나 무경합 성능을 의미하지 않는다. 실행은 lane flag 부재를 확인하고 BelowNormal로 검증했다(실제 엔진 PID 9412, console PID 13600). 다른 에디터는 종료하지 않았고 `processes_before.json`을 보존했다. 일반 process 라벨에는 캡처 동안의 zero-delta 표본도 있으므로 그 평균을 자연 재생 성능 증거로 사용하지 않았다.

## 차이와 관제탑 확인 지점

1. **총 노드 제한 미충족:** 고정 부트 풀 용량 16을 유지해 자식은 Sprite2D 32개+GPUParticles2D 1개=33개다. 활성 표현은 최대 `2N+1`이고 샘플 중 노드 생성은 없지만, 전체 자식 수를 실제 N에 대입한 `2N+8`(N=3:14, N=8:24)은 만족하지 않는다. 씰의 풀 예산은 용량 16 기준이며 이를 실제 N 총 노드 예산 통과로 대체하지 않는다. 엄격 총 노드 제한이 필요하면 고정 풀 보유 정책과 함께 조정해야 한다.
2. **7-A 결합 미검증:** 실제 캡처 배경은 기준의 2창 크롬이다. 보옥은 지정된 `WINDOW_RATIO=Rect2(0.25,0.30,0.50,0.38)`에 맞췄으며 중앙 보옥/헤일로가 기존 중앙 구분선과 겹친다. 7-A 단일 창과 결합한 최종 먹선/구도 수용은 관제탑 착지 시 별도 확인 대상이다.
3. **밀집 N 크기 보정:** N=8에서 실루엣이 붙지 않도록 지름을 `min(46*scale, pitch*0.86)`로 줄였다. N개 표시와 좌→우 순서는 유지하며 이 보정은 2배 확대 캡처로 확인했다.
4. **기준 씰 RED:** GRT-062 두 씰 문제는 위 원본 로그와 기준 대조 결과를 함께 전달한다. 전체 게이트 GREEN으로 착지 보고하지 않는다.

초기 실패도 `.godot/ember_batch7b/`에 보존했다: `59496_20260912004622782`는 probe 타입 추론 오류, `61228_20260912004649798`와 `34876_20260912004929768`는 창 크기/정상 durable base 누락, `65220_20260912005156546`와 `52172_20260912005253810`는 fixture의 stage1 빈 variant 정규화 문제다. QA fixture를 수리했으며 생산 저장 게이트는 우회하지 않았다. `47328_20260912005415352`의 최초 RGB 발광은 환형 채도 차이 -0.000171로 거부했고 HSV 보간과 베이크 가시 반경 보정 후 최종 세 실행에서 기준을 통과했다.

재현: `godot/`에서 `./tools/run_ember_victory_muhon_row_qa.ps1 -Resolution 2020x1246 -Count 3`, N=8에는 `-Count 8`(비용 비교는 `-Perf`), 내부 LOD는 `-Resolution 760x750 -Count 3 -ReducedFx`. 이어 `py tools/analyze_ember_victory_muhon_row_qa.py <출력 디렉터리>`를 실행한다. analyzer 의존성은 numpy/Pillow/scipy이다. wrapper는 `-AllowDuringPlay`, 실제 엔진 BelowNormal 검증, 고유 로그와 userdata, 종료 후 환경/우선순위 복구를 포함한다.

인벤토리 영수증: 정확한 19개 작업 경로만 stage한 tree `e9c7c9838b267ab859862834afad49eeab8c611a`에서 `tests=494 missing=5 allowed=5 new=0 stale=0 errors=0`, exit=0 ([원본](../godot/.godot/ember_7b_inventory.txt)). 이후 이 영수증 문장만 갱신했고 목록·테스트 경로는 동일하다. scoped/cached `git diff --check`는 exit=0이다. 최종 후보 SHA는 이 보고를 포함한 지정 브랜치 tip이며 사용자 응답으로 전달한다.
