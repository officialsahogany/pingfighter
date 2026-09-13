# S11 R1 — 정산 진입의 유한 durable 대기

관제탑 `tower_run_autosave_s11_review_verdict.md` §3만 수정했다.
**판정: 진입 즉시 kill GREEN, 초과 폴백 GREEN, review_pending.**
기준은 같은 브랜치의 `8296e87bd9973f97e45e159b577756199685c875`이며,
`E:/codex_tmp/bosspong_autosave_s6_9c44dfecf`를 계속 사용했다.
새 격리 트리 생성, 본 트리 편집·통합·푸시는 하지 않았다.

## 동작과 예산

`begin_run_settlement`는 기록 확정 후 기존 serial delete를 요청하고,
`await process_frame`으로 durable 완료 또는 **300ms**까지 기다린다.
예산 시계는 함수 진입에서 시작하여 기록·모델·숨겨진 렌더러 준비 비용도
포함한다. 작은 tombstone을 런당 한 번 쓰는 경계이며, 관제탑이 제시한
0.65초 정산 진입 애니메이션보다 짧은 300ms를 그대로 채택했다.

대기 중에는 모달/물리 정지를 소유하고 입력·선택적 업데이트·정산 draw를
막는다. 숨긴 상태에서 준비한 렌더러는 대기가 끝난 뒤 공개되며,
진입 애니메이션은 대기 중 진행하지 않는다. 메인 스레드 sleep은 없다.
프레임을 양보하므로 300ms를 넘긴 첫 프레임에서 타임아웃을 판정한다.
씰의 350ms 상한은 이 스케줄링 허용치이며 추가 대기 예산이 아니다.

예산 초과 시 `TOWER_SETTLEMENT_DISCARD_SLOW budget_msec=300 elapsed_msec=…`
를 남기고 정산을 연다. 확인은 진행 중인 같은 receipt를 기다리며,
실패 시 기존 S6 재시도를 유지한다. 이 예외 구간에서 kill하면 직전 저장이
남을 수 있다. 이를 성공으로 감추거나 무조건적인 no-undo 보장으로 주장하지 않는다.

패배·표준 엔딩·descend·진엔딩 facade의 동기 반환은 종전처럼 처리 인수 여부다.
`_request_run_settlement`가 그 계약을 유지하며 실제 `begin_run_settlement`
코루틴을 시작한다. 따라서 scoreboard와 restore를 비동기 API로 확장하지 않았다.
직접 진입 완료가 필요한 호출자는 `await begin_run_settlement(...)`를 사용한다.
reset/새 런/해제된 씬은 캡처한 waiter 및 run ID와 대조하여 늦은 표시를 거절한다.

## 검증

최종 래퍼/자식 exit, 단언 수, 진입 시간은
[R1 결과](qa_evidence/autosave_s11_20260914/r1_results.json)에 기록한다.
원시 로그와 kill marker는 [R1 로그](qa_evidence/autosave_s11_20260914/r1_logs.zip),
파일 해시는 [R1 manifest](qa_evidence/autosave_s11_20260914/r1_manifest.json)에 보존한다.

| 재실행 범위 | 결과 |
|---|---|
| S11 네 결과 + timeout kill + 계약, OFF/ON | 래퍼 각 0, supervisor 각 51 단언/0 실패, 계약 각 30/0 |
| 일반 진입 8회 | 120.346–179.661ms, 새 reader 8회 모두 저장/이어하기 없음 |
| 1,200ms worker의 timeout kill/확인, OFF/ON | 306.147–320.751ms에 공개; 초과 kill 2회 저장 있음, 확인은 durable 후 1회 종료 |
| S6, OFF/ON | 래퍼 각 0, writer 257/0, reader 49/0, supervisor 9/0 |
| S3 endings / ending_choices, OFF/ON | 래퍼 4회 0, 각각 138/0 및 90/0 |
| no_budget / blocking / no_wait 반증 | 래퍼 3회 의도한 1; 각각 저장 부활 / 842.609ms·프레임 비양보 / 확인 조기 종료 검출 |
| Vulkan 네 결과 | 래퍼 4회 0, 각 supervisor 10/0, reader 14/0, 2020×1246 PNG 8장 |
| 접촉 warning / headless load / diff check | 7/7 무경고, 래퍼 0 / graceful 0 / 0 |

일반 writer의 forced kill exit는 `-1, killed=true`이며 graceful quit 성공으로
계산하지 않았다. 자식 reader와 바깥 래퍼의 실제 0 및 terminal을 함께 확인했다.

- 즉시 kill: 네 결과 × Ember OFF/ON. 테스트 probe는 실제 생산
  `begin_run_settlement`의 `await super` 반환을 기록한다. fixture는 그 반환
  이후 다음 프레임에 PID marker를 쓰고, supervisor가 해당 소유 PID를 강제
  종료한다. 별도의 durable/확인/drain 대기는 없다. 새 reader는 실제 디스크와
  생산 메뉴의 저장 없음·이어하기 없음을 단언한다.
- 초과 폴백: 1,200ms worker를 주입한다. 300ms 후 정산 공개, pending 문구,
  확인 대기 및 durable 후 1회 종료를 검증한다. 별도 forced-kill/fresh-reader
  쌍에서는 이전 저장과 이어하기가 남는 것을 **명시적으로 기대**한다.
- 반증: `no_budget`는 진입 대기만 생략한다. `blocking`은 테스트 전용 메인
  스레드 800ms sleep, `no_wait`는 확인의 receipt join을 생략한다.
  각 래퍼의 실제 exit 1과 실패 단언을 확인했다. production에는 반증 스위치가 없다.
- 접촉 호환: 공용 S6 fixture의 `_open`을 await하도록 갱신하고 reset/씬 해제
  지연을 예산보다 길게 바꿨다. S6와 S3 `endings`/`ending_choices`만 OFF/ON으로
  재실행했다. 동기 facade·중복 호출·확인·재시도·씬 해제 경로를 확인했다.
- 실창: 2020×1246 Vulkan에서 defeat OFF, standard_clear ON, true_ending OFF,
  standard_descend ON의 정산과 새 프로세스 메뉴를 캡처했다. 테스트 canvas도
  생산 `Flow.draw`를 거치며 제목·층수·확인 및 새 여정 문구를 확인했다.
- 접촉 `.gd` warning scan, headless load, `git diff --check`를 통과했다.

실행은 이전 제출의 전용 검증 프로젝트와 해시를 확인한 캐시를 재사용한다.
래퍼의 `-AllowDuringPlay` 보호를 유지하고 호출자 BelowNormal을 검증한 뒤
`finally`에서 원래 우선순위를 복원한다. Godot 로그는 PID/시각별 고유 경로다.
실창 캡처는 생산 Flow/renderer와 메뉴를 사용하는 QA fixture이며 전체 실플레이
완주나 새 성능 실험을 대신하지 않는다.

## 재사용한 판정과 범위

재개 차단·legacy 메뉴 폐기·codec/store/coordinator·CI 등록은 수정하지 않았다.
관제탑이 확인한 나머지 항목은 [최초 제출 보고](tower_run_autosave_s11_implementation_report.md)의
`8296e87bd` 증거를 인용한다. S0a–S10 전체/전체 warning/nightly는 재실행하지 않았다.
기존 S3 전체의 rest/campfire/banana baseline RED를 이번 수정의 GREEN으로 바꾸어
보고하지 않는다. 제출 상태는 같은 브랜치의 **review_pending**이다.
