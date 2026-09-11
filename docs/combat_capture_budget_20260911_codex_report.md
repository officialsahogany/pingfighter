# 자동저장 잔여 프레임 비용 수리 후보

- 기준: `17b5f0210c9a51a42245f89e1b257b06c34ee79e`
- 브랜치: `codex/combat-capture-budget-20260911`
- 작업 폴더: `E:/codex_tmp/bosspong_combat_capture_budget_17b5f021`
- 본 트리 편집·착지·커밋 없음. 관제탑의 실판 측정 대기 상태다.
- 로그/실행 래퍼: `D:/tmp/combat_capture_budget_20260911/`

## 변경

`process.frame.combat_capture`가 코디네이터의 실제 캡처 호출 전체를 잰다.
하위 라벨은 `graph`, `identity`, `build`, `snapshot`, `score_identity`,
`owners`, `assemble`, `base_copy`, `fingerprint`, `admission_copy`, `admission`이다.
합계 라벨과 하위 라벨을 함께 더하지 않는다.

득점에서는 기존처럼 신원/점수 스칼라와 대기 상태만 기록한다. 이후 스코어보드
대기 프레임에서 다음 순서로 처리하며 같은 프로세스 프레임의 반복 `poll()`은
다음 단계를 실행하지 못한다.

1. 그래프 동기화.
2. 런타임 빌드·플로우 스냅샷·점수·소유자 상태를 한 프레임에서 함께 캡처.
3. 이전 combat image를 제외한 durable base 복사.
4. base 지문 생성과 독립 이미지 준비.
5. 전용 커서로 데이터 검사/깊은 복사를 호출당 2,000us 예산으로 나누어 처리.
6. 완성된 이미지의 소유권을 코디네이터에 넘기고 기존 워커가 직렬화/저장.

부분 이미지, 객체 참조, 64단계를 넘는 중첩은 요청으로 넘길 수 없다. typed container와
packed array 복사도 검사한다. 이미 검사한 이미지를 요청 시 다시 전체 순회/복사하지 않는다.
일반 `request_snapshot()` 경로의 검증과 복사 계약은 유지한다.

플로우의 일반 `export_snapshot()` 기본 동작은 같다. combat 호출만 앞 프레임에서
완료한 그래프 동기화를 중복 실행하지 않는다. 단계마다 run/node/stage/score 경계를
확인하며 변경·reset·detach·삭제는 부분 캡처를 취소한다. 실패 시 서브 잠금,
실패 UI/입력 계약, writer 재시도, 삭제 generation barrier, 종료 시 캡처/저장 배출을 유지한다.
종료 배출은 프레임 예산의 명시적인 예외다.

`physics.score_event` 아래 다음 구간도 추가했다.

- `live_gate_first_score`
- `ember_presentation_clear`
- `victory_highlight_record`
- `combat_checkpoint_gate`
- `callback.reset_ball` (호출자의 기존 라벨 안에 중첩되는 라벨)

## 실행한 검증

| 검사 | 결과 | 실제 래퍼 exit | 로그 |
|---|---|---:|---|
| S2 저장/워커/종료/준비 이미지 admission | 255 단언, 실패 0 | 0 | `budget_s2_1.log` |
| S5 불씨 OFF | write 108 + read 162 + wait 181 + supervisor 16 = 467, 실패 0 | 0 | `sealed_off.log` |
| S5 불씨 ON | write 114 + read 162 + wait 181 + supervisor 16 = 473, 실패 0 | 0 | `final_clock_on.log` |
| 복사 커서 | 11 단언, 실패 0 | 0 | `budget_final.log` |
| 득점 컨트롤러/콜백 라벨 | 6 단언, 실패 0 | 0 | `score_labels_focused.log` |
| 즉시 캡처 역검사 | write 83 단언 중 의도한 실패 21, 엔진 오류 없음 | 1 | `budget_inline_reverse.log` |
| 실패 modal 수명주기 역검사 | wait 의도한 실패 21, 엔진 오류 없음 | 1 | `clock_failure_reverse.log` |
| headless load | graceful shutdown terminal 확인 | 0 | `load_budget2.log` |
| 접촉 경고 스캔 | 11 scripts, 경고/오류 없음 | 0 | `warning_clock_final.log` |
| diff check | 공백 오류 없음 | 0 | 최종 격리 트리 `git diff --check` |

S5 write 단언 수는 실제 분할 프레임마다 반복 poll 방지를 검사하므로 실행별로 다르다.
저장본은 전용 경로에 실제 기록하고 새 자식 프로세스에서 복원했다. 부분 캡처 상태에서
경계를 바꾸는 검사, 실패/명시적 미저장 계속/재시도, 종료 직전 캡처 배출도 포함한다.

병렬 재검사 `sealed_on.log`에서 기존 아이템 복귀 시각 단언이 한 번 실패했다.
진단 재실행 `anchor_diagnostic_on.log`은 통과했으며, 코드 대조에서 테스트가
아이템 자신의 정지 시각 대신 먼저 읽힌 스킬 정지 시각을 기준으로 삼는 것을 확인했다.
아이템의 실제 정지 시각으로 기대 복귀량을 계산하도록 테스트만 수정했다. 임의 허용 오차를
추가하거나 생산 정지/복귀 로직을 바꾸지 않았다. 교정 후 ON 정상/수명주기 역검사를
실행했다. OFF는 동일 생산 코드의 통과 증거를 재사용한다.

검증 프로젝트는 `C:/Users/woduq/AppData/Local/combat_capture_budget_20260911/project`다.
소스 디렉터리는 격리 트리로 연결하고 project.godot 해시를 대조했다. C 드라이브에
전용 import cache 78개, 107,219,219 bytes를 준비했다. 원본/.import/cache 해시를
확인했으며 본 트리 cache를 수정하거나 공유 쓰기하지 않았다. 초기 누락 리소스 때문에
실패한 실행은 최종 통과와 구분한다. 모든 래퍼는 BelowNormal 우선순위를 확인/복구했다.

추가 실행한 기존 `match_score_event_controller_smoke.gd`는 affinity callback 기대값이
현재 생산 코드와 달라 빈 배열 접근 후 timeout으로 실패했다. 기준 커밋의 controller,
flow controller, test를 외부 검증 프로젝트에 복사해 같은 affinity_calls=0을 재현했다.
이 대조에서는 빈 배열 접근만 종료/출력 guard로 바꾸어 실제 exit 1을 얻었다
(`score_labels_baseline_guarded.log`). 해당 기존 테스트/affinity 동작은 후보에서 수정하지 않았다.

## 성능 판정의 한계와 남은 일

최종 기능 씰의 첫 3득점 일반 대기 구간 부수 계측에서 `process.frame.combat_capture`
호출 최대는 OFF 2.088ms, ON 2.051ms였다. 점수당 10~12회 호출,
합산 CPU 13.328~18.440ms로 분산되었다. 초기 기능 실행에서는 12~14회,
18.688~22.946ms도 관측되어 실행 간 편차가 있다.
2ms는 협력적 검사 예산이며 개별 native 호출/OS 스케줄링을 강제 선점하는 제한은 아니다.
총 CPU 비용 감소를 주장하지 않는다.

초기 계측 진단에는 단일 deferred 호출 13~16ms와 admission 7.5~8.5ms가 관측되었지만
리소스 오류가 섞여 있으므로 확정 전후 성능 비교에 사용하지 않는다. OFF/ON 기능 씰을
동일 조건의 성능 대조 레그로 취급하지도 않는다.

**실로드아웃 실판 득점 창 더블링 54% → 30% 이하, 득점 프레임 shell.delta max <27.8ms,
어느 실판 프레임도 캡처로 +8ms를 넘지 않는다는 최종 판정은 미검증이다.**
run7 득점 창의 캐릭터는 viper로 확인했다. 관제탑에 레인 인수 시점과 run7의 실로드아웃
저장본/재현 경로를 요청했고 측정 레인을 임의로 점유하지 않았다.
S5 이전부터의 무라벨 약 8ms 위치도 새 라벨을 넣은 같은 조건 실판 로그로 확정해야 한다.
현재는 하이라이트 캡처 요청을 포함한 의심 경로를 분리 계측할 준비가 된 상태다.

## 변경 경로 (12)

1. `godot/scripts/core/match_score_event_controller.gd`
2. `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd`
3. `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
4. `godot/scripts/tower_ascent/tower_combat_checkpoint_gate.gd`
5. `godot/scripts/tower_ascent/tower_combat_capture_budget.gd` (신규)
6. `godot/tests/support/tower_combat_capture_queue_fixture.gd`
7. `godot/tests/support/tower_combat_checkpoint_fixture.gd`
8. `godot/tests/support/tower_combat_wait_fixture.gd`
9. `godot/tests/tower_combat_capture_budget_smoke.gd` (신규)
10. `godot/tests/combat_capture_score_labels_smoke.gd` (신규)
11. `godot/tests/support/tower_combat_save_input_fixture.gd` (아이템 자신의 정지 시각으로 단언)
12. 이 보고서.
