# 지시문 S8 — `tower_ascent_flow_owner_refactor_smoke` 구조 씰 수리 (Codex)

발행: 관제탑 2026-09-11. **관제탑이 자기 착지로 깨뜨린 씰이다.** 기준은 발행 시점 최신 HEAD.

선행: [S5 §2 판정 §3](tower_run_autosave_s5_input_review_verdict.md).

---

## 0. 무엇이 깨졌나

`tower_ascent_flow_owner_refactor_smoke` 가 본 트리 HEAD 에서 **38건 RED** 다. 관제탑이 깨끗한 트리에서 직접 재현했다.

**생산 동작 결함이 아니다.** 파일 조직에 대한 구조 계약이며 게임은 정상 동작한다. 그래도 씰이 빨간 채로 두지 않는다.

| 실패 | 수 | 원인 커밋 |
|---|---|---|
| `<Type> must remain an eager flow-state field` (36) + `the sealed shared flow dependency list must remain exact ...` (1) | 37 | **`21cdf29d2`(S3 착지)** |
| `flow runtime coordinator must stay facade-sized` | 1 | **`23dbaac5d`(S4 착지)** |

### 0.1 기전 — 정확히 짚는다

**37건:** 씰 `_verify_eager_runtime_contract` 는 `state_source.find("\nfunc ")` 로 첫 함수 위치를 잡고, eager 필드의 `<Type>.new(` 가 **그보다 앞**에 있어야 통과시킨다.

S3 가 `tower_ascent_flow_state.gd` **맨 위**에 이렇게 넣었다.

```
4:   var _run_save_trigger: RefCounted = RunSaveTrigger.new()
7:   func _run_save_action(action: Callable, source: Node = null) -> Variant:
11:  func _request_run_autosave(changed: bool, result: Dictionary, source: Node = null) -> void:
```

그래서 `first_function_offset` 이 7행이 되고, **188행부터의 eager 필드 36개가 전부 그 뒤로 밀렸다.** 추가로 `_run_save_trigger` 의 `.new()` 하나가 `sealed_constructor_count` 를 늘려 목록 계수 단언도 깨진다.

**1건:** `tower_ascent_flow_runtime.gd` 가 S4 에서 **548 → 578** 줄이 됐다. 상한은 `MAX_RUNTIME_COORDINATOR_LINES := 550`. **직전이 548 이었다.** 실측에 딱 붙은 상한이 다음 착지에서 조용히 터진 전형이다.

## 규율

- 격리 브랜치 `codex/flow-owner-refactor-seal-repair-20260911`. **본 트리 편집·통합·푸시 금지.** 반송이어도 브랜치에는 커밋하라.
- 레인 가드 준수. 커밋 직전 `D:/tmp/stutter_audit_0902/LANE_BUSY.flag` 확인. 커밋 메시지는 파일로 `-F <경로>`.
- **자동저장 배치들(S5·S6·S7)의 브랜치를 기준으로 삼지 마라.** 본 트리 HEAD 에서 갈라져라.

---

## 1. 범위

**만드는 것:** 위 38건의 해소와 재발 방지.

**만들지 않는 것.** 하나라도 손대면 반송이다.

- 자동저장 기능 변경. **S3 가 만든 저장 트리거의 동작을 바꾸지 마라.** 위치만 다룬다.
- 전투 체크포인트(S5)·런 종료 폐기(S6)·재개 진입(S7)의 배선.
- `export_snapshot()` 의 `stable_boundary` 목록.
- Stage 8 registry 등록.

## 2. ★37건 — 위치를 옮길지 계약을 고칠지 정하고 근거를 대라

**관제탑이 지정하지 않는다.** 다만 고른 쪽의 근거를 적어라.

- **A. 소스를 옮긴다.** S3 의 필드와 헬퍼 둘을 eager 필드 블록 **뒤**로 옮긴다. 씰의 원래 의도(eager 의존이 함수보다 앞에 선언된다)를 지킨다. **동작이 바뀌지 않음을 씰로 보여라.**
- **B. 계약을 고친다.** "첫 `\nfunc ` 보다 앞"이라는 판정이 조직 규칙의 올바른 표현인지 재검토한다. 이 경우 **왜 그 판정이 부정확한지**와 새 판정이 무엇을 여전히 막는지를 적어라.

**A 를 고르면 `.new()` 계수 문제도 함께 정리하라.** `_run_save_trigger` 가 eager 목록에 들어가야 하는지, 아니면 계수에서 제외되는 범주인지 판정하라.

**어느 쪽이든 씰을 느슨하게 풀어 통과시키는 것은 금지다.** 계수 단언을 지우거나 목록을 비우는 식의 해소는 반려한다.

## 3. ★1건 — 상한은 재측정하고 근거를 붙여라

`tower_ascent_flow_runtime.gd` 가 578 줄, 상한 550 이다.

**둘 중 하나를 고르고 근거를 대라.**

- **A. 파일을 줄인다.** S4 가 더한 재개 활성화 코드를 적절한 소유자로 옮긴다. facade 유지가 이 씰의 의도다.
- **B. 상한을 올린다.** **관제탑은 이것을 권하지 않는다.** 고른다면 왜 578 이 facade 로서 정당한지, 새 상한을 어떻게 정했는지 적어라. **"현재 값에 맞춘다"는 근거가 아니다.**

**★어느 쪽이든 95% 경고를 붙여라.** 548/550 이었기 때문에 다음 착지가 조용히 터졌다. 상한의 95% 를 넘으면 경고를 내는 장치를 씰에 넣어라. 같은 사고가 세 번째로 나면 안 된다.

## 4. ★CI·pre-push 등재를 판정하라

**이 씰은 CI·pre-push 목록에 없다.** 관제탑이 확인했다. 나이틀리 전체 스위트에만 있고, 그래서 S3·S4 두 착지를 통과했다.

- 등재할지 판정하고 근거를 적어라. 실행 시간과 안정성을 함께 보고하라.
- 등재한다면 CI 와 pre-push 를 **락스텝**으로 맞춰라.
- **등재하지 않기로 한다면**, 자동저장 계열처럼 flow 소유자를 건드리는 배치가 이 씰을 놓치지 않을 다른 방법을 제시하라.

## 5. 씰

공허 GREEN 금지. 단언 수·실패 배열·실제 종료 코드.

| 씰 | 양성 | 역레그 |
|---|---|---|
| 구조 씰 GREEN | `tower_ascent_flow_owner_refactor_smoke` 가 wrapper exit 0 | — |
| eager 계약 | 선택한 판정이 실제로 eager 위반을 잡는다 | 필드 하나를 함수 뒤로 옮기면 RED |
| 계수 계약 | 목록 계수 단언이 여전히 실효 | 생성자를 하나 더하면 RED |
| **95% 경고** | 상한의 95% 를 넘으면 경고가 나온다 | 경고를 빼면 그 상태가 조용히 통과해 RED |
| 저장 트리거 불변 | S3 의 저장 지점 동작이 그대로 | 트리거 동작이 바뀌면 RED |

**자동저장 형제 씰을 함께 돌려라.** S0a·S1·S2·S3·S5·S6·S7 계열. `flow_state.gd` 를 옮기면 그쪽이 깨질 수 있다.

## 6. 표준 게이트

focused 스모크(래퍼 exit·terminal 줄), 헤드리스 로드, 접촉 경로 warning scan(`-Paths` 는 **`res://` 형태**), `git diff --check`, CI/pre-push 등재·락스텝.

## 7. ★생산 전제를 나열하라

신규·수정 씰이 생산 상태에 대해 고정하는 전제를 전부 나열하라. **특히 새 상한값을 쓴다면 그 값과 도출 근거를 명시하라.** 관제탑이 착지 시점 HEAD 에서 재검사한다.

## 8. 보고

1. §2 선택(A/B)과 근거. 옮겼다면 옮긴 위치와 동작 불변 근거.
2. `.new()` 계수 판정.
3. §3 선택(A/B)과 근거. 최종 줄 수와 상한.
4. **95% 경고의 형태.**
5. §4 CI·pre-push 등재 판정과 근거.
6. 씰 표(양성·역레그 실제 줄).
7. 자동저장 형제 씰 결과.
8. §7 생산 전제 목록.
9. 선재 RED 분리. **본 트리 Ponk 단언은 미커밋 `stage4_map_state.gd` 발 선재다.**
10. 브랜치 tip 과 접촉 경로 전체.
11. **범위 밖으로 판단해 하지 않은 것.**
