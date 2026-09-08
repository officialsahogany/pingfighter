# 끊김조사 0902 배치 F 수정5 — 2026-09-07 진행 증거

기준 인계서: `stutter_audit_0902_f_rev5_codex_handoff.md`.
편집 트리: `D:\codex_tmp\bosspong_stutter_f_rev5_365fcf63b`.
후보 브랜치: `codex/stutter-f-rev5-365fcf63b-20260907`.
최초 기준 HEAD: `365fcf63be2efbe256460b9b554efae750c3ea24`.
증거 루트: `D:\tmp\stutter_audit_0902\f_rev5_20260907`.
본 트리 WIP는 포함하지 않았다. 착지는 관제탑 소관이다.

9/9 재기반: 사용자 지정 `a4b89184b1da330fed2234d6355257bb2653804a` 위로 기존 브랜치를
재기반했다. 검증·측정 소스는 `4e9630aceed0c5e203b14e039a76b2df10f6be92`다.
표준 게이트는 16개 집중 smoke, 27개 경고 0, headless, diff 검사 통과다.
새 정본 8레그는 모두 실행했지만 **S4 L2의 ≥250ms 창 3개로 수용 실패**다.
S1은 1/0, S2·S3는 각각 0/0, S4는 0/3이다. 환경 유효 8/8이며 실패 레그를
환경 오류로 제외하지 않는다. 아래 과거 수치는 각 원본 소스의 기록으로 보존하고
새 조합의 수치로 재라벨하지 않는다. 현재 조합의 착지 성능 씰은 없다.

- 런타임 후보: `e51b2cfe947c74a19dcb89e9a2a50a0a0f857df6`.
- 검증/하네스 후보: `d41ad32105f205a95c0ed28c3503a87399eb930e`.
- F5-1은 `892f9a6f5`에서 **후보 성능 게이트 충족**이다. 추가 RNG 수리 뒤 S4 교차
  2쌍의 전체 재시작 1.549/1.594ms, 점수·상태·RNG 동등성을 확인했다.
  F5-1 범위만 `performance_accepted=true`이며 전체 F 수정5 완료나 착지 선언은 아니다.
- F5-2는 `dc637410f`에서 **후보 성능 게이트 충족**이다. S2 기본 보스/Tower 분할과
  비선택 스킬 설정 readiness 수리 뒤, S1~4 × 2 / 120초 정본 전체 로그의 ≥250ms
  창은 여덟 레그 모두 0이다. 상세 증거·환경·소스·실제 캡처를 9/9 확인했다.
- 사용자 명칭 F5-3 디버그 후속은 9/9 수리와 기능 RED/GREEN·경고·load·S1/S3 실제
  입력/렌더 검증을 완료했다. 기능 수용이며, 에디터 동반 진단 시간을 성능 수치로
  수용하지 않는다. 재기반 소스에서도 실제 S3 정·역 입력 28회와 PNG 15개로
  기능 수용을 재확인했다. 디버그 준비를 포함한 정본 8레그의 성능 판정은 위 실패다.

## 판정 경계

- 관제탑은 수정4 S1~4 더블링 수용 기준을 통과로 접수했다.
  레그별 12/12 <15%, 합산 S1~3 각 0/177, S4 2/176이다.
  S4의 부족한 1창은 정지 항목으로 다룬다. 비율 판정을 다시 막지 않는다.
- 원 인계서에서 F8은 S4 재시작 `build_deps` 1900.350ms 때문에 미통과였다.
  현재 F5-1 후보 수리는 위 교차 측정으로 봉인했으며, 부트 정지 F5-2 수용은 별도다.
- 아래 실플레이는 사용자 제공 LOG+SAMPLES 진단 자료이다.
  플래그 전부 OFF인 판으로 바꾸어 표기하지 않는다.
- 수정5 후보의 첫 단독 S4 교차 측정은 아래 2026-09-08 기록에 추가했다.
  토큰 레인을 준수했으며, 이동된 사용자 성능 플래그는 복원하지 않았다.
- 기존 정본 수치는 당시 계측기 자체 비용을 포함한다. 특히 display 조회를
  매번 수행했던 수정4 초기 18레그는 주인 귀속과 계측기 결함의 증거이며,
  게임 수리의 BEFORE로 쓰지 않는다. 부트 1회 캐시 이후 기준과 구분한다.

## F5-4 실플레이 자료 접수

원본: `D:\tmp\stutter_audit_0902\live_play_20260907_1019\godot.log`.
SHA256: `f364ec6b6fcdcf0b3f01b7d5475a4a17e9ebdc7fb29fc03448a348f1689a4c5d`.
기준 HEAD의 `analyze_stutter_f_samples.py`를 추출하여 원본을 재분석했다.
출력은 `f5_4_live_play_analysis.json`, `f5_4_debug_windows.csv`에 보존했다.

| 스테이지 | 더블링 / 유효 창 | 비율 |
|---|---:|---:|
| S1 | 13/187 | 7.0% |
| S2 | 12/140 | 8.6% |
| S3 | 24/347 | 6.9% |
| S4 | 7/114 | 6.1% |

사용자 보고 비율과 일치한다. 랠리 창이 깨끗하다는 평가는 사용자 관찰로
접수했다. 이 집계만으로 모든 프레임의 주인이나 정지 0을 증명하지 않는다.
로그의 렌더러는 Forward+, GPU는 RTX 5070이다. 수정4 단독 Mobile 레그와
환경이 같다고 취급하지 않는다. 플레이 소스 HEAD는 원본에 기록되어 있지 않다.

창 번호는 스테이지 내 전체 Samples의 1-based 순번이다(유효 창 필터 적용 전).

| 항목 | 원본 위치 | 확인한 최대값 |
|---|---|---:|
| S3 w263 / 전체 w735 dispatch | godot.log:3466 | 127.134ms |
| S3 w263 perk_debug draw | godot.log:3466 | 7.574ms |
| S3 w264 / 전체 w736 perk_debug draw | godot.log:3472 | 15.947ms |
| S1 w57 lingpet_debug_picker 첫 조회 | godot.log:281 | 73.981ms |
| S1 w57 stage_debug_picker 첫 조회 | godot.log:281 | 73.485ms |

S3 w263~275의 오버레이 군집은 CSV에 별도 보존했다. S3 w263에서 피커 모듈
조회 자체는 이미 캐시된 3~4us 수준이다. 따라서 127ms dispatch를 피커 모듈의
첫 생성 시간으로 합치지 않는다. 74ms 첫 조회는 앞선 S1에 있다.
Samples의 창 내 max는 개별 프레임 p95나 같은 프레임 동시 발생의 증거가 아니다.

사용자 조정에 따라 디버그 도구 콜드 생성은 **F5-1 뒤 MEDIUM**으로 둔다.
지도·보상 회귀 R1은 FB23 세션 소유이며 F 수정 범위에 넣지 않는다.

## F5-1 F-PROD-05 후보

생산 호출 경로는 `battle_scene_match_event_driver.handle_round_restart_event`
→ `battle_scene_match_flow_driver.handle_round_restart`
→ `match_flow_controller` → `match_round_restart_controller`이다.

기존 드라이버는 전체 경기 의존성을 만들었다. 부트/전환의 선택 캐릭터별
준비 목록으로 캐시를 채운 기능 검증에서, 스매셔는 재시작 때 미선택 캐릭터
상태·설정·런타임, `treasure_hunt_runtime`, `stage1_pillar_background` 등
15개 콜드 요청을 했다. 5캐릭터 × 2사유 × 콜백 유/무 20조합 모두 RED였다.
이 검사는 실제 드라이버/컨텍스트/컨트롤러의 요청 경로를 실행하지만
의존성 객체는 대역이므로, 1900ms 중 각 실제 생성자의 시간은 아직 귀속하지 않는다.
원본 래퍼 exit 1, PASS=0 FAIL=1과 20조합 JSON을 별도로 보존했다.

수정은 재시작 컨트롤러가 소비하는 `round_state`, `audio`,
`match_round_restart_controller`만 연결한다. 필요한 컨트롤러와 액터 드라이버를
포함한 5개 소유자는 `ROUND_RESTART_PREWARM_KEYS`로 로딩/전환 단계에 명시한다.
이미 캐시된 소유자는 기존 dedup/단계 실행을 유지한다. 불필요한 외부 캐릭터
그래프를 더 일찍 만드는 방식으로 부트 총량을 늘리지 않는다.
실제 reset-ball 콜백, Vision 입력 리셋, 재시작 알림, 오디오 정리 코드는 유지한다.

진단 `STUTTER_F5_RESTART_LOOKUPS=1`은 첫 생성/캐시 조회를
`physics.round_restart.lookup.cold.<key>` / `cached.<key>`로 기록한다.
이 어댑터는 `get_cached_instance`를 그대로 전달하여 타 스테이지를 생성하지 않는다.
플래그는 드라이버 생성 시 한 번 읽으며, 기본 실행은 어댑터를 만들지 않는다.
역픽스처 `STUTTER_F5_RESTART_ALL_DEPS=1`은 기존 전체 deps 경로를 복원한다.
두 플래그 모두 사용자 저장 설정을 바꾸지 않는 프로세스별 진단이다.

하네스 `--mode=round_restart`는 생산 이벤트를 physics tick에서 1회 호출하고,
전후 점수·라운드·볼/게이지 상태와 고정 seed 이후 전역 RNG 8개를 저장한다.
준비된 소유자를 `get_cached_instance`로 확인하여 하네스 선행 조회로 숨기지 않는다.
`-SamplesOnly`는 LOG+SAMPLES, DETAIL/RING OFF를 명시한다.
수집 성공과 합격은 분리하며 전후 2쌍, companion 0, ≤8ms 판정은 대기 중이다.

## 검증과 레인

게이트 `D:\codex_tmp\bosspong_g_gate_4e6817c99`는 기준 HEAD로 갱신했다.
변경 432개 파일(190개 바이너리 포함)과 index tree를 대조했다.
FB23-D의 새 임포트 9개는 원본 자산과 `.import`가 기준과 같은 경우에만
본 트리 캐시를 읽어 복사했다. 별도 importer를 실행하지 않았다.
후보 검증 중에는 명시한 후보 파일을 게이트에 임시 반영하며,
정본 측정 전에는 후보 커밋에 맞춘 HEAD/파일 일치를 다시 봉인한다.
최종 런타임/도구 후보에서 추적된 Godot 소스·설정·임포트 sidecar 텍스트
**10,601개를 전량 대조하여 불일치 0**을 확인했다.
기존 미추적 `.gd.uid` 41개는 생성 메타데이터로 보존했으며, 그 외 미추적
스크립트/도구 코드는 없다. UID를 후보에 섞어 커밋하지 않았다.
세부 해시는 `gate_runtime_sources_receipt.json`에 있다.
초기 파일별 Git 객체 조회는 과도하게 느려 중단했고, 일괄 객체 조회로 완료했다.
중단한 읽기 검사나 이전 LFS 전체 검사 시도는 통과 증거로 쓰지 않는다.

| 검사 | 상태 |
|---|---|
| 기준 경로 콜드 요청 20조합 | 의도한 RED, wrapper exit 1, 스크립트 오류 없음 |
| 최초 진단 코드 경고 스캔 2파일 | 단일 표준 래퍼 GREEN, exit 0 |
| 최종 관련 스모크 4개 | PASS=4 FAIL=0 TOTAL=4, wrapper exit 0 (12:28:39) |
| 최종 역픽스처 | 20조합 콜드 요청 재현, PASS=0 FAIL=1, wrapper/외곽 셸 exit 1 (12:30:02) |
| 실제 소유자 5개 콜드 생성 | 생산 레지스트리, 전역 RNG 8개 동일·기존 점수 3:2 유지 |
| 최종 수정 전체 경고 스캔 | 5파일 단일 표준 래퍼 GREEN, exit 0 (12:25:32) |
| headless load | graceful shutdown terminal 확인, exit 0 (12:11:23) |
| diff check / agent harness verifier | 둘 다 exit 0. 하네스 terminal `agent harness verification: ok` |
| S4 재시작 전후 교차 2쌍 | 레인 반환 대기, 성능 미검증 |

최종 스모크는 `stutter_f_round_restart_scope_smoke`, `match_event_driver_smoke`,
`match_round_restart_controller_smoke`, `vision_modifier_movement_latch_smoke`다.
첫 범위 묶음의 `match_flow_context_groups_smoke` 1단언과 추가 부트 묶음의
`battle_boot_resource_prewarm_smoke` 8단언은 RED로 남긴다.
수정5 런타임 3파일만 기준 `365fcf63b`의 정확한 내용으로 되돌린 별도 검사도
PASS=0 FAIL=2, exit 1로 **동일한 9개 오류 문자열**을 재현했다.
이후 후보 파일을 복구했다. 비교 증거는 `baseline_regression_comparison.json`이다.

- 컨텍스트: `skill deps should include skill configs` (검사 기대 4개, 빌더 5개).
- 부트: current-owned stamp, shared six-state button 단계·커서 유지·완료 경계 등
  오버레이 준비 단언 8개. F5 재시작 준비 목록과 분리된 기준 실패다.
- 종료 경고: 확장 검사에서 `match_flow_driver_smoke`와 부트 스모크의
  ObjectDB 경고를 관측했다. 해당 누수 수리는 이번 후보에 포함하지 않는다.

새 스모크의 20조합 점수·RNG·순서 검사는 드라이버/컨트롤러 범위의 증거다.
실제 레지스트리 소유자 생성의 RNG 보존도 따로 확인했으나, 생산 볼 리셋을
포함한 한 판 결과 동일성은 예정된 Vulkan 재시작 교차 자료로 검증해야 한다.
첫 역검증 실행은 외곽 셸이 `finally` 후 0으로 끝난 별도 호출이었다.
그 기록을 보존하고 종료 코드를 명시 전달한 최종 역검증 exit 1을 게이트로 쓴다.

11:54:34·11:55:58·11:58:31 스모크 호출과 12:00 경고 스캔은 타 세션
플래그 때문에 표준 가드에서 차단되었다. 이 호출들을 통과로 세지 않는다.
측정 창은 열지 않았다. 사용자 에디터 PID 42000은 종료하지 않았다.
표준 래퍼는 `-AllowDuringPlay` 정책을 사용하고, 외부 실행 셸도 BelowNormal을
검증한 뒤 종료 시 우선순위를 복구한다. 매 호출 로그는 PID/시각으로 구분한다.
이후의 추가 가드 차단도 호출별 로그에 보존했다. 12:23 관측된 타 세션 Godot는
FB23 R1의 `feedback23_r1_prepare_perf_probe.gd`, 3840x2160 준비 진단이었다.
그 프로세스와 플래그의 소유권을 가져오거나 종료하지 않았다.

과거 14:00 통합 경고 RED는 수정4 보고서에 보존되어 있다.
`active_item_pokhwatan_rebrand_smoke.gd:26/27`,
`active_item_throw_dynamite_renderer_smoke.gd:13`의 Script cast 누락 기록을
이번 재실행 결과로 덮어쓰지 않는다.

## 정본에 포함되는 계측 비용 (F5-3 목록)

| 경로 / 라벨 | LOG+SAMPLES 정본에서의 비용 경계 |
|---|---|
| `process.*`, `physics.*`, `draw.*`, `input.*` 및 `00.playfield_frame_total` | 활성 begin/finish 시계 조회와 샘플 딕셔너리 누적 |
| `boot_warmup_batch*`, `boot_warmup.batch.*` | 부트 상세 문자열·단계 조회, 배치 시간 및 카운터 누적 |
| `BattlePerf-Samples` 경계 | 샘플 집계·직렬화·로그 출력; 비용 0으로 간주하지 않음 |
| display 진단 | 수정4의 부트 1회 캐시. 주기 설정/모니터 조회 0 계약 유지 |
| RING / DETAIL 전용 수집 | 정본 OFF. 정본 수치에 ON 비용을 섞지 않음 |
| 신규 `physics.round_restart.lookup.*` | 별도 환경 진단이 ON일 때만 어댑터·캐시 조회·라벨 누적. 기본 OFF |
| 신규 `FBootTrace` / `boot.common.*`, `boot.texture_jobs.*` | 정본 기본 OFF에도 `begin/finish` 호출과 비활성 분기는 남음. OFF에는 시계 조회·딕셔너리 누적 없음 |
| 신규 모듈/자산/텍스트 상세 `boot.*` | OFF의 begin 호출, 단계 값 보존, 래퍼 호출은 남음. 동적 라벨 조합·debug 단계 조회는 ON 분기 안에서만 수행 |
| 신규 `ready_cache.*` 상세 복제 | 기존 로딩 분류의 시계·문자열·work/calls 집계는 유지. 별도 F 진단 복제는 enabled 검사 뒤 실행 |

`battle_perf_logger.begin_sample`은 비활성 시 캐시된 설정으로 0을 돌려주고,
`finish_sample`은 시작값 0이면 누적하지 않는다. 그러나 호출자가 이미 만든
문자열이나 라벨 조회 비용까지 없어진다는 뜻은 아니다. 제거 여부는 관제탑이
정하며 이번 후보는 기존 계측을 임의로 걷어내지 않았다.

## 남은 순서와 범위

F5-2의 이전 정본을 다시 읽은 표는 `f5_2_boot_baseline.json`에 저장했다.
수정5 새 측정이 아니라 `b4b0cf4ff`의 유효 12레그를 재분석한 것이다.

| 스테이지 | 전체 로그 ≥250ms 창 (레그 1/2/3) | intro max ms (레그 1/2/3) |
|---|---|---|
| S1 | 1 / 4 / 4 | 531.535 / 593.382 / 647.341 |
| S2 | 4 / 3 / 2 | 656.153 / 568.575 / 506.041 |
| S3 | 1 / 1 / 0 | 432.526 / 303.467 / 217.573 |
| S4 | 0 / 2 / 0 | 229.241 / 445.725 / 188.486 |

| 당시 배치 시작 라벨 | 관측 max ms | 주인 귀속 경계 |
|---|---:|---|
| S1 stage1_pillar_ui_renderer | 647.217 | draw-runtime 배치, 개별 생성 시간 미확정 |
| S2 stage2_actor_renderer | 610.962 | draw-runtime 배치, 개별 생성 시간 미확정 |
| S1 stage1_actor_renderer | 593.273 | draw-runtime 배치, 개별 생성 시간 미확정 |
| S1 guardian_spring_chosik_swap_overlay_host | 531.405 | draw-runtime 배치, 개별 생성 시간 미확정 |
| S4 active_item_use_tutorial_hint | 445.618 | draw-runtime 배치, 개별 생성 시간 미확정 |
| S3 stage3_actor_renderer | 432.414 | draw-runtime 배치, 개별 생성 시간 미확정 |
| S2 battle_frame_flow_controller | 420.080 | update-runtime 배치, 개별 생성 시간 미확정 |
| S2 stage2_playfield 준비 내부 | 653.909 | stage2_actor_renderer.prewarm_assets_step 하위 분해 필요 |

`boot_warmup_batch_detail`은 배치 시작 시의 라벨로 **전체 배치 시간**을
기록한다. 위 draw/update max를 해당 생성자의 단독 시간이라고 단정하면 안 된다.
배치 안의 `BootScriptQueue.pump`, 오디오 요청 pump, 준비 대기 해소도 포함된다.
S2 `stage2_playfield` 준비 경로는 배경만이 아니라 플레이필드·보스·commando
렌더러의 3단계를 품고 있어 그 하위 단계를 구분해야 한다.
다음 진단은 이 구간들의 시간과 실제 준비 완료를 나누며, 24ms 예산은
동기 호출 한 번을 중간에 끊을 수 없다는 한계를 전제로 한다.
F5-2 런타임 수리는 아직 하지 않았다.

1. F5-1 기능/역검증 → 단독 S4 재시작 교차 2쌍 → 개별 콜드 주인과 ≤8ms 판정.
2. F5-2 부트·인트로 상위 소유자 분해, 로딩 사다리 안의 분할/선행 후보.
   부트·종료 포함 전체 로그 ≥250ms 창은 S1~4 각 2레그, 각각 ≤1이 기준이다.
3. F5-4 디버그 도구 콜드 생성 MEDIUM. S3 dispatch 내부와 draw 준비를 구분한다.
4. F5-3 계측 라벨 비용 목록. 제거 여부는 관제탑 판단이다.

F7은 사용자 F5 체감 판이 대체하여 CLOSED다. 보상 카드 (b)는 유예다.
F-VIS-01·F-PROD-04는 별건 목록을 유지한다. FB23 R1 지도·보상 회귀,
본 트리 `battle_field_fx_scope.gd` WIP, 타원/698은 변경하지 않는다.
03:00~나이틀리 종료 사이에는 측정 창을 열지 않는다.
측정 재개 시 토큰 소유권·companion 0·D: 여유 공간(5GB 미만 오염)을 기록하고,
스테이지 세트 종료마다 플래그를 해제한 뒤 10분 이상 후 재확보한다.

## 2026-09-08 이어받기 — 측정 준비

사용자가 06:33 에디터 종료를 확인하고 측정 재개를 지시했다. 기존 편집 트리와
`codex/stutter-f-rev5-365fcf63b-20260907` 브랜치를 재사용한다. 이어받기 HEAD는
`dad7875e880ac5977cdcd09e0ed25236294a483b`이며 새 작업 트리는 만들지 않았다.
이번 증거는 기존 증거 루트의 `resume_20260908/`에 추가한다.

- 07:09:47 KST: 기존 봉인과 현재 G 게이트의 Godot 소스·설정·임포트 sidecar
  **10,601개 및 기준 갱신 바이너리 190개를 재대조하여 불일치 0**이다.
  생성 UID 41개 외의 미추적 실행 코드는 없다. 이전 소스 해시 영수증의
  `d41ad3210`부터 현재 HEAD까지 Godot 추적 트리 변경이 없음도 확인했다.
  근거: `source_receipt_20260908_070947.json`.
- G 게이트 전체 Git 상태의 에셋 차이 표시는 위 실제 파일 해시 대조와 구별한다.
  광범위 상태/객체 읽기가 지연되어 자기 읽기 프로세스만 중단했고, 기존 봉인
  해시를 현재 파일에 다시 적용했다. 중단된 읽기는 검증 통과로 세지 않는다.
- 정규 나이틀리는 03:27:30에 `RESULT=FAIL STAGE=symbol-integrity EXIT=1`로
  종료된 영수증과 일치하는 실제 로그 끝줄이 있다. 이는 F 후보의 회귀 판정이
  아니다. 이후 실행 중인 snapshot 후속 스모크, 다른 세션 QA·export는
  companion 0을 막으므로 측정 전 대기한다. 사용자 에디터는 관측되지 않았다.
- `run_restart_cross.ps1`은 Godot 0·플래그 없음 30초, 나이틀리 종료, 10분
  반환 간격을 확인한 후 원자적으로 토큰 플래그를 만들고 자기 셸 환경에
  설정한다. S4 B1/A1/B2/A2는 같은 소스·LOG+SAMPLES·lookup 진단으로 실행하며,
  소유 토큰 확인 후 `finally`에서 플래그를 삭제하고 환경·우선순위를 복구한다.
  현재 문단은 실행 준비 기록이며 교차 측정 성공 또는 성능 수용 선언이 아니다.

F5-2 준비로 이전 정본 12레그의 `[BootWarmup-Slice]` 118행을 추가 분석했다.
`historical_boot_slices.json`의 개별 `instance` 최고 기록은
`battle_playfield_scene_drawer` 50.75ms다. 250ms 이상인 슬라이스는 S2
`call_prewarm_stage_runtime_resources_step` 654.32ms와 S1
`call_prewarm_battle_texture_resources_step` 330.16ms다. 이 로그는 50ms 이상만
출력하므로 나머지 호출의 개별 최대값은 확정하지 않는다. 기존 표의 draw-runtime
647ms를 생성자 하나의 시간으로 귀속할 수 없으며, 배치 공통 pump와 요청 단계의
누락 시간을 먼저 나눠야 한다. S2 actor의 단계 1은 variant 준비 이후 기본 보스의
8개 텍스처 단계를 동기 `prewarm_assets()`로 묶어 호출하므로 하위 계측 대상이다.
이 결과도 이전 소스의 진단이며 수정5 이후 성능 자료는 아니다.

이번 사용자 지시의 F5-3은 디버그 도구 콜드 생성 작업을 가리킨다. 앞선 보고서의
F5-4와 같은 작업이며, 원 핸드오프 F5-3의 정리·계측 비용 목록은 그대로 유지한다.

디버그 후속의 정적 경로도 확인했다. `battle_scene_modal_gate_controller`의
상태 조회는 이미 캐시 조회이므로 이 경로를 새 콜드 생성 원인으로 지목하지 않는다.
반면 `battle_debug_menu_switcher.switch_menu()`는 전체 메뉴 닫기를 거쳐 선택
메뉴를 열며, 퍼크 메뉴는 그 입력 호출 안에서 `prewarm_assets()`를 실행한다.
부트 공통 단계 5는 `mark_runtime_perk_debug_assets_deferred()`를 호출하므로
준비 함수 부재가 아니라 **기존의 명시적인 첫 사용 유예**다. 퍼크 picker의 draw는
목록 캐시를 사용하지만 `handle_input()`은 `_get_entries()`로 카탈로그 목록을
다시 만든다. 127ms dispatch의 세부 귀속과 변경의 역검증은 아직 실행하지 않았다.

측정 대기 중 `draft_f5_2_boot_diagnostics.patch`와 해시 manifest를 준비했다.
4파일의 공통 pump·스크립트 요청/ready/instance·S2 actor/기본 보스 묶음 계측
초안이며 **미적용·Godot 미검증**이다. 현재 편집 트리와 G 게이트의 런타임에는
이 초안이 들어 있지 않다. S4가 끝난 뒤 실제 적용과 경고/로드/렌더 검증을 거친다.

새 분석기의 우선순위 분류는 이전 실제 S2 로그로 확인했다. 승인 이전
`AboveNormal → BelowNormal` 보정 1건은 기존 래퍼의 허용 기록이며, 승인 이후
이탈과 구별한다. 첫 분석기의 과도한 RED는 `historical_s2_parser_check_01`에
보존하고, 수정한 `_02`는 환경 유효·전체 로그 ≥250ms 4창을 재현했다.
별도의 복사 fixture에 승인 이후 이탈을 주입하면 환경 무효가 된다
(`analysis_post_admission_drift_reverse_01`, 검사 실행기 exit 0).
이 검사는 Godot을 새로 실행하지 않은 분석기 검증이며 성능 레그가 아니다.

### 공유 G 게이트 소스 변경과 기존 트리 실행 준비

대기 중 공유 G 게이트에서 별도 S5~7 작업이 레인을 확보했다. 그 작업의
`s57_resume_20260908/source_admitted_before_s5_01.json`은 08:06:43 KST에
G HEAD `45146fbd575c467c73eff342bf9801bf36f0da36`을 기록하며, 직접 조회한
현재 HEAD도 일치했다. 따라서 위 07:09의 `dad7875e8` 봉인을 **현재 G 게이트의
봉인으로 재사용할 수 없다**. S5 `before_s5_01` 정본 3레그는 이 F5-1의 S4
재시작 교차 측정과 별개다.

`f5_1_restart_s4_cross_01`은 토큰을 확보한 적 없이 대기했으며 유효 레그 0이다.
실제 PID·명령줄·대기 상태를 확인한 뒤 자기 실행기만 중단하고 영수증을
`stopped_before_acquisition`으로 기록했다. 다른 소유자의 플래그는 삭제하지 않았다.
이는 소스/공유 환경 변경에 따른 경로 전환이며 런타임 성능 실패가 아니다.

새 트리를 만들지 않고 기존 편집 트리의 `/godot/` sparse 범위를 확장하는
`run_local_preparation.ps1`을 준비했다. 커밋에 대응하는 에셋은 LFS SHA256으로
검증하며, G 캐시는 소스와 `.import`가 모두 일치할 때만 읽어 복사한다.
다른 창이 종료되면 자기 토큰을 확보하고 복사·저장소 import seed·소스 재대조·
headless load를 수행한다. 해당 준비 창도 종료 시 플래그를 해제하고 10분 반환한다.
기존 트리 자체에서 실행하는 S4 실행기는 `run_restart_cross_local.ps1`이다.
현재 문단은 준비 경로 기록이며 로컬 import/load 또는 S4 성능 통과 선언이 아니다.

로컬 준비의 소스 영수증 `candidate_local_runtime_20260908_104118.json`은
HEAD `dad7875e8`, 추적 소스 13,363개, 복원 LFS 2,048개, 소스/sidecar가 일치한
캐시 산출물 2,662개, 캐시 후보 불일치 0을 기록한다. import seed의 실제 console/
Godot 프로세스도 BelowNormal로 관측해 `local_import_priority_*.json`에 보존했다.

첫 import 지연은 준비 보조기의 다중 확장자 체크섬 경로 누락을 포함한다.
`.bptc.ctex`/`.astc.ctex`는 형식 접미사 앞의 공통 `.md5`를 사용하지만 최초
보조기는 마지막 확장자만 바꿔 일부 체크섬을 복사하지 못했다. 보조기를 수정하고,
실제 `rabi_click_reaction_anim.png`에서 올바른 체크섬의 source MD5 일치와
이전 경로 부재(역검증)를 확인했다(exit 0). 이미 진행 중인 자기 import는 정상
파일 갱신을 확인하고 계속 진행한다. 이 준비 지연은 F5-1 성능 레그나 런타임
회귀로 계산하지 않는다. import 종료와 소스 재대조·load 결과는 아직 미확정이다.

첫 로컬 import는 종료됐으나 기존 테스트 2개의 parse/load 오류 8줄 때문에
래퍼 exit 1이었다. `lingpet_mokrin_transform_registration_smoke.gd`의
`is_mokrin_transform_engaged()` 참조 3곳, `smasher_void_phantom_smoke.gd`의
`VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 참조 3곳과 각 script load 실패다.
두 테스트와 소유자 2파일은 기준 `365fcf63b`부터 `dad7875e8`까지 변경이 없다.
이 import RED는 보존하며, 기존 테스트 오류를 F 수리로 변경하거나 성공으로
재분류하지 않는다. 기대 체크섬 2,379개는 모두 materialize됐다.

준비 창은 **10:32:42~10:58:56 KST**, 종료 companion 0, 자기 플래그 삭제,
호출자 우선순위 복구를 확인했다. 재확보 가능 시각은 **11:08:56 KST**다.
로컬 S4 실행기는 다음 독점 창 안에서 추적 소스 전체 재대조 → headless load
실제 종료 → Godot 0 30초 → B1/A1/B2/A2를 수행한다. 최초 import의 두 baseline
오류만 분리하며, 새로운 load 오류나 소스 불일치는 해당 창을 실패 처리한다.

### S4 첫 교차 2쌍 — 시간 GREEN, 실제 RNG 동등성 RED

`f5_1_restart_s4_local_cross_01`은 기존 후보 트리 자체에서 HEAD `dad7875e8`로
실행했다. 창은 **11:22:45~11:27:15 KST**이며 B1/A1/B2/A2 모두 래퍼 exit 0,
companion 전/중 0, BelowNormal 입장, 입장 후 우선순위 이탈 0이었다. LOG+SAMPLES와
lookup 진단을 켰고 메모리 계측은 껐다. `STUTTER_F5_RESTART_ALL_DEPS`만 B=1/A=0이다.
11:24:14 소스 영수증은 13,363개 대조 불일치 0, 생성 UID 54개 외 미추적 코드 0이다.
새 headless load는 `graceful headless shutdown complete`와 래퍼 통과/exit 0을 확인했다.
앞선 import의 기존 테스트 2개 RED와 구분한다. 종료 시 자기 토큰을 삭제하고 우선순위를
복구했으며 다음 확보 가능 시각을 **11:37:15 KST**로 기록했다.

| 레그 | 전체 재시작 ms | deps ms | 컨트롤러 ms | 콜드 소유자 수 |
|---|---:|---:|---:|---:|
| B1 | 1196.317 | 1192.404 | 3.835 | 12 |
| A1 | 1.524 | 0.029 | 1.439 | 0 |
| B2 | 1167.869 | 1165.887 | 1.911 | 12 |
| A2 | 1.725 | 0.032 | 1.634 | 0 |

BEFORE의 큰 실제 콜드 소유자는 `viper_skill_runtime` 518.891/508.841ms,
`commando_firearm_runtime` 474.010/463.294ms,
`commando_supply_drop_state` 135.851/131.241ms다. 나머지 9개도 JSON에 개별 기록했다.
AFTER 두 레그 모두 전체 재시작/deps/컨트롤러가 8ms 이하이고 콜드 생성은 없다.

그러나 같은 seed의 재시작 후 8개 전역 RNG 값은 **B1=B2, A1=A2이지만 B≠A**다.
점수 `[0,0,false,8]`, 공 위치 `(380,375)`, 정지 속도, 서브 대기·공지 등 재시작 후
스냅샷은 두 쌍 모두 같다. 환경 오염이 아닌 실제 동등성 실패이므로 분석기의
`valid=false`, `performance_accepted=false`를 유지한다. 재시드하거나 비교 항목을
제거하여 통과시키지 않는다. 기존 대역 20조합/필수 준비 소유자 5개 검사가 실제
BEFORE에서만 생성되는 소유자의 RNG 부작용까지 덮지 못했던 공백이다.

4개 실제 760×750 Vulkan `final.png`를 확인했다. S4 배경, 보스/플레이어,
서브 안내가 유지되며 공통 애니메이션 위상 차이는 성능 수용 근거로 쓰지 않는다.
증거는 `resume_20260908/f5_1_restart_s4_local_cross_01_driver.json`,
`f5_1_restart_s4_local_cross_01_analysis.json` 및 그 안의 네 캡처 경로다.

실제 콜드 12개를 각각 생성하는 RNG 검사를 기존 `stutter_f_round_restart_scope_smoke`
에 추가했다. S1 배경 생성자가 비선택 S4에서도 나비 대기시간/위상을 전역 RNG로
초기화하는 경로를 확인했으며, 개별 소유자 RED로 원인을 확정한 뒤 기존 S1 로딩
준비 경계에서 초기화하도록 수리할 예정이다. 현재 문단은 수리 전 측정 기록이다.

### RNG 부작용 원인 확정과 로딩 경계 수리

`rng_cold_owner_red_01.log`는 실제 12개 콜드 소유자 중 S1 배경 **하나만** 전역 RNG를
소비한다고 확인했다(래퍼 exit 1, `PASS=0 FAIL=1 TOTAL=1`). 생성자에서
`ambient_state.init_state()`가 나비 이벤트의 대기시간과 4개 위상을 추첨했다.
S4 재시작에 필요 없는 배경 생성이 권위 RNG까지 전진시킨 것이다. 별도
`stage1_ambient_loading_red_01.log`도 생성자 순수성/로딩 초기화 검사의 의도한
4개 단정만 실패했다(래퍼 exit 1). RED 소스와 실제 측정 결과는 보존했다.

수리는 기존 S1 `prewarm_assets_step`의 4단계(텍스처 준비 뒤, 표시 전)에 초기화를
옮긴다. 준비 완료 여부를 유지하여 반복 프리웜은 나비 이벤트를 다시 시작하지 않는다.
명시적 경기/스테이지 `reset()`의 초기화와 RNG 소비는 기존대로 유지한다.
S4의 `stage_background`는 라우터가 S4 배경을 선택하므로 이 S1 리셋을 호출하지 않는다.
나비 게이지 회복의 확률·대기시간·연출 생성 함수를 바꾸지 않았고 첫 draw/update로
초기화를 미루지 않았다. 소유자 이동은 없으며 기존 S1 로딩 소유자의 준비 경계를 쓴다.

`f5_rng_loading_green_01.log`: 실제 콜드 12개 RNG, 필수 준비 5개 RNG/점수,
5캐릭터×2사유×콜백 유무 20조합 순서/점수/RNG, 실제 S1 텍스처 준비,
동일 seed의 기존 ambient 초기화/리셋 동등성, 반복 준비, butterfly render budget,
crescendo 검사가 통과했다. **래퍼 exit 0, `PASS=4 FAIL=0 TOTAL=4`,
`All Godot smoke tests passed.`**

이어진 첫 경고 검사는 11:51:04 기록의 타세션 레인 플래그 때문에 실행 전 차단됐다.
이 차단은 코드 RED가 아니다. `run_rng_validation_window.ps1`로 자기 토큰 창을
기다려 경고/로드/S1 Vulkan 검증을 계속한다. 이후 새 후보 소스를 봉인하고 S4 교차
2쌍을 다시 측정할 때까지 성능 수용은 false다.

GRT-003 증보 후보: 무관한 콜드 의존성 제거는 시간뿐 아니라 생성자의 권위 RNG
부작용도 드러낼 수 있다. 대역 의존성 검증과 별도로 실제 콜드 소유자를 생성한
전후 RNG 꼬리를 비교하고, 선택 스테이지의 표시 전 로딩/리셋 경계에서 상태를 준비한다.

`f5_rng_validation_01_driver.json`의 검증 창 **11:57:53~11:59:38 KST**는 exit 0이다.
수리/테스트 3파일 SHA256이 창 전후 일치했고 focused warning 3/3은 경고 0,
headless load는 graceful shutdown/래퍼 통과를 확인했다. S1 SamplesOnly 5초 Vulkan
검증도 래퍼 exit 0, companion 전/중 0, 디스크 오염 false다. 실제 760×750
`stutter_f_probe_battle_38556_20260908025849810/final.png`에서 좌측 나비와 S1 배경,
보스/플레이어 및 경기 화면을 확인했다. 이 짧은 화면 검증은 F5-2 정본 레그가 아니다.
범위 diff check도 exit 0이다. 자기 토큰 삭제/호출자 우선순위 복구를 확인했고,
S4 재측정은 **12:09:38 KST 이후** 확보 가능한 창에서 수행한다.

### F5-1 최종 후보 씰 — 2026-09-08 12:22

RNG 수리/테스트/진행 보고서를 격리 브랜치의
`892f9a6f5c88fcc92073bb102cfd1ce32fe969ca`로 커밋했다. 정본 재측정
`f5_1_restart_s4_local_cross_02`는 이 동일 소스에서 **12:17:32~12:22:04 KST**
B1/A1/B2/A2 순서로 수행했다. 12:19:01 소스 영수증의 13,363개 해시가 모두
커밋과 일치했고, 생성 UID 54개 외 미추적 코드 0이었다. 새 headless load도 통과했다.

| 레그 | 전체 재시작 ms | deps ms | 컨트롤러 ms | 콜드 소유자 수 |
|---|---:|---:|---:|---:|
| B1 | 1174.927 | 1171.006 | 3.842 | 12 |
| A1 | 1.549 | 0.031 | 1.461 | 0 |
| B2 | 1171.245 | 1169.237 | 1.934 | 12 |
| A2 | 1.594 | 0.037 | 1.493 | 0 |

큰 콜드 소유자는 여전히 viper runtime 513.502/510.532ms,
commando firearm runtime 458.474/461.200ms, supply drop state 135.036/132.247ms다.
두 쌍 모두 재시작 후 **점수/상태/RNG 동일**, AFTER의 전체 재시작/deps/컨트롤러
모두 8ms 이하, 콜드 생성 0이다. 기존 생산 경로 20조합은 정리·공지·오디오 순서를
검증하며 실제 단독 S4 쌍은 콜드 소유자와 RNG 부작용을 검증한다.

네 래퍼 모두 exit 0, companion 전/중 0, 입장 후 우선순위 이탈 0, 디스크 오염 0이다.
네 760×750 Vulkan 캡처에서 S4 배경·보스·플레이어·서브 안내 유지도 확인했다.
캡처는 `stutter_f_probe_battle_31300_20260908032004374`, `...032037789`,
`...032106317`, `...032136021`의 `final.png`다. 모든 정확 경로는 분석 JSON에 있다.
드라이버 exit 0, 자기 토큰 삭제, 우선순위 복구, 반환 시 companion 0을 확인했다.
다음 측정 창은 **12:32:04 KST 이후**다.

분석기의 `performance_accepted=false`는 소스/화면 수동 검토를 별도 요구하는 기본값이다.
이를 덮어쓰지 않고 `f5_1_candidate_acceptance_20260908.json`에 소스·기능·화면·레인
증거를 결합하여 **F5-1 후보 범위만 true**로 봉인했다. 첫 교차의 RNG RED는 그대로
보존한다. 착지는 관제탑 소관이며 F5-2/F5-3은 이어서 진행한다.

F5-2 참고: 앞선 S1 5초 화면 검증 로그를 전체 로그로 분석하면 ≥250ms 창은 5개다.
`f5_2_s1_rng_visual_reference_01_boot_analysis.json`은 환경 유효하지만 정본 행렬 미완성,
성능 수용 false다. texture resource call 392.35/253.46ms와
`tower_ascent_flow_owner` 조회/생성 경로 362.38ms가 기록돼 있다. 배치 시작 라벨을
개별 생성자의 시간으로 합치지 않으며 진단 초안은 S1/S2 하위 단계를 포함한 6파일로
보강했다. 정본은 진단 OFF·120초·S1~4 각 2레그로 구분한다.

## F5-2 부트 세부 진단 적용

F5-1 씰 보고서는 `9d98fd921`로 커밋했다. 그 뒤 기본 OFF인
`STUTTER_F5_BOOT_PHASE_DIAGNOSTICS=1` 진단을 적용했다. 공통 script/audio/texture/helper
pump, 모듈 request/ready/instance, S1 배경 준비 단계, S2 actor/playfield 준비 단계,
S2 fallback 보스의 동기 전체 준비를 구분한다. ≥4ms 호출의 시작/끝·프로세스 프레임을
최대 2,048개 보존하고, playable 경계에서 큐의 실제 제출 시간과 함께 JSON으로 낸다.
이 커밋은 원인 계측이며 24ms 분할 수리나 F5-2 성능 통과가 아니다.

`f5_2_diag_warning_01.log`: 6/6 경고 없음, wrapper exit 0.
`f5_2_diag_load_01.log`: graceful shutdown 및 headless load 통과, wrapper exit 0.
`f5_2_diag_smoke_01.log`: `PASS=5 FAIL=1 TOTAL=6`, wrapper exit 1.
통과한 검사는 부트 warmup, 실제 S1 준비, S2 center draw, actor arity cache,
F5 재시작 scope다. 실패한 `battle_boot_resource_prewarm_smoke`는 기존 overlay 8단언과
문자열이 전부 일치하며, 테스트/overlay 소유자는 `365fcf63b..HEAD` 변경 0이다.
`f5_2_diag_baseline_comparison_01.json`에 비교를 보존했다. 기존 ObjectDB 종료 경고도
그 실패 실행에 남겨두며 성공으로 합산하지 않는다.

S1/S2 진단 창부터 실제 세부 소유자를 확인한다. 진단 ON 또는 짧은 실행을 정본으로
승격하지 않는다. `run_boot_stage_window.ps1`도 토큰/독점/우선순위/소스 대조/종료 시
삭제/10분 반환 간격을 기존 S4 실행기와 동일하게 적용한다.

### S1 세부 진단 1차와 계측 보강

진단 커밋 `0182c5e43f2370431facdfaa49e351340cd8934d`의 S1 창은
**12:35:53~12:38:59 KST**다. 13,364개 소스 대조 불일치 0, 새 load 통과,
진단 5초 실행 wrapper exit 0, companion 전/중 0, 디스크 오염 0이다.
자기 플래그 삭제/우선순위 복구도 확인했다. 다음 확보는 **12:48:59 KST 이후**다.
`f5_2_diag_s1_01_boot_analysis.json`은 진단 ON, 전체 로그 ≥250ms 창 **2개**,
playable 26.950초를 기록했다. 이 값은 진단 실행이며 앞선 5초 화면 참고 실행과의
차이를 수리 효과로 귀속하지 않는다.

| 실제 기록 | 최대 ms | 판독 |
|---|---:|---|
| texture resource call | 277.79 | 첫 texture step 내부 추가 분해 필요 |
| Tower flow 조회/생성 | 263.82 | 생성자에서 렌더러 에셋 준비를 일괄 실행 |
| independent_cache_work | 257.113 | 내부 키별 준비 호출 추가 분해 필요 |
| S1 butterfly texture 준비 단계 3 | 44.055 | 표시 전 준비, ≥250ms 주인은 아님 |
| battle_playfield_scene_drawer 생성 | 29.157 | 일반 draw 모듈 생성의 관측 최대 |
| script queue 개별 제출 | 0.012 | 이 진단에서 제출 자체가 큰 정지는 아님 |

≥250ms 창은 texture step 군집과 draw/stage-runtime 군집이며, scoreboard/serve-wait
배치 시작 라벨이 각각 257/282ms 생성자라는 뜻은 아니다. 진단 버퍼 overflow는 false다.
S1 `final.png`도 확인했으며 배경·나비·HUD 및 당시 경기 점수 오버레이가 표시됐다.

기존 S2 예약 `f5_2_diag_s2_01`은 아직 창을 확보하지 않은 PID/명령/legs 0을 확인하고
자기 대기 프로세스만 중단했다. 영수증에 `superseded_before_acquisition`을 기록했으며
플래그를 확보하거나 삭제하지 않았다. S2를 통해 공통 부트 병목도 식별할 수 있도록
독립 캐시의 기존 키/단계별 시간, 리소스 조회, transition texture 단계 및 작업 목록
생성/요청 창 계측을 보강했다. 소스 동작을 바꾸는 분할 수리는 아직 없다.

보강 검증은 `f5_2_diag_detail_warning_01.log` 3/3 경고 없음,
`f5_2_diag_detail_smoke_01.log` **PASS=3 FAIL=0 TOTAL=3**,
`f5_2_diag_detail_load_01.log` graceful shutdown/load 통과이며 각각 wrapper exit 0이다.
부트 warmup, transition texture 준비, result texture 유예의 실제 경로를 확인했다.

### S2 부트 진단과 분할 수리 착수 (2026-09-08 13:29 KST 이후)

`f5_2_diag_s2_02`는 소스 `3e7506c5f09db764d578a7bba0f9bf903dccb56f`,
자기 토큰 창 **13:26:14~13:29:24 KST**에서 수집했다. 소스 13,364개 해시
불일치 0, 새 headless load 통과, 실제 Vulkan 760×750 진단 wrapper exit 0,
companion 전/중 0, 디스크 오염 0, 승인 후 우선순위 이탈 0이다. 자기 플래그
삭제와 우선순위 복구를 확인했으며 다음 측정 확보는 **13:39:24 이후**다.
그전 대기 플래그는 S5~7 `instrumentation_validate_01` 토큰과 일치했으며,
해당 소유자가 해제할 때까지 변경하지 않았다.

캡처는 `stutter_f_probe_battle_39472_20260908042846634/final.png`이며 실제 S2
배경·보스·플레이어·HUD 및 당시 점수 오버레이를 확인했다. 5초/진단 ON이므로
최종 정본 성능 레그가 아니다. `f5_2_diag_s2_02_boot_analysis.json`의 전체 로그
≥250ms 창은 **3개**, playable 29.407초, 진단 overflow false다.

| 실제 주인/호출 | 최대 ms | 전체 로그 관계 |
|---|---:|---|
| S2 기본 보스 `prewarm_assets()` 일괄 소진 | 537.817 | actor 단계 1 전체 560.276, 로그 119행 군집 |
| `character_info_assets` 준비 호출 | 368.734 | 독립 캐시 전체 376.838, 로그 67행 군집 |
| `tower_ascent_flow_owner` 조회/생성 | 271.448 | stage runtime 선행 소비자, 로그 74행 군집 |
| 첫 transition texture 요청 창 | 172.837 | 첫 texture 단계 173.109, 이 레그에서는 250ms 미만 |
| transition texture 작업 목록 생성 | 0.122 | 목록 생성 자체는 이번 큰 정지가 아님 |
| 실제 S2 playfield 단계 0~4 | 23.211 / 5.350 / 19.078 / 19.558 / 1.027 | 기본 보스 일괄 준비와 구분 |
| 일반 draw 모듈 생성 최대 (`battle_playfield_scene_drawer`) | 31.796 | 배치 시작 라벨의 377ms를 생성자 시간으로 오독하지 않음 |

중첩 라벨의 시간은 합산하지 않는다. 캐릭터 정보의 368.734ms는 아직 내부
자산/텍스트 단계로 특정되지 않았으므로, 해당 단계 번호와 텍스트 단계 번호를
기존 opt-in 진단에 추가했다. 이 부분의 분할 수리는 아직 하지 않았다.

S2/Tower 재현 검증 `stutter_f_boot_split_smoke.gd`를 먼저 실행했으며
`f5_2_split_red_01.log`는 **PASS=0 FAIL=1 TOTAL=1, wrapper exit 1**이다.
10개 단언이 S2 일괄 소진, Tower 조기 단계 진행, 생성자 자산 준비를 검출했다.
이후 S2 기본 보스를 독립 단계로 분리하고, Tower 렌더러의 기존 9개 준비 작업을
같은 로딩 단계에서 이어 실행하도록 바꿨다. Tower 단계 0은 렌더러 준비 완료까지
유지된다. 일반 직접 생성과 Tower 기능 OFF 경로는 즉시 준비를 유지한다.

수리 후 새 검증 자체는 `stutter_f_boot_split_smoke: ok`를 출력했다. 실제 Tower
텍스처 동일성, 훈련 UI 번들, 반복 완료, 기능 OFF 경로도 포함한다. 첫 묶음
`f5_2_split_green_01.log`는 **PASS=4 FAIL=2 TOTAL=6, wrapper exit 1**로 보존한다.
실패 하나는 실행 명령에 존재하지 않는 arity 테스트 이름을 지정한 운영 오류다.
나머지 Tower 구조 검증에서 인자 있는 생성자에 맞지 않는 문자열 단언 3개를
보완했다. 객체는 여전히 필드에서 생성하므로 `.new(` 호출을 정확히 1개로 봉인한다.
첫 상속 경로 단언은 원래부터 `flow_owner → flow_runtime`을 요구하지만 실제 파일은
`flow_owner → debug_node_progress`다. 이 두 파일은 `365fcf63b..3e7506c5f`에서
변경되지 않았으며 해당 baseline 불일치는 별도로 유지한다.

새 테스트와 CI·pre-push 등록은 함께 추가했다. `f5_2_split_harness_01.log`는
`agent harness verification: ok`, exit 0이다. 수정된 정확한 스모크 묶음의 첫
재시도 `f5_2_split_green_02.log`는 다른 세션의 13:32:42 레인 토큰 때문에
실행 전에 차단됐다. Godot 테스트 실패로 계산하지 않는다. 기능·경고·로드 검증은
레인이 해제되면 `f5_2_split_gates_01`로 이어 실행한다. 전체 F5-2 정본 씰은 아직 없다.

### S2/Tower 분할 검증 완료, 잔여 스킬 텍스트 준비 특정

`f5_2_split_gates_01`는 추가 회귀 묶음에서 **PASS=5 FAIL=2 TOTAL=7**을 기록했다.
Tower floor-title 3개, character-info 12개 단언은 아래 원본 비교로 분류했다.
구조 검사 재시도는 레인 진입 경쟁으로 실행 전에 차단됐고, 이후 경고 7/7과 load는
통과했다. 이 묶음의 RED를 숨기지 않고 `f5_2_split_visual_01` 화면 예약도 요구
스모크 실패를 확인해 창 확보 전에 종료했다. 그 예약은 플래그를 만들지 않았다.

자기 토큰 창 `f5_2_split_counterproof_01` **13:46:07~13:55:04 KST**에서 실제
런타임 5개 파일을 `3e7506c5f` 내용으로 잠시 역치환했다. 범위 한정 patch와 수리본
원본 바이트/해시를 사전에 보존했으며 테스트 뒤 5개 파일을 바이트 동일하게 복구했다.
`f5_2_original_runtime_baselines_01.log`도 Tower 제목 3개와 character-info 12개
오류를 그대로 출력했다. `f5_2_baseline_comparison_02.json`의 두 목록 일치는 true다.
이는 helper의 `ok`가 아니라 wrapper의 실제 RED까지 비교한 결과다.

Tower 구조 테스트의 전체 생성자 계수는 기존 인자 있는 scripted-event 팩토리를
포함하지 않던 봉인을 유지하면서, 이번 인자 있는 eager renderer 필드만 명시적으로
더하도록 정교화했다. `f5_2_tower_structure_baseline_02.log`는 기존 상속 경로 단언
**1개만** 남은 wrapper RED다. 새 생성자/즉시 객체 소유권 단언은 통과했다.

복구 후 `f5_2_split_focused_green_03.log`는 **PASS=5 FAIL=0 TOTAL=5**, wrapper
exit 0이다. 새 split, 기존 boot warmup, S2 playfield, actor arity cache, Tower
training dummy의 실제 경로를 검사했다. 최종 `f5_2_split_warning_final_01.log`는
7/7 경고 없음, `f5_2_split_load_final_01.log`는 graceful shutdown/load 통과다.

같은 창에서 수리본 S2 Vulkan을 검사했다. `f5_2_split_diag_s2_01`은 도구 인자
누락으로 Godot 실행 전에 종료됐고, 수정한 `_02`는 wrapper exit 0으로 수집됐다.
`f5_2_split_diag_s2_02_source.json`과 patch에 **3e7506c5f 기반의 미커밋 수리본** 및
10개 관련 파일의 실행 전후 동일 해시를 고정했다. 커밋 소스의 정본 레그로 취급하지
않는다. 진단 ON/5초, companion 전·중 0, 환경 유효, overflow false이며 캡처
`stutter_f_probe_battle_33320_20260908045324043/final.png`에서 실제 S2 배경·보스·
플레이어·HUD를 확인했다. 애니메이션/점수 오버레이 시점은 앞선 캡처와 다르다.
타원이나 playfield 형상 코드는 변경하지 않았다.

| 수리본 S2 관측 | 최대 ms | 의미 |
|---|---:|---|
| 기본 보스 준비 단계 | 171.157 | 8회에 나뉨, 이전 일괄 537.817ms 소진 제거 |
| Tower 조회/생성 | 1.573 | 자산 준비를 로딩 단계로 이동 |
| Tower 자산 단계 0~8의 최대 | 52.758 | 기존 준비 완료 뒤 다음 Tower 단계로 진행 |
| 캐릭터 정보 phase 7 / text 3 | 637.267 | 잔여 정지 주인은 스킬 텍스트 준비 |
| 독립 캐시 전체 | 652.842 | 위 스킬 텍스트를 포함하는 중첩 범위 |

이 진단의 전체 로그 ≥250ms 창은 **1개**, playable 26.548초다. 두 번의 짧은 진단에서
3→1창을 관측했지만 최종 120초 정본 통과나 캐시/스케줄링 효과를 배제한 배수 개선을
주장하지 않는다. 스킬 텍스트 준비를 추가로 수리하고 S1~4 정본 2레그씩을 진행한다.
창 종료 시 자기 플래그 삭제, companion 0, 우선순위 복구를 확인했다. 다음 확보는
**14:05:04 KST 이후**다. F5-2 전체와 디버그 후속은 아직 미완료다.

### 스킬 텍스트 설정의 부트 스크립트 준비 보장

`character_info_overlay_prewarm_text_utils.build_skill_text_prewarm_entries`는
선택 캐릭터와 무관하게 smasher/viper/commando의 설정을 모두 조회한다. 기존
entry queue에는 선택하지 않은 두 설정이 빠질 수 있었고, 준비 여부 확인 없이
`prewarm_instance → script_instance_cache.get_cached_script`로 들어가면 동기
`load(path)`가 실행될 수 있었다. 앞선 637ms 전체가 이 조회 비용이라고 단정하지
않고 설정 조회·snapshot·폰트 항목별 opt-in 라벨을 추가해 다음 캡처에서 구분한다.

세 실제 소비자를 `CHARACTER_INFO_SKILL_TEXT_MODULE_KEYS`로 명시하고 기존 entry
스크립트 큐에 등록했다. 로딩 중 character-info 준비는 세 스크립트의 완료를 확인한
뒤 기존 텍스트 빌더로 진행한다. 객체 생성이나 텍스트 준비를 첫 사용으로 미루지 않는다.

실제 빌더와 entry 계획을 사용하는 검증을 기존 split smoke에 추가했다.
`f5_2_skill_text_gate_red_01.log`는 외부 토큰으로 실행 전에 차단됐다.
재시도 `_red_02.log`는 **PASS=0 FAIL=1 TOTAL=1 / wrapper exit 1**이며 예상한
6개 단언(미준비 조회 1, 세 요청 누락 3, 비선택 entry 경로 누락 2)이 실패했다.
수리 후 `f5_2_skill_text_gate_green_01.log`는 split / boot warmup / H rev2 transition
세 검증 **PASS=3 FAIL=0 TOTAL=3 / wrapper exit 0**이다. 준비 전 cold lookup 없음,
준비 후 실제 빌더의 중복 제거·완료 동작을 함께 확인한다.

첫 경고 검사 `_warning_01.log`는 14:06:20에 확보된 다른 세션의 플래그 때문에
Godot 실행 전에 차단됐다. 해당 플래그를 수정하지 않고 자기 토큰 예약
`f5_2_skill_text_validation_01`에서 경고·load·S2 진단을 순서대로 재개한다.

이 예약은 Loading I2의 실행/토큰 해제와 30초 quiet를 기다린 뒤 **14:31:59~14:33:41
KST**에 자기 창을 확보했다. `_warning_02.log`는 **5/5 경고 없음**, `_load_02.log`는
**graceful shutdown / headless load passed**, 연속 실행 wrapper exit 0이다.
`f5_2_skill_text_diag_s2_01_source.json`은 HEAD `aa78c057b` 기반 미커밋 수리본의
관련 13개 파일을 전후 동일 해시로 고정한다. patch도 별도 보존했다.

S2 캡처 `stutter_f_probe_battle_34084_20260908053306715/final.png`에서 실제 760×750
Vulkan 배경·보스·플레이어·HUD를 확인했다. wrapper exit 0, companion 0, 환경 유효,
diagnostic overflow false다. 진단 ON/5초이며 최종 정본 수용으로 계산하지 않는다.

| 스킬 설정 readiness 수리 후 S2 관측 | 최대 ms |
|---|---:|
| character-info phase 7 / text 3 (13회) | 12.500 |
| 세 설정 조회 (각 1회) | 0.038 |
| 세 설정 snapshot | 0.221 |
| 개별 스킬 폰트 항목 (38개) | 4.890 |
| character-info 전체 단계 중 최대 (phase 0) | 102.111 |
| S2 기본 보스 분할 단계 (8회) | 157.713 |

전체 로그 ≥250ms 창은 **0개**, playable 26.681초다. 직전 진단의 text 3 최대
637.267ms와 비교해 큰 단일 호출은 사라졌고, 실제 로딩 준비 완료 뒤 설정 조회가
작게 끝남을 확인했다. 이전 구간의 내부 라벨은 없으므로 이전 637ms를 세 설정 각각의
컴파일 시간으로 소급 분배하지 않는다. 기능 RED/GREEN과 이 원인 확인을 근거로
수리를 보존하며, 성능 씰은 커밋 소스의 S1~4 × 2 정본 레그에서 별도 판정한다.

창 종료 시 자기 플래그 삭제·companion 0·우선순위 복구를 확인했다. 다음 확보는
**14:43:41 KST 이후**다. 최종 matrix 예약은 스테이지마다 전체 로그/환경 조건을
검사하고 RED이면 후속 스테이지를 실행하기 전에 진단하도록 준비했다.

스킬 텍스트 수리는 `dc637410f243f6a90b81a3c46a134a98dc474e2f`로 커밋했다.
정본 예약 `f5_2_final_matrix_01`은 이 HEAD를 고정하고 시작했다. 자체 cooldown 뒤
대기한 외부 플래그는 S5~7 `followup_validate_01`의 토큰과 일치한다
(14:42:03 KST 예약, 최대 3300초). 해당 소유자의 해제 전에는 진입하지 않는다.

이 대기 동안 디버그 후속은 측정 트리 밖 기존 증거 디렉터리의 patch와 검증 초안으로
준비했다. `f5_3_runtime_prepared.patch`, `f5_3_probe_prepared.patch`,
`stutter_f_debug_loading_smoke.gd.txt`는 **미적용·미검증**이다. 정본 런타임의 scoped
diff는 0을 유지하며, F5-2 측정 뒤 적용/RED/GREEN/실제 Vulkan을 별도로 진행한다.

### F5-2 정본 matrix 진행 — `dc637410f`

S1 창 `f5_2_final_matrix_01_s1`은 **15:15:11~15:22:40 KST**다. 외부 예약 해제와
quiet 30초 뒤 자기 토큰을 만들었고, `local_source_receipt_20260908_151639.json`은
13,365개 소스 해시 불일치 0 / 예상 밖 코드 0이다. 생성 UID 54개는 측정 코드가
아닌 로컬 산출물로 구분했다. 새 headless load도 통과했다.

| 스테이지 / 레그 | 전체 로그 ≥250ms 창 | playable 초 | 환경 / wrapper |
|---|---:|---:|---|
| S1 L1 | 0 | 27.202 | 유효 / exit 0 |
| S1 L2 | 0 | 24.683 | 유효 / exit 0 |

두 레그 모두 120초 정본, LOG+SAMPLES만 ON, ring OFF, 상세 진단 OFF다.
`f5_2_final_matrix_01_s1_boot_analysis.json`과 driver에 조건을 고정했다. 실제 캡처는
`stutter_f_probe_battle_39016_20260908061741401/final.png` 및
`stutter_f_probe_battle_39016_20260908062012271/final.png`다. 두 760×750 Vulkan
이미지에서 S1 보스·플레이어·HUD를 확인했으며, 첫 장은 점수 오버레이 도중이다.

S1 종료 시 자기 플래그 삭제 / companion 0 / 우선순위 복구를 확인했다. S2는
**15:32:40 KST 이후** 확보 가능하며, 외부 토큰이 있으면 추가 대기한다. 현재
통과 범위는 S1 두 레그이며, 전체 matrix와 F5-2 최종 수용은 아직 미완료다.

15:41 KST에 남은 S2~4 여섯 레그를 한 토큰 창으로 묶도록 예약을 정리했다.
각각 새 프로세스 / 120초 / LOG+SAMPLES / 스테이지별 전체 로그 검사는 유지한다.
기존 S2 대기 호스트 PID 23124의 명령·상태 `waiting`, 자기 Godot 0, 외부 S5~7
플래그 일치를 확인한 뒤 **그 대기 호스트만** 종료했다. 외부 플래그는 그대로다.
`f5_2_matrix_consolidation_01.json`에 남겼다. 기존 coordinator의 exit 1은 이
예약 정리에 따른 종료이며, S2 엔진을 실행하거나 측정 레그가 실패한 것이 아니다.

새 예약은 `f5_2_remaining_s234_01`, 소스는 같은 `dc637410f`다. S1 통과 레그를
유지하고 S2부터 진행하며, 어느 스테이지라도 기준을 넘으면 다음 스테이지 전에
중단해 원인을 확인한다. 최종 8레그 분석은 S1 두 경로와 새 창의 여섯 경로를 합친다.

### 16:13 저장 공간 이상과 재예약

`f5_2_remaining_s234_01` 대기 프로세스가 exit 1로 종료됐다. 마지막 출력은
Godot 0 / flag false / quiet 18초이며 `F5_WINDOW_BEGIN`과 새 레그 로그는 없다.
16:13 확인에서 D: 여유 174,063,616 bytes, driver JSON과 레인 플래그 모두
0 bytes였다. 저장 공간 고갈과 함께 관측된 환경 이상이며, 원래 예외 기록이
남지 않아 정확한 종료 원인이나 빈 플래그의 소유자를 단정하지 않는다.
**S2~4 엔진 미실행 / 성능 레그 실패 아님**으로 분리한다.

앞선 S5~7 `trace_metadata_01`은 15:47:28에 자기 플래그를 정상 삭제한 종료
영수증이 있다. 15:47:32 이후 플래그는 그 이전 토큰과 다르므로, 해당 예약이
계속 유지된 것으로 보았던 중간 설명은 정정한다. 빈 외부 플래그는 삭제하지 않았다.

16:16 이후 D: 공간은 30GB 이상으로 회복됐다. 기존 S1 두 레그의 `godot.log`
SHA-256은 이전 분석과 일치하고 battle/run JSON 및 PNG도 정상이다. 확인 결과와
사고 기록은 C:의 `AppData/Local/Temp/stutter_f_rev5_20260908/`에 보존했다.

재개 드라이버는 정본의 기존 5,000,000,000-byte 공간 기준을 확보 전/각 레그 전에
검사하고, 완성된 임시 JSON의 원자적 교체와 C: 실패 영수증을 사용하도록 보강했다.
토큰도 완성된 같은 디렉터리 임시 파일을 비덮어쓰기 이동으로 게시한다. `_02`는
PowerShell의 null 문자열 변환 때문에 기록 교체에서 실패했으며 엔진 미실행이다.
`[NullString]::Value`로 수정 후 실제 교체 fixture를 통과했다. 현재 재예약은
`f5_2_remaining_s234_03`, 소스는 동일한 `dc637410f`이며 빈 외부 플래그 해제를
기다린다. 새 디버그 역픽스처 환경 값도 저장/복구하고 정본에서는 0으로 고정한다.

### 2026-09-09 확인 — F5-2 정본 수용

외부 플래그가 해제된 뒤 예약 `_03`은 9/8 **17:28:33~17:46:19 KST** 자기 창에서
S2~4 여섯 레그를 수집하고 exit 0으로 끝났다. 소스 `dc637410f`는 17:30:09 전체
해시 검사 13,365개 / 불일치 0 / 예상 밖 코드 0이며, 새 headless load도 통과했다.
자기 플래그 삭제·종료 시 companion 0·호출자 우선순위 복구를 확인했다.

| 스테이지 | 전체 로그 ≥250ms 창 L1 / L2 | playable 초 L1 / L2 | 정본·환경·wrapper |
|---|---:|---:|---|
| S1 | 0 / 0 | 27.202 / 24.683 | 두 레그 유효 / exit 0 |
| S2 | 0 / 0 | 29.871 / 27.641 | 두 레그 유효 / exit 0 |
| S3 | 0 / 0 | 25.906 / 25.620 | 두 레그 유효 / exit 0 |
| S4 | 0 / 0 | 26.391 / 26.092 | 두 레그 유효 / exit 0 |

모두 새 프로세스 120초, LOG+SAMPLES만 ON, ring OFF, 상세 진단 OFF이며,
측정 중 동반 프로세스·허용 이후 우선순위 이탈·디스크 기준 오염은 없다.
`f5_2_final_matrix_01_complete_boot_analysis.json`에서 동일 probe/wrapper 해시와
각 스테이지 2레그를 검증했다. wrapper의 실제 `STUTTER_F_PROBE_OK exit=0`
종결행도 여덟 개 확인했다. S2~4 여섯 760×750 PNG를 추가로 직접 확인했고,
각 보스·플레이어·스테이지·HUD가 표시된다. 일부 장면은 기존 점수 화면 전환 중이다.

`f5_2_candidate_acceptance_20260909.json`에 분석/소스/driver/PNG 해시와 수용 범위를
고정했다. **F5-2만 performance_accepted=true, source=dc637410f, unlanded**다.
이후 디버그 부트 준비를 바꾸면 그 최종 소스의 정본 matrix를 별도로 다시 검증한다.
9/9 01:35에는 레인 플래그가 없고 D: 여유는 약 38GB였다. 이전 빈 플래그 삭제
질문은 이미 해제되어 더 이상 작업의 선결 조건이 아니다. 현재 사용자 에디터는
유지하며, 디버그 수리의 안전한 편집과 일반 기능 검증을 진행한다.

### F5-3 적용과 RED — 2026-09-09

F5-2 증거 문서는 `c042225bebcc426b263f80760f61e116a5641a78`로 별도 커밋했다.
그 런타임에서 새 `stutter_f_debug_loading_smoke.gd`만 추가한 뒤 실제 smoke wrapper를
실행했다. `f5_3_debug_loading_red_02.log`는 **PASS=0 FAIL=1 TOTAL=1 / wrapper exit 1**,
새 계약 위반 18개를 검출했다. 파싱 오류가 아니라 닫힌 메뉴 생성, 첫 선택 외 메뉴
생성, 반복 입력의 목록 재생성, 툴팁 캐시 소거, 캐시 문맥/빈 목록 처리, 단계적
준비 API와 로딩 완료 경계 누락을 검출한 RED다. 우선순위 복구도 확인했다.
`_01` 실행은 실행 파일 자동 탐색 중 자기 셸만 중단했으며 엔진 미실행이다.

수리는 다음 기존 소유자에 적용했다.

- 메뉴 닫기·공 속도 상태 조회는 캐시 조회를 사용한다. 선택한 메뉴의 열기와 기존
  캐시 API가 없는 호출자의 호환 동작은 유지한다. 전환기는 기존 입력 라우터의
  필드이며, 존재하지 않는 registry key를 새로 만들지 않았다.
- 실제 디버그 소비자 10개를 조기에 스크립트 요청하고 공통 로딩 단계 5에서
  생성 준비를 확인한다. 무공 텍스트는 단계당 최대 2항목, 영펫은 단계당 카드 1개와
  스킬 풀로 나누고 모두 완료된 뒤 입력 준비를 넘긴다.
- 무공 입력은 준비한 목록을 재사용한다. 캐릭터·언어·카탈로그 객체·전환 설정이
  달라지면 갱신하며, 빈 목록과 준비 완료 후 툴팁 레이아웃도 캐시로 유지한다.
  영펫의 매 열기 로드아웃 동기화와 스테이지/NPC 모델 갱신은 그대로다.
- 진단 probe의 debug 모드는 실제 F1~F7 입력을 통해 최초/반복 열기, 같은 키
  닫기, F5→F6 직접 전환을 관찰한다. 입력 동기 호출 전후의 전체 registry 인스턴스/
  스크립트 신규 경로도 측정 시계 밖에서 기록한다. 역픽스처는 디버그 부트 준비만
  제거한다. 정본 steady와 혼합해 성능 수용을 주장하지 않는다.

CI/pre-push에 새 smoke를 함께 등록했고 소유권/아키텍처 문서를 갱신했다.
`agent harness verification: ok`와 scoped `git diff --check`는 통과했다.
01:40 이후 외부 토큰이 생겨 첫 정방향 wrapper는 엔진 실행 전에 중단됐으며,
`run_f5_debug_checks_20260909.ps1 -Tag f5_3_functional_01`이 해제 후 기능 9개→경고
9개 경로→load 순서로 실행하도록 대기했다. 에디터가 열린 동안의 일반 검증과
독점 성능 측정은 구분하며, 사용자 에디터를 닫거나 외부 토큰을 지우지 않는다.

정방향 `f5_3_functional_01_smoke.log`는 **PASS=8 FAIL=1 TOTAL=9**다. 새 계약,
switcher owner, perk prewarm/tabs, lingpet picker, F5 boot split, B boot warmup,
H rev2 transition이 통과했다. `debug_menu_direct_switch_smoke`만 기존 F9 우선순위와
어긋난 두 단언으로 실패했다. 해당 입력·메뉴 라우터 및 테스트는 이번에 변경하지
않았다. switcher를 `c042225be` 원문으로 잠시 바꾼 실제 비교에서도 정확히 같은
두 오류를 검출했고(`f5_3_direct_switch_baseline_01.log`, wrapper exit 1), 후보
파일은 원래 SHA-256으로 복구했다. F9를 첫 네 메뉴보다 앞에 올리지 않는다.
복구 뒤 새 계약과 switcher owner는 다시 통과했다.

`f5_3_warning_01_warning.log`는 변경 9개 GDScript 경로 / 경고 0 / wrapper exit 0이다.
기존 `battle_boot_resource_prewarm_smoke`를 함께 실행했을 때, 이미 기록한 오버레이
단언 8개 외에 새 디버그 준비로 달라진 아이콘 요청 횟수 1개도 검출했다. 이 fake는
실제 자산 재생성 수가 아니라 호출 수를 세므로 overlay/debug의 두 요청과 동일
아이콘 소유자 전달을 확인하도록 기대값을 수정했다. 실제 렌더러의 완료된 준비
재사용은 기존 perk prewarm 검사에서 통과했다. 후속 `f5_3_resource_recheck_02.log`는
기존 오버레이 단언 8개만 남겼고 새 디버그/공유 아이콘 계약은 통과했다. 해당 테스트
경고 검사도 1/1 통과했다. 동시 검증 중 perk icon 검사에서 나온
threaded texture 대기 경고 및 종료 ObjectDB 경고는 숨기지 않으며, 성능 근거로
해당 일반 smoke 시간을 사용하지 않는다.

### F5-3 실제 입력 경로 정정과 기능 수용 — 02:10 KST

첫 S3 probe `stutter_f_probe_battle_45092_20260908165830896`는 폐기하지 않고 실패
증거로 남긴다(wrapper 1, serious 10). F9를 공 속도 메뉴로 간주했으나 실제 전체
입력 경로에서는 `battle_pre_intro_stage_input_router`가 먼저 강제 스테이지 완료를
처리했다. 이로 인해 결과 화면으로 넘어갔고, 기존 result presenter가
`has_visible_effects`에 3개 인수를 전달하는 반면 renderer는 2개를 받는 별건 오류가
9회 나타났다. 두 소유자는 이번에 변경하지 않았다. 나머지 1개는 probe 종료 계약
실패다. 입력 우선순위나 F9 동작을 바꾸지 않고 실제 대상 F1~F7로 검증을 바로잡았다.
공 속도 피커를 부트 목록에 억지로 추가하지 않았으며, 캐시 기반 닫기/조회 호환 수리는
기존 호출자를 위해 유지한다. 이 별건은 F5-3 수리의 성능 회귀로 판정하지 않는다.

또한 `Input.parse_input_event()`만 감싼 이전 1~3µs는 큐 삽입 시간이므로 철회한다.
최종 debug probe는 입력 전 대기 이벤트를 비운 뒤 parse+flush를 함께 측정하고,
실제 `input.shell.dispatch` 카운터가 정확히 1 증가했는지 확인한다. registry 전체
인스턴스/스크립트 전후 스냅샷은 타이머 밖에 둔다. 변경 후 새 계약 smoke는
`f5_3_actual_keys_green_01.log` **PASS=1 FAIL=0**, Plan/probe 경고 검사도 **2/2 통과**다.

최종 소스의 `f5_3_final_load_02_load.log`는 **graceful headless shutdown complete /
Godot headless load check passed. / wrapper exit 0**이다. 세 실제 Vulkan 실행은
같은 런타임·테스트·probe·wrapper 11개 해시의 전후 동일성을 확인했다.

| 실제 debug 실행 | wrapper / engine / serious | F1~F7 최초·반복 14회 | 부트 준비 / 입력 콜드 생성 |
|---|---|---|---|
| S3 정방향 `_functional_02` | 0 / 0 / 0 | 열기·같은 키 닫기·dispatch 모두 통과 | 완료 / 0 |
| S3 부트 준비 제거 `_reverse_02` | 1 / 1 / 1, 의도한 RED | 동일 기능 모두 통과 | 미완료 / 4개 피커 |
| S1 정방향 `_functional_02` | 0 / 0 / 0 | 동일 기능 모두 통과 | 완료 / 0 |

세 실행 모두 F5→F6 직접 전환 및 캐릭터·스테이지 선택 불변을 통과했다. 정방향
28개 입력에는 신규 registry 인스턴스/스크립트가 없다. 역픽스처에서만 캐릭터·스테이지·
날씨·영펫 피커 각각의 스크립트와 인스턴스가 처음 생성됐고, 무공 텍스트와 영펫 카드
준비 완료도 playable 시점에 false였다. 첫 열기/반복 진단은 다음과 같다.

| 메뉴 | S3 역픽스처 첫 / 반복 ms | S3 수리본 첫 / 반복 ms |
|---|---:|---:|
| F1 캐릭터 | 16.379 / 0.823 | 1.014 / 0.905 |
| F4 무공 | 115.441 / 0.598 | 0.675 / 0.890 |
| F5 스테이지 | 53.541 / 1.101 | 1.043 / 1.151 |
| F6 날씨 | 11.462 / 0.567 | 0.612 / 0.621 |
| F7 영펫 | 184.572 / 0.660 | 0.891 / 0.682 |

사용자 에디터 PID 40468이 함께 열려 있어 위 시간은 **원인·기능 진단 전용**이다.
독점 성능 교차나 개선율로 사용하지 않는다. 모든 자동화 실행은 BelowNormal을
검증했고 호출자 우선순위를 복구했다. 세 케이스의 F1~F7 최초 PNG 21개와 정방향
최종 PNG 2개를 760×750에서 직접 확인했다. 메뉴, 한글, 아이콘, 기존 보스·플레이어·
HUD가 표시되며 메뉴 종료 뒤 전투 화면으로 돌아온다. 아이템 지급/선택은 하지 않았다.

정방향 S3: `stutter_f_probe_battle_40244_20260908170251093`,
역픽스처 S3: `stutter_f_probe_battle_45892_20260908170417829`,
정방향 S1: `stutter_f_probe_battle_43828_20260908170903798`.
`resume_20260908/f5_3_functional_acceptance_20260909.json`에 원본/소스/PNG 해시와
**functional_accepted=true / performance_accepted=false / unlanded**를 고정했다.
이전 준비 patch들은 적용 전 보존본으로, 현재 수리본 위에 다시 적용하지 않는다.

남은 게이트는 최종 커밋 소스의 S1~4 각 2회 / 120초 정본 전체 로그다. 기존
`dc637410f`의 8레그 수용은 그 소스에만 유지한다. 에디터·외부 레인 해제와 30초 quiet,
디스크 5GB, 10분 cooldown, nightly gate를 확인한 뒤 자기 토큰/셸 env로 실행한다.
8레그를 03:00 전에 끝낼 여유가 없으면 나이틀리 종료까지 진입하지 않는다.
원 인계서 정리 범위는 F7 CLOSED(사용자 F5 판 대체), (b) 유예, F-VIS-01/F-PROD-04
별건, 계측 비용 목록 유지다. 이번에 추가한 상세 부트 라벨은 opt-in이며 정본 OFF,
debug 입력 스냅샷은 debug probe 전용이다. 기존 정본 계측 제거는 관제탑 결정이다.

### a4b89184b 재기반 — 2026-09-09

사용자가 기존 기준 `365fcf63b` 이후 58커밋과 후보 33경로 중 13개 중첩을 지목하며
재기반을 지시했다. 새 트리 없이 기존 브랜치에서 11개 커밋을 재적용했다. 이전 tip은
`codex/stutter-f-rev5-pre-rebase-08aa617c8-20260909` 참조로 보존했다. 이전 소스의 예약
`f5_final_08aa617c8_s1234_01`은 **엔진 레그 0 / 토큰 미획득 / waiting**을 확인하고
자기 대기 프로세스 PID 47420만 종료했다. 취소 사유는 별도 영수증에 남겼으며 기존
driver나 수용 로그를 덮어쓰지 않았다.

자산은 삭제·재다운로드하지 않았다. LFS 속성과 다른 일반 Git 자산 366개를 HEAD blob과
바이트 비교했고, 풀어 둔 LFS 자산 2,048개(8,625,142,175 bytes)는 고정 manifest의
콘텐츠 해시·크기·HEAD pointer blob과 비교해 모두 일치했다. 재기반 동안 이 검증된
자산에만 격리 인덱스의 assume-unchanged를 임시 설정하고, 완료 후 2,414개 모두
원래 상태로 복구했다. 소스나 실제 WIP를 숨긴 상태로 검증하지 않는다. `_before.json`의
LFS 0개 중간 기록은 manifest kind 오인으로 실행되지 않은 시도이며, 실제 증거는
`f5_rebase_lfs_hash_and_flags_before_02.json`의 2,048개다.

| 중첩 범위 | 결합한 내용 |
|---|---|
| 탑 흐름 렌더러·상태 | FB23 텍스트/지도 캐시, 런 식별자, 불씨 지도 준비를 유지. 기존 9단계 뒤 불씨의 실제 `prewarm_step()`을 연결하고 완료 전 readiness를 넘기지 않음 |
| 부트 컨트롤러·워밍업/entry 계획 | 불씨 전투 준비·FB23 `prepare_new_run_map_step`·Loading I `collect_audio_paths`를 유지하면서 F의 선행 스크립트·분할 준비를 결합 |
| 매치 플로우·update key sets | 불씨 승패 판정과 `ember_run_life_state` 등록을 유지. F5-1 `handle_round_restart`의 축소 의존성과 역픽스처 유지 |
| probe·wrapper | 착지된 불씨 진단/반복 서브 규칙을 유지하며 F의 재시작·debug 모드를 결합. `SamplesOnly`와 launch lane guard는 이미 상위에 있어 중복 diff가 사라짐 |
| CI·pre-push·문서 | 양쪽 테스트와 소유권 내용을 유지. 원장/아키텍처 충돌은 한쪽을 버리지 않고 병합 |

실제 충돌은 aa78 단계의 탑 렌더러·상태·원장, 마지막 debug 단계의 원장·아키텍처에
발생했다. 재기반 직후 diff는 32경로이며, 아래 Loading I 검증 동기화 뒤 최종 후보는
33경로다. `range-diff`에서 S1 ambient RNG 수리,
상세 부트 계측 2커밋, 스킬 텍스트 readiness 수리는 같은 patch이며, 매치·probe 차이는
상위 문맥/중복 수리 보존, 탑 차이는 불씨 준비 결합으로 설명된다.

**기존 수치의 효력:** 재기반은 과거 원본 로그와 당시 수용을 무효화하지 않는다.
F5-1의 `892f9a6f5` 교차 1.549/1.594ms와 F5-2의 `dc637410f` 전체 ≥250ms 창 0/0×4는
그 소스에 대한 유효한 기록으로 유지한다. 다만 다른 착지가 부트·점수·렌더·probe를
바꿨으므로 **그 수치를 재기반 조합의 성능 씰로 그대로 전이할 수는 없다**. 재기반본
기능 회귀와 새 정본 8레그를 별도 판정하며, 옛 로그를 새 HEAD로 재라벨하지 않는다.

CI/pre-push의 immutable-tree 목록 검사는 `tests=445 missing=7 allowed=7 new=0 stale=0
errors=0 / Focused smoke inventory: ok`다. 기존 allowlist의 7개 별건을 삭제하거나
현재 coverage로 주장하지 않는다. 누락됐던 무시된 skill mirror는 정본으로 생성해
64개 파일과 generator 10개 검사가 통과했다.

추가 전역 하네스 `f5_rebase_harness_02.log`는 기준선 RED 4개다. 지정 기준 커밋에도
`tools/clear_verified_godot_cache.ps1`, `tools/agent_worktree_lifecycle.ps1`,
`tools/remove_completed_agent_worktree.ps1`가 없고 storage lifecycle 문서 연결도 없다.
이 파일들의 부재를 `a4b89184b` 트리에서 확인했다. 저장공간 정책을 우회하거나 본 트리의
미커밋 도구를 가져오지 않는다. 나이틀리도 03:00:13에 같은 storage-lifecycle 단계
FAIL/exit 1로 종료했으며, full smoke 완료로 주장하지 않는다. 측정 금지 구간은 이
실제 종결 영수증과 host 부재로 해제됐지만 다른 세션의 S5 정본 토큰은 계속 존중한다.

충돌 부위에는 실제 탑 로딩이 불씨 4개 조각과 pickup drawer까지 준비해야 완료되는
검증을 추가했다. 마지막 불씨 단계를 생략하는 임시 역수리로 RED를 확인한 뒤 원복하고,
F 집중 검사와 불씨·FB23 R1·Loading I 소비자, 변경 GDScript 경고, headless load를
재기반본에서 다시 실행했다. 외부 레인 해제 이후의 실제 결과는 아래와 같다.

03:12 외부 레인이 해제된 뒤 불씨 단계 생략 역픽스처는 정확히 6개 단언으로
**PASS=0 FAIL=1 TOTAL=1 / wrapper exit 1**을 냈다. 렌더러는 재기반 HEAD의 바이트로
복구했다. `f5_rebase_standard_01`은 **PASS=14 FAIL=2 TOTAL=16**, 변경 26개 스크립트
경고 0, graceful headless load 통과다. 아래 두 실패를 기준선/결합 변경으로 나눴다.

- Loading I의 339개 상한은 불씨 착지 뒤 지정 기준의 실제 340개에도 이미 맞지 않았다.
  `a4b89184b`의 Entry/UpdatePlan을 잠시 별도 검증 파일로 읽어 실제 등록 목록을 비교했다.
  기준 340 → 재기반 347, 제거 0, 추가 7이다. 추가 경로는 `viper_skill_config`,
  `commando_skill_config`, `battle_scene_modal_gate_controller`, `character_debug_picker`,
  `stage_debug_picker`, `weather_debug_picker`, `lingpet_debug_picker`다. 앞 두 경로는
  비선택 캐릭터의 스킬 설명 준비, 나머지는 실제 디버그 입력 소비자다. 음원 214,
  전환 텍스처 59, 합성 프레임 4는 그대로다. 명시된 목록을 근거로 스크립트 상한만
  347로 갱신했다. `f5_rebase_budget_reverse_01.log`의 과다 등록 695개는 정확히
  스크립트 상한 단언 1개로 실패했다(wrapper 1). 비교용 파일 3개는 해시가 같은 증거
  복사본을 남기고 격리 트리에서 제거했으며 커밋하지 않는다.
- 탑 구조 검사의 두 실패는 기준과 재기반에서 동일한 런타임 때문이다. 이미 owner는
  `tower_ascent_debug_node_progress → tower_ascent_flow_runtime`을 거치고, FB23 준비를
  포함한 runtime은 539행이다. 실제 상속 사슬을 모두 검사하고 runtime 상한을 좁게
  550행으로 조정했다. 나머지 facade/map 500행 상한, eager 생성·entry 준비·draw
  콜드 생성 금지 검사는 유지한다. 런타임 파일의 코드를 이 검사에 맞춰 변경하지 않았다.

`f5_rebase_restart_semantic_binding.json`은 F5-1 수용 소스와 재기반 소스의
`handle_round_restart` 함수가 정확히 같고 `match_flow_controller`와
`match_round_restart_controller` blob도 동일함을 기록한다. 재기반 focused smoke에서
20개 재시작 조합의 점수/RNG/이벤트 순서와 12개 cold 소유자의 RNG 동등성도 통과했다.
이는 기존 원인 수리가 유지된다는 기능 근거이며 새 조합의 ms를 재측정했다는 뜻은 아니다.

재검사 `f5_rebase_standard_02`는 **03:21:19~03:22:52 KST / wrapper exit 0**이다.
집중 스모크는 **PASS=16 FAIL=0 TOTAL=16 / All Godot smoke tests passed.**,
변경 GDScript **27/27 / warnings 0**, headless는 **graceful shutdown complete /
Godot headless load check passed.**다. 호출자 우선순위 복구를 확인했다. 불씨 규칙과
174개 표현 검사, FB23 지도 12개 graph/RNG/deep-copy 사례, Loading I metadata/scheduler도
이 16개 안에 포함된다. 일부 기존 perk 아이콘 검사에는 threaded texture 대기 경고,
일부 종료에는 ObjectDB 경고가 남으며, 이를 GDScript 경고나 성능 통과로 혼동하지 않는다.
범위 diff 검사는 통과했다. 표준 런타임 게이트와 앞서 기록한 전역 하네스 기준선 RED
4개는 서로 다른 결과다. 이제 이 재기반 검증본을 고정하여 실제 입력·정본 측정을 진행한다.

### 재기반 소스 4e9630ace 실제 입력 및 정본 8레그 — 2026-09-09 03:33~03:58

S3 디버그 정방향 `stutter_f_probe_battle_40452_20260908183320487`은 wrapper/engine/
serious **0/0/0**, 역방향 `stutter_f_probe_battle_15484_20260908183400979`은 의도한
**1/1/1**이다. 양쪽 모두 실제 F1~F7 최초·반복 14회 열기/같은 키 닫기/dispatch=1,
F5→F6 직접 전환, 선택 불변을 통과했다. 정방향은 준비 완료와 콜드 생성 0이고,
역방향에서만 캐릭터·스테이지·날씨·영펫의 첫 스크립트/인스턴스가 생성됐다.
무공 텍스트·영펫 카드 준비 미완료도 역방향에서만 검출했다. 두 실행의 메뉴 PNG 14개와
정방향 복귀 PNG 1개를 760×750에서 확인했다. 역방향은 의도한 실패이므로 최종 PNG를
만들지 않는다. `f5_rebase_debug_functional_acceptance_20260909.json`은 기능 수용만
기록하며 시간의 독점 성능 수용은 하지 않는다.

정본 창 `f5_rebase_4e9630ace_matrix_01`은 **03:35:05~03:58:07 KST**다. 자기 토큰을
플래그에 기록하고 같은 셸 env에 설정했으며, 종료 시 자기 토큰 삭제와 우선순위 복구를
확인했다. 획득 직후/해제 때 동반 Godot 0, 모든 레그 실행 중 동반 Godot 0이다.
디스크 5GB·quiet 30초·cooldown·nightly 종결 조건을 확인했다. 03:36의 독점 창 내부
`local_source_receipt_20260909_033636.json`은 **13,454파일 / 불일치 0 / 예상 밖 코드 0**이다.
이 창에서 headless load도 다시 정상 종료했다.

아래 8개 모두 독립 fresh 프로세스, 120초, LOG+SAMPLES만 ON, ring/상세 진단/역픽스처
OFF, BelowNormal admission, 환경 유효, wrapper/engine exit 0 및 serious error 0이다.
모든 최종 PNG를 760×750에서 직접 확인했으며 파일 해시는 별도 visual review에 고정했다.
케이스 이름 접두사는 `stutter_f_probe_battle_47148_`이다.

| 레그 | 케이스 접미사 | playable까지 초 | 전체 로그 ≥250ms 창 | 판정 |
|---|---|---:|---:|---|
| S1 L1 | `20260908183736985` | 28.237 | 1 | 통과 |
| S1 L2 | `20260908184009077` | 26.561 | 0 | 통과 |
| S2 L1 | `20260908184239345` | 27.529 | 0 | 통과 |
| S2 L2 | `20260908184510644` | 27.370 | 0 | 통과 |
| S3 L1 | `20260908184741787` | 26.194 | 0 | 통과 |
| S3 L2 | `20260908185011530` | 26.410 | 0 | 통과 |
| S4 L1 | `20260908185241650` | 26.530 | 0 | 통과 |
| S4 L2 | `20260908185512762` | 49.190 | 3 | 실패 |

합산 분석 `f5_rebase_4e9630ace_matrix_01_complete_boot_analysis.json`은
**matrix_complete=true / canonical_window_gate_passed=false**다. 개별 엔진은 모두
정상 종료했지만 S4 분석 후 driver는 **exit 1**로 수용을 거절했다.
`f5_rebased_matrix_rejection_20260909.json`에 소스·driver·합산 분석·8개 PNG 확인
영수증 해시를 묶고 **performance_accepted=false / landed=false**를 고정했다.
실패 레그를 버리고 일곱 레그만으로 통과시키지 않는다.

| S4 L2 원본 Samples 행 | 정지 라벨 | 최대 ms |
|---|---|---:|
| 8 | `draw.shell.lookup_frame_controller` / 상위 `draw.shell.total` | 531.621 / 747.290 |
| 13 | `process.frame.intro` / 상위 `process.shell.total` | 598.256 / 612.341 |
| 51 | `02_texture_resources.sub_00_battle_resources_script_wait` / 상위 `process.shell.total` | 318.408 / 318.894 |

중첩 라벨은 같은 창으로 묶었으며 **서로 다른 창 3개**다. 모두 부트 구간이며 전투 관측
≥250ms 창은 없다. S1 L1의 한 창도 같은 resource script wait 263.462ms(상위 shell
264.227ms)다. 첫 draw는 `battle_scene_shell._get_battle_frame_controller()`에서
registry `get_instance → get_cached_script/load → new`로 이어진다. 초기 인트로는
readiness의 `battle_boot_warmup_controller` 조회 경로가 있으나, 현재 라벨만으로
598.256ms 전체를 특정 내부 호출 하나에 귀속하지 않는다.

셸·프레임 컨트롤러·인트로·startup·script cache·boot queue 6파일은 `08aa617c8`과
바이트가 같다. 같은 S4 L1의 첫 draw 조회는 68.874ms, 초기 intro 최대 212.642ms였다.
따라서 코드 결합의 인과 회귀나 외부 부하로 단정하지 않고 **현재 조합의 관측 실패**로
분류한다. 기존 F5-1/2의 과거 수용은 보존하지만 이 실패를 덮는 근거로 전이하지 않는다.
S4 상세 진단 2회도 아래처럼 같은 `4e9630ace`를 고정한 별도 창에서 실행했다.

### S4 추가 상세 진단과 최종 재기반 판정 — 2026-09-09 04:13~04:20

`f5_rebase_s4_diagnostic_01`은 10분 cooldown 및 외부 S7/화면 검증 해제 뒤 토큰을
획득했다. 전체 소스 13,454파일 검증과 headless를 다시 통과하고, 상세 계측 ON /
전투 수집 5초 / S4 두 fresh 프로세스를 실행했다. 둘 다 wrapper/engine/serious
**0/0/0**, probe의 독점·우선순위·디스크 계약은 유효했다. driver는 진단 수집
**exit 0 / diagnostic_collected / performance_accepted=false**로 종료했다.
자기 토큰 삭제, 호출자 우선순위 복구, 종료 시 동반 Godot 0도 확인했다.

| 진단 케이스 접미사 (`stutter_f_probe_battle_47212_`) | playable까지 초 | ≥250ms 창 | 상세 계측 주요 최대 |
|---|---:|---:|---|
| `20260908191734339` | 61.968 | 10 | character-info text phase 0: 724.406ms; perk unlock panel: 462.414ms; texture request window: 403.784ms |
| `20260908191852973` | 35.817 | 3 | texture request window: 783.028ms; character-info phase 4: 150.762ms |

첫 진단에서는 최초 frame-controller 조회도 503.219ms였다. 두 진단의 전체 PNG도
760×750에서 확인했다. 부트가 완료되고 실제 전투로 진입하며 리소스/파서 오류는 없다.
정본과 다른 상세 계측·5초 실행이므로 이 두 결과로 120초 8레그를 대체하지 않는다.
정본의 3개 창을 특정 재기반 변경 한 곳의 회귀로 확정할 대조군도 아니다.

04:19:36 추가 호스트 관측에서는 가용 메모리 8,643MB와 `PagesPersec=52,164`,
별도 `git-lfs` 프로세스가 보였다. 04:20:11 보존 스냅샷은 가용 10,858MB,
`PagesPersec=3,051`, 전체 CPU 25%였으며 `git-lfs → sh → git add --sparse` 부모
사슬을 기록했다. 프로세스는 종료하거나 변경하지 않았다. 이는 **그 시점의 진단 부하
참고 자료**이고, 03:55 정본 레그를 소급해서 환경 무효로 바꾸는 증거가 아니다.
부하의 영향이나 코드 결합의 인과는 미확정으로 유지한다.

증거는 `f5_rebase_s4_diagnostic_01_driver.json`, `_s4_boot_analysis.json`,
`local_source_receipt_20260909_041629.json`,
`f5_rebase_diagnostic_host_snapshot_20260909_0420.json`에 보존했다.
추가 진단 뒤 런타임·테스트·probe·wrapper를 변경하지 않았으므로 표준 게이트 결과는
동일 소스에 유지된다. 마지막 커밋은 이 보고서만 갱신하며 관련 검사는 diff 검사다.

최종 판정: **a4b89184b 재기반과 표준 게이트 통과 / F5-3 기능 재검증 통과 /
재기반 정본 8레그 성능 수용 실패 / 미착지**. 기존 F5-1·F5-2 수용은 각 과거 소스의
증거로 유효하며, 새 조합의 수치로 전이하지 않는다. 현재 후보를 성능 통과로 착지하면
안 된다. 남은 성능 경계는 첫 프레임·초기 인트로의 콜드 모듈 조회와 부트 요청/준비
지연의 추가 분리 및 통제된 조건의 정본 재판정이다. 실패를 숨기는 선택 재측정이나
추측성 런타임 수리는 이 재기반 커밋에 넣지 않았다.
