# S8 후보 검수 판정 — 수용. 착지 가능 (관제탑)

작성: 관제탑 2026-09-11. 대상 브랜치 `codex/flow-owner-refactor-seal-repair-20260911`, tip **`d5e2869a3`**. 기준 `40b4930de`.

선행: [S8 지시문](tower_ascent_flow_owner_refactor_seal_repair_codex_directive.md), [S5 §2 판정 §3](tower_run_autosave_s5_input_review_verdict.md), [후보 보고서](tower_ascent_flow_owner_refactor_seal_repair_codex_report.md).

## 판정 요약

**수용. 반송 없음.** 지시문의 네 요구를 전부 이행했고 **씰이 느슨해지지 않고 오히려 조여졌다.** 관제탑이 코드와 정적 계수로 확인했다.

---

## 1. §2 eager 계약 — 소스를 옮겼다(A)

`tower_ascent_flow_state.gd` 에서 S3 가 맨 위에 넣었던 `_run_save_trigger` 필드와 헬퍼 둘을 **eager 필드 블록 뒤**로 옮겼다.

```
후보 flow_state: 마지막 eager 필드 293행 · 첫 func 296행
```

**씰의 원래 의도(eager 의존은 함수보다 앞에 선언된다)를 지켰다.** 계약을 고쳐 통과시킨 것이 아니다.

### 1.1 ★계수 계약이 더 엄격해졌다

| 항목 | 이전 | 후보 |
|---|---|---|
| 생성자 계수 | `count(".new()")` + 렌더러만 특례 | **`count(".new(")`** |
| `RunSaveTrigger` | 목록 밖(계수만 늘림) | **`EAGER_DEPENDENCY_TYPES` 에 등재** |
| 이벤트 노드 팩토리 | 특례로 흘림 | **`FACTORY_DEPENDENCY_TYPES` 신설 + 단일 팩토리 안에 있는지 검사** |

**인자 있는 생성자로 철자를 바꿔 계수를 빠져나가던 구멍이 닫혔다.**

관제탑이 실물 계수를 대조했다.

```
EAGER 37 + PREWARM 2 + FACTORY 1 = 40
flow_state 의 실제 ".new(" 개수 = 40
```

**정확히 일치한다.** 공허한 단언이 아니다.

## 2. §3 파일 크기 — 줄였다(A). 상한은 그대로 550

```
tower_ascent_flow_runtime.gd  578 → 511줄
```

**상한을 올리지 않았다.** 관제탑이 권한 쪽이다.

`prewarm_resume_render_step` 과 `get_resume_prepare_failure` 두 함수를 `tower_ascent_flow_snapshot_progress.gd` 로 옮겼다(+28줄). **줄 세기용 이동이 아니라 소유자 이동이다.** 재개 준비는 스냅샷 진행의 소관이다.

상속 사슬에서 runtime(3번)이 snapshot_progress(5번)의 **자손**이므로, 옮긴 함수는 flow owner 에서 그대로 보인다.

## 3. ★§3 95% 경고 — 이 배치의 백미

`_runtime_size_is_valid()` 가 **상한의 95% 를 넘으면 경고를 낸다.**

`_verify_warning_boundaries` 가 경계를 네 지점에서 못 박는다.

| 입력 | 기대 |
|---|---|
| 95% 정확히(522) | 통과, **경고 없음** |
| 95% + 1줄(523) | 통과, **경고 1건** |
| 상한 정확히(550) | 통과, 경고 유지 |
| 상한 + 1(551) | **RED**, 경고 유지 |

### 3.1 ★실제 엔진 경고를 자식 프로세스로 확인한다

`_verify_warning_emission` 이 **새 헤드리스 자식**을 띄워 `--s8-warning-probe` 로 생산 `push_warning` 분기를 태우고, 부모가 그 출력에서 `WARNING: S8_RUNTIME_SIZE_WARNING lines=523 cap=550` 을 찾는다.

후보 주석이 이유를 적었다.

> A test-only sink cannot prove that deleting the production warning would be detected.

**관측 가능성 축을 정확히 짚었다.** 시험용 sink 만 썼다면 생산 경고를 지워도 씰이 통과한다. `reference_vacuous_green_three_axes` 의 세 번째 축이다.

**548/550 으로 터진 사고가 두 번 있었다.** 이제 523줄에서 미리 운다.

## 4. §2 동작 불변 — 씰로 보였다

`_verify_save_trigger_forwarding` 이 `TriggerProbe` 를 끼워 옮긴 헬퍼 둘의 전달을 검사한다.

- `_run_save_action` 의 반환값 보존, `(flow, callable, source)` 전달 일치
- `_request_run_autosave` 의 `(flow, changed, result, source)` 전달 일치
- `source` 가 `Node` 일 때와 `null` 일 때 양쪽
- **동기 실행 · 정확히 1회 전달**(actions=2, calls=10)
- 프로브 교체 전 **실제 S3 트리거가 eager 로 존재**함을 먼저 확인

**"옮겼는데 동작이 같다"를 문장이 아니라 값으로 보였다.**

## 5. §4 CI·pre-push 등재

```
.github/workflows/godot-ci.yml    +1
godot/tools/run_pre_push_checks.ps1  +1
```

`res://tests/tower_ascent_flow_owner_refactor_smoke.gd` 를 양쪽에 등재했다. **나이틀리에만 있어서 관제탑의 착지 두 건을 통과한 문제가 해소됐다.**

`_checks` 카운터를 넣어 단언 수를 출력하므로 공허 GREEN 판별도 가능해졌다.

---

## 6. 착지 절차

접촉 **9경로**. 관제탑이 대조했다.

| 항목 | 결과 |
|---|---|
| 기준 blob vs 본 트리 HEAD | **8/8 SAME.** 3커밋 드리프트가 이 경로들을 건드리지 않았다 |
| 본 트리 더티 | 문서 2건뿐(다국어 세션 WIP) |
| 3-way 필요 | **커밋에는 불필요.** 작업본 문서 2건만 절 덧붙이기 |
| 제외 대상 | `E:/tmp/flow_seal_s8_*` 작업 산물은 후보 커밋에 없다 |

**검수는 8축으로 한다.** 경로 집합 · 제외 대상 부재 · 형제 항목 계수 · blob SHA 대조 · 전제 재검사 · 생산 진입점 관통 · 형제 씰 전제 파손 · 의존 폐포 HEAD 검사.

## 7. 착지 후 반드시 확인할 것

**이 배치는 씰 자체를 고쳤다.** 그러므로 착지 뒤 관제탑이 직접 돌려 GREEN 을 확인해야 한다. 후보 트리의 결과를 그대로 받지 않는다.

- `tower_ascent_flow_owner_refactor_smoke` 가 본 트리에서 exit 0 인지
- **자동저장 형제 씰**(S0a·S1·S2·S3·S5·S6·S7)이 `flow_state` 재배치로 깨지지 않았는지
- 헤드리스 로드와 접촉 경로 warning scan

## 8. 남은 상태

- 후보가 보고한 선재 하네스 실패 2건은 S8 범위 밖이다. 착지 시점에 재확인한다.
- 자동저장 형제 씰 3종(store·async·fanout)은 **실플레이 중이면 여전히 판정 불가**다. 게임이 닫힌 뒤 돌린다.
