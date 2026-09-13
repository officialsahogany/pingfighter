# S10 후보 검수 판정 — 조건부 수용. 종료 시 정상 대기열 1건 보존 뒤 착지 (관제탑)

작성: 관제탑 2026-09-13. 대상 브랜치 `codex/autosave-s10-checkpoint-degrade-20260913`, tip **`c40e5b578`**. 기준 `1311a018e`.

선행: [S10 지시문](tower_run_autosave_s10_checkpoint_graceful_degrade_codex_directive.md), [후보 보고서](tower_run_autosave_s10_checkpoint_degrade_codex_report.md).

## 판정 요약

**세 요구(건너뛰기·종결·계측)를 이행했고 관제탑이 코드로 확인했다.** 후보가 지시문의 가설 하나를 정확히 반증했고, 스테이지 2 의 진짜 원인을 짚었다.

**착지는 한 가지를 고친 뒤다.** 종료 시 **정상 대기 요청까지 버리는** 동작이 들어갔다. 그것은 S2 의 "정상 종료는 손실 0" 계약을 깨며, **관제탑 지시문의 문구가 원인**이다. §3 참조.

---

## 1. 요구 1 — 건너뛰기 (수용)

`tower_combat_checkpoint_gate.gd`:

- `accepted_score` 가 **capture 전에** `Owners.schema` + `Owners.resolve` 로 manifest 만 조회한다. 소유자를 만들지도 데이터를 잡지도 않는다. 하나라도 없으면 `_skip_checkpoint()` → `return true`.
- `_skip_checkpoint` 는 **한 번만** `TOWER_COMBAT_CHECKPOINT_SKIPPED reason=… stage=… variant=…` 를 찍고 상태를 idle 로 내린다.
- `filter_result` 가 `_checkpoint_skipped` 면 `_release_skipped_result` 로 **즉시** 통과. 대기 0, 실패창 0.
- encounter 미해결·**stage 불일치**·base 부재·`invalid_handoff`·receipt `rejected` 전부 스킵 경로로 합류.

**결함 A 가 플레이 가능해진다.** 스테이지 2 에서 체크포인트 없이 득점이 흐른다.

## 2. 요구 2 — 결정적 거부 종결 (수용)

`tower_ascent_run_save_coordinator.gd`:

- `_is_validation_rejection`: 이유가 `validate_` 로 시작하면 receipt `rejected`(terminal). **재큐 없음.** IO 실패·협조 취소는 여전히 retry.
- `_retry_after_msec` 제거. `poll()` 이 closing 중엔 재큐·2차 작업을 하지 않는다.
- `advance_shutdown` 은 `_thread == null` 이면 즉시 true.

**결함 B 의 4초 예산 소진이 사라진다.** 계측에서 저장 drain **0.072 / 0.085 ms**.

## 3. ★반려 1건 — 종료 시 정상 대기열을 버린다

```gdscript
# begin_shutdown
_start_pending()
if not _pending.is_empty():
    _update_receipt(int(_pending.id), "cancelled", "shutdown_not_writing")
    _pending = {}
```

워커 슬롯이 **이미 쓰는 중**이면 `_start_pending()` 이 no-op 이고, 그 뒤의 `_pending` 은 **무조건 취소**된다. 보고서 §3 도 그렇게 적었다.

> 이미 실행 중인 worker 뒤의 대기열도 종료 중 두 번째 작업으로 실행하지 않는다.

### 3.1 왜 문제인가

워커가 gen N(전투 체크포인트, 113~755ms)을 쓰는 중에 플레이어가 종료를 누르고, 그 사이 **정상 경계 N+1**(예: 승리 직후 지도 도착)이 대기열에 들어와 있으면 **N+1 이 버려진다.** 다음 재개는 N, 즉 **이미 이긴 전투 안으로** 돌아간다.

S2 가 세운 계약이 "정상 종료는 손실 0, 강제 종료만 마지막 커밋까지"였다. 이 변경은 정상 종료를 강제 종료와 같게 만든다. 창은 좁지만(워커 점유 중 + 대기열 존재 + 그 순간 종료) 계약 위반이다.

### 3.2 ★관제탑 자체 정정 — 내 문구가 만들었다

지시문 §4 에 관제탑이 이렇게 썼다.

> 드레인이 기다리는 것은 **실제로 디스크에 쓰는 중인 워커 하나**뿐이다.

재시도 폭주를 끊으려 한 문장인데, **정상 대기 요청까지 함께 잘랐다.** 후보는 문구를 그대로 이행했다. 반려 사유는 후보의 판단이 아니라 관제탑의 과단순화다.

### 3.3 요구

종료 drain 의 규칙을 이렇게 바꿔라.

1. 진행 중인 워커를 예산 안에서 기다린다(현행).
2. 워커가 끝나면 **대기열에 정상 요청이 있으면 한 번 더 시작**한다. 예산 안에서.
3. **정상**의 정의: 아직 시도되지 않았거나 IO 로만 실패한 요청. **`rejected`(검증 거부)·불완전 capture 는 정상이 아니며 버린다.**
4. 실패한 요청을 재큐하지 않는다(현행).

**씰 한 쌍을 추가하라.**

| 씰 | 양성 | 역레그 |
|---|---|---|
| 정상 대기열 보존 | 워커 점유 중 정상 경계 요청이 대기 → 종료 → **디스크에 N+1 이 남는다** | 취소로 되돌리면 N 만 남아 RED |
| 종결 대기열 폐기 | 워커 점유 중 `rejected` 요청이 대기 → 종료 → 즉시 끝나고 N 만 남는다 | 종결도 쓰려 하면 예산 소모가 검출돼 RED |

## 4. 요구 3 — 종료 계측 (수용, 한계 명시)

`ApplicationQuitCoordinator` 에 단계별 monotonic µs + epoch wall 을 찍는 `APPLICATION_QUIT_TIMING` 을 넣었다. **동작 변경 없음.** `run_tower_checkpoint_shutdown_qa.ps1` 이 엔진 exe 를 직접 띄워 `Process.ExitTime` 을 읽는다.

| 구간 | OFF | ON |
|---|---:|---:|
| 씬 teardown | 98 ms | 152 ms |
| audio quiet | 305 ms | 307 ms |
| **save drain** | **0.072 ms** | **0.085 ms** |
| `tree.quit` → 프로세스 종료 | 622 ms | 715 ms |
| **합계** | **1,059 ms** | **1,207 ms** |

**후보가 정직하게 적었다.** 이 표본은 짧은 재현 세션이며 원본 15초를 소급 측정한 것이 아니다. 나머지 약 11초는 **귀속 미검증**. `CONTENTION=UNVERIFIED`. 관제탑도 그렇게 받는다.

**긴 실플레이 뒤 teardown 은 별개 소유자 후속이다.** 원본 `10.50.46` 로그의 `remove_child` 오류 계열과 `ObjectDB instances leaked` 가 그 단서다.

## 5. ★요구 4 — 후보가 관제탑 가설을 반증했다

지시문은 `loading:smasher:7:dalji` 를 **산적 레인**으로 짚었다. **틀렸다.**

- 현재 catalog 의 `ENCOUNTERS.sanjeok` 는 **stage 1, variant podo, boss_ember 3** 이다. stage 7 이 아니다.
- 실제 거부 조건은 `Checkpoint.validate` 의 **`encounter.stage != owners.stage`** 다. 후보가 유효 checkpoint 의 encounter stage 만 바꿔 정확히 재현했다.
- 원본에서 거부된 스냅샷은 디스크에 없어 **당시 어떤 값이 어긋났는지는 복원 불가**다. 후보가 그렇게 적었다.

산적 이벤트 COMBAT 은 S4 소유로 남기고 `event_combat_checkpoint_out_of_scope` 스킵 1회로 통과시킨다. 옳다.

## 6. 스테이지 2 원인 — 정확히 짚었다

`stage2_pillar_background.gd` 가 **내부에서** `boss_rage_state` 를 직접 만들고, catalog 의 `stage2_boss_rage_state` 는 **별도 lazy 등록**이라 일반 스테이지 2 생성으로는 그 cached key 가 생기지 않는다. **manifest 가 존재하지 않는 key 를 요구했던 것**이다.

후보가 더미 인스턴스를 만들지 않은 판단이 옳다. 실제 rage 와 다른 객체를 저장하면 복원이 거짓이 된다. **소유자 통보 대상: Stage 2 background/rage 초기화와 registry 연결.**

## 7. 착지 절차 (§3 해소 후)

접촉 14경로. 기준 `1311a018e` 가 본 트리 브랜치 위에 있다(관제탑 확인).

재제출 tip 을 받으면 blob 대조·3-way 시험·8축으로 검수한다. 공유 경로(CI·pre-push·문서 2)는 S8·S9 와 겹칠 수 있으니 착지 시점에 다시 잰다.

## 8. 재제출 요구 정리

**§3 하나다.** 나머지는 관제탑이 코드로 확인했으니 다시 하지 않아도 된다.

§3 수정 뒤 접촉 씰과 종료 계측만 재실행하고, 무관한 레그의 이전 PASS 는 인용해도 된다.

---

## 9. §3 재제출 `6b097b0e0` — 수용. 착지는 리베이스 뒤

### 9.1 §3 수정 확인

`_shutdown_pending_id` 를 종료 진입 시점에 **한 번 얼려** 두고, 워커가 끝나면 예산 안에서 `_start_shutdown_pending()` 으로 **딱 한 번** 시작한다. 허용량은 실행 전에 소비되므로 drain 중 실패가 그것을 다시 채우지 못한다. `_shutdown_pending_is_normal()` 은 `queued` 이거나 **IO 계열 오류로만** 실패한 `retrying` 만 정상으로 본다(허용 오류 목록 명시). `rejected`·terminal·그 외는 버린다.

**관제탑이 요구한 규칙 그대로다.** S2 의 "정상 종료는 손실 0" 이 복원됐다.

### 9.2 ★착지 차단 — 기준 이후 게이트가 세 번 바뀌었다

본 트리 HEAD `d3a6ea523`, 후보 기준 `1311a018e`, **드리프트 20커밋.** 그중 셋이 `tower_combat_checkpoint_gate.gd` 를 건드렸다.

```
741f4c4a7  F5 디버그 오버라이드 시점 미저장 자연 경계 정리 (_retire_boundary)
472743534  F5 디버그 전투를 실 슬롯 체크포인트에서 분리 (_debug_combat_override)
57ad36b9f  MF-C 빠나몽 게스트 동행 — 저장 v12
```

관제탑이 시험 3-way 를 돌렸다. **게이트에 충돌 3구역.** 나머지 5경로는 CLEAN.

| 구역 | 양쪽 |
|---|---|
| 필드 선언 | `_debug_combat_override` vs `_checkpoint_skipped` |
| `begin_entry` 리셋 + `_retire_boundary()` 신설 | `_debug_combat_override = false` vs `_checkpoint_skipped = false` |
| `accepted_score` 조기 반환 | 오버라이드면 `_released=false; return false` vs 스킵이면 `_released=false; _held_result=0; return true` |

**구조는 단순하나 의미가 얽힌다.** 두 조기 반환의 **순서**, 그리고 `_retire_boundary()` 와 `_skip_checkpoint()` 가 모두 `_cancel_capture()` 를 부르는 것의 합류는 게이트 소유자의 판단이다. **관제탑이 손으로 합치지 않는다.**

**저장 v12** 도 있다. S10 의 픽스처·씰이 v11 을 전제하면 재검증 대상이다.

### 9.3 요구

같은 격리 브랜치에서 **현재 본 트리 HEAD 위로 리베이스**하고, 게이트 충돌 3구역을 F5 오버라이드의 의미를 살려 해소한 뒤, 저장 v12 와 F5 경로를 포함해 씰 전량을 재실행하라. 그 tip 을 받으면 관제탑이 8축으로 검수해 착지한다.

### 9.4 착지 시 주의 (관제탑 메모)

본 트리에서 `.github/workflows/godot-ci.yml`·`docs/godot_module_ownership_ledger.md`·`godot/tools/run_pre_push_checks.ps1` 가 **`MM`(스테이지+미스테이지)** 상태다. 다른 세션이 그 경로들을 스테이징해 두었다. 착지 후 본 인덱스 갱신에서 **그 세 경로는 건드리지 않는다.** 그 세션이 커밋하면 착지분을 되돌릴 수 있으므로 통보 대상이다.

---

## 10. 착지 검증 — `87b58927e` (2026-09-13)

리베이스 tip `338c357a4`(기준 `d6a0edac6` = 착지 시점 본 트리 HEAD, 드리프트 0).

### 10.1 대조

| 축 | 결과 |
|---|---|
| 경로 집합 | **17경로.** 후보와 동일 |
| **blob SHA 대조** | **17/17 동일.** 기준이 HEAD 와 같아 3-way 불필요 |
| 제외 대상 | `D:/codex_tmp/s10_evidence_*` 유출 0 |
| 게이트 충돌 해소 | `accepted_score` 에서 **F5 오버라이드가 먼저** `return false`, S10 건너뛰기가 그 뒤에서 `return true`. `debug_skip_order` 역레그가 순서 반전을 RED 로 잡는다 |
| 형제 씰 접촉 2건 | `stage_debug_picker_pending_checkpoint_smoke`: S10 의 owner 사전 조회에 맞춰 capability 조회만 실 registry 로. `tower_ascent_run_save_store_smoke`: **MF-C 저장 v12** 착지가 갱신하지 않은 전제(8~11 수용·12 거부)를 8~12 수용·7·13 거부로 수정. **MF-C 착지의 축 7 누락을 S10 이 대신 수리했다** |

### 10.2 게이트

| 게이트 | 결과 |
|---|---|
| warning scan (`res://` 8경로) | `checked 8/8` · 경고 0 |
| 헤드리스 로드 | passed · exit 0 |
| `tower_combat_checkpoint_degrade_smoke` | write 82 / read 11 / supervisor 13 · `failures=[]` |
| `tower_combat_checkpoint_smoke` (S5) | wait **208** / supervisor 16 · `failures=[]`. 이전에 흔들리던 앵커 단언 포함 통과 |
| `stage_debug_picker_pending_checkpoint_smoke` (F5) | 15 · `failures=[]` |
| `tower_ascent_run_save_store_smoke` (S1, v12) | **447** · `failures=0` |
| `tower_ascent_run_save_async_smoke` (S2)·`resume_entry_smoke` (S4) | ok. **실슬롯 불변 단언 통과 = 이번엔 실플레이가 없었다** |
| 합계 | `PASS=6 FAIL=0` · `All Godot smoke tests passed.` |

핵심 관측:

```
S10_QUEUE_NORMAL   expired=false generation=2 launches=2 durable_next=true   ← §3 의 N+1 보존
S10_QUEUE_REJECTED generation=1 extra_launches=0                             ← 종결은 추가 워커 0
S10_REJECT         state=rejected launches=1 drain_usec=7                    ← 결정적 거부 재시도 0
S10_INCOMPLETE_DRAIN elapsed_usec=10                                         ← 불완전 capture 로는 즉시 종료
```

### 10.3 본 트리 WIP 보존

더티 4파일(CI·pre-push·문서 2) 전부 3-way **CLEAN**. 착지 도중 다른 세션이 21경로를 스테이징했으나 S10 경로와 겹치지 않아 그대로 두었다.

**참고:** CI·pre-push 의 작업본은 다른 세션이 LF 로 바꿔 둔 상태다(`LF will be replaced by CRLF` 경고). 관제탑은 그 내용을 그대로 보존했고 줄끝을 고치지 않았다. `reference_msys_sed_inplace_strips_crlf` 계열이며 그 세션 소유다.

### 10.4 남은 것

- **스테이지 2 체크포인트는 여전히 없다.** 건너뛰기라 막히지 않을 뿐이다. `stage2_boss_rage_state` 의 registry 연결은 스테이지 2 소유자 몫. 통보 대상.
- **종료 나머지 11초는 미귀속.** 이제 `APPLICATION_QUIT_TIMING` 이 실플레이 로그에 남으므로, 긴 세션 뒤 종료 로그로 잡는다.
- 실플레이 확인: 스테이지 2 득점이 대기 없이 흐르는지, 종료가 빨라졌는지.
