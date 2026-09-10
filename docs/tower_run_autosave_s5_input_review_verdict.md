# S5 §2 재제출 검수 판정 — 수용. 착지 가능 (관제탑)

작성: 관제탑 2026-09-11. 대상 브랜치 `codex/autosave-s5-combat-checkpoint-20260910`, tip **`b65abc1e9`**(구현 `2c0f066d2`). 기준 `23dbaac5d`.

선행: [rev2 판정](tower_run_autosave_s5_rev2_review_verdict.md), [1차 판정](tower_run_autosave_s5_review_verdict.md), [후보 보고서](tower_run_autosave_s5_rev2_input_codex_report.md).

## 판정 요약

**수용.** rev2 판정 §2 가 요구한 네 항목을 전부 이행했고, 관제탑이 코드로 확인했다.

**착지를 막는 사유가 없다.** 후보가 보고한 남은 RED 는 **선재이며 관제탑 소유다.** §3 참조.

---

## 1. §2 이행 — 관제탑이 코드로 확인

| 요구 | 확인 |
|---|---|
| **대기 구간에서 입력을 소비하지 마라** | `waiting`/`idle` 은 `MOUSE_FILTER_IGNORE`·`FOCUS_NONE`. `_gui_input`·`_unhandled_input` 모두 `wait_state == "failed"` 에서만 소비. 대기 진입 `grab_focus()` 제거 |
| 상태별로 가른다 | `_sync()` 가 `failed` 여부로 `mouse_filter`·`focus_mode` 를 매번 다시 세운다 |
| **GRT-058 계약** | 신규 `tower_combat_save_modal_lifecycle` 이 진입에서 resume-safety 속도 캡처·스킬 쿨다운/발동창 정지·`GameplayLoopAudioCleanup.stop_all`, 이탈에서 앵커 이동 복구·resume safety 재무장 |
| **씰을 축에 맞춰라** | 정상 득점 경계에서 **실물 `BattleSceneInputController`** 를 관통해 입력이 도달함을 단언 |

### 1.1 역레그가 정확하다

```
양성 OFF/ON: S5_WAIT_INPUT stars=1 spawn_starts=1 dispatches=5
역레그 OFF/ON: S5_WAIT_INPUT stars=0 spawn_starts=0 dispatches=0
```

역레그는 자식 오버레이를 **예전의 상시 `STOP`/`FOCUS_ALL`/visible 소비 구현으로 되돌린다.** 관제탑이 지적한 바로 그 형태이며, 같은 양성 단언 셋이 무너진다. 입력 컨트롤러 직접 호출로 통과시킨 것이 아니다.

### 1.2 ★임대(lease) 도입 — 지시문보다 정밀하다

`battle_scene_skill_tooltip_driver.pause_skill_cooldowns` 에 선택적 `lease_id` 를 붙였다.

- 기존 2인자 호출은 기본 소유권 `0` 의 멱등 동작 유지.
- 저장 실패창은 `get_instance_id()` 로 **별도 소유권**을 갖는다.
- **아래 모달과 실패창 중 어느 쪽이 먼저 닫혀도 남은 소유자의 정지가 풀리지 않는다.**

GRT-058 이 경고하는 "새 진입점이 형제의 훅을 상속하지 않는다"를 **양방향**으로 막았다. 지시문은 훅을 상속하라고만 했다.

형제 모달 회귀 4종(`active_item_cooldown_modal_pause`·`battle_scene_frame_controller_modal_loop_audio`·`runtime_perk_skill_cooldown_pause`·`character_info_skill_cooldown_pause`)을 실제로 돌려 **4/4 PASS** 다.

### 1.3 물리 차단

실패창이 스코어보드 soft hold 보다 오래 살 수 있으므로 `battle_physics_gate_coordinator` 와 `battle_scene_modal_gate_controller` 양쪽에 상태를 연결했다. 실패창 자체의 대기 poll 은 `_process` 가 구동하므로 물리 차단에 묶이지 않는다. **재시도·저장 없이 계속이 상태를 바꾸면 차단이 풀린다.**

---

## 2. 착지 절차

접촉 **29경로**. 관제탑이 착지 **전에** 시험 3-way 를 돌렸다.

| 경로 | 기준 vs HEAD | 시험 병합 |
|---|---|---|
| 런타임 `.gd` 9종 | **SAME** | 그대로 적용 |
| `godot/scripts/tower_ascent/tower_ascent_resume_entry.gd` | DIFF (S7 이 접촉) | **CLEAN.** S5 는 `install()`, S7 은 `fail()`·`fallback_once()` 로 함수가 다르다 |
| `.github/workflows/godot-ci.yml` | DIFF | **충돌 1구역.** S6·S7 씰 등재와 같은 자리. 셋 다 남기고 락스텝 |
| `godot/tools/run_pre_push_checks.ps1` | DIFF | 동일 |
| `docs/godot_module_ownership_ledger.md` | DIFF | **충돌 1구역.** 절 추가 자리 겹침 |
| `docs/godot_port_architecture.md` | DIFF | 동일 |

**검수는 8축으로 한다.** 경로 집합 · 제외 대상 부재 · 형제 항목 계수 · blob SHA 대조 · §11 전제 재검사 · 생산 진입점 관통 · 형제 씰 전제 파손 · 의존 폐포 HEAD 검사.

---

## 3. ★관제탑 자체 정정 — 남은 RED 는 내 착지가 만든 것이다

후보가 `tower_ascent_flow_owner_refactor_smoke` 의 38건 RED 를 선재로 보고했다. **관제탑이 깨끗한 본 트리 HEAD(`0fdacc8d1`)에서 직접 돌렸다.**

```
ERROR count at main HEAD = 38
```

**정확히 38건이고 메시지도 같다.** 후보의 귀속이 옳다. 그런데 원인을 추적하니 **둘 다 관제탑의 착지다.**

| 실패 | 수 | 원인 |
|---|---|---|
| `... must remain an eager flow-state field` + 의존 목록 계수 | 37 | **S3 착지 `21cdf29d2`.** `tower_ascent_flow_state.gd` **맨 위**(4·7·11행)에 `_run_save_trigger` 필드와 헬퍼 함수 둘을 넣었다. 씰은 `first_function_offset` 보다 앞에 있어야 eager 로 인정하는데, 188행부터의 필드 36개가 전부 그 뒤로 밀렸다 |
| `flow runtime coordinator must stay facade-sized` | 1 | **S4 착지 `23dbaac5d`.** `tower_ascent_flow_runtime.gd` 를 **548 → 578** 줄로 늘려 상한 550 을 넘겼다 |

**548/550 이었다.** `reference_exact_fit_budget_ceiling_warning_gap` 이 기록한 그 패턴이고, 다음 착지가 조용히 터졌다.

### 3.1 왜 못 잡았나

**이 씰은 CI·pre-push 목록에 없다.** 관제탑이 확인했다. 나이틀리 전체 스위트에만 있다.

관제탑은 S3·S4 착지에서 **축 7(내 배치가 다른 씰의 전제를 깨는가)을 이 씰에 대해 실행하지 않았다.** 불씨 계열 스모크·경고 검사·헤드리스 로드만 돌렸다. 축을 세워 놓고 적용 범위를 좁게 잡은 것이 원인이다.

### 3.2 조치

- **S5 의 결함이 아니다.** 후보는 `flow_state.gd`·`flow_runtime.gd`·씰 파일을 건드리지 않았고, 기준 객체에 실패 술어를 재적용해 38건 일치를 보였다. **수리하지 않고 GREEN 으로 기록하지 않은 판단이 옳다.**
- **생산 동작 결함이 아니다.** 파일 조직에 대한 구조 계약이다. 게임은 정상 동작한다.
- **별도 배치로 수리한다.** 지시문 [S8](tower_ascent_flow_owner_refactor_seal_repair_codex_directive.md).
- **CI·pre-push 등재 여부를 그 배치에서 판정한다.** 나이틀리에만 있어서 두 배치를 통과했다.

---

## 4. 남은 상태

- `performance_accepted=false` 유지. 관제탑도 승인하지 않는다.
- Stage 8 registry 등록은 본 트리 WIP 의 별도 착지 대상이다. S5 는 가져오지 않았다.
- S5 착지 뒤에도 **실플레이 확인이 남는다.** 전투 도중 강제종료 후 마지막 득점 경계에서 재개되는지, 정상 득점에서 입력이 먹히지 않는지 사용자가 봐야 한다.

---

## 5. 착지 검증 — `e7c1c724e` (2026-09-11)

사용자 승인으로 착지했다. 착지 중 본 트리 HEAD 가 두 번 더 움직여(다른 세션의 사운드 커밋) 기준을 다시 잡고 시험 병합부터 재실행했다.

### 5.1 대조

| 축 | 결과 |
|---|---|
| 경로 집합 | **29경로.** 후보 `b65abc1e9` 와 동일 |
| **blob SHA 대조** | **24/29 동일.** 나머지 5는 3-way 병합 |
| 제외 대상 부재 | `.tmp/**`·`codex_logs` 유출 0 |
| 3-way 시험 | 착지 **전에** 실행. `tower_ascent_resume_entry.gd` CLEAN(S5=`install()`, S7=`fail()`/`fallback_once()`), 나머지 4는 같은 자리 추가 충돌 |
| CI·pre-push 락스텝 | S6·S7·S5 씰 셋을 **양쪽 파일 같은 순서**로 등재 |

### 5.2 게이트

| 게이트 | 결과 |
|---|---|
| warning scan (`res://` 12경로) | `checked 12/12` · 경고 0 · exit 0 |
| 헤드리스 로드 | `graceful headless shutdown complete` · exit 0 |
| `tower_combat_checkpoint_smoke` | **재실행에서 393단언 전부 `failures=[]` · exit 0.** §5.4 참조 |
| S6·S7 씰 | 둘 다 ok |
| 재개 진입·스냅샷 복구 씰 | 둘 다 ok |
| 저장소·팬아웃·비동기 씰 | **판정 보류.** §5.3 |

### 5.3 형제 씰 3종 — 실플레이 때문에 판정 불가

```
store:  live user save sentinel unchanged
async:  live user slot unchanged
fanout: real user primary backup and tombstone unchanged
```

셋 다 "씰이 도는 동안 실제 사용자 슬롯이 불변"을 요구한다. **사용자가 플레이 중이었고(PID 25352) 자동저장이 그 파일을 계속 썼다.**

S3 착지 직후와 같은 상황이며 `reference_smoke_shared_user_dir_hazard` 가 기록한 그것이다. **결함이 아니라 판정 불가다.** 세 씰은 게임이 닫힌 뒤 재실행해 판정한다. 같은 셋이 S6·S7 착지 직후에는 통과했다.

### 5.4 ★비결정적 단언 1건 — 통과로 덮지 않는다

첫 실행에서 `tower_combat_checkpoint_smoke` 의 wait 레그 181단언 중 **1건**이 실패했다.

```
failures=["failure exit restores item cooldown anchor reset"]
```

**재실행은 통과했다**(181/181, supervisor 13/13). 같은 코드, 같은 트리다.

- `S5_FAILURE_LIFECYCLE` 의 `paused_msec` 가 실행마다 **168~192** 로 흔들린다. 시간에서 파생된 단언이다.
- 이 기계에는 실플레이 Godot 과 다른 세션이 함께 돈다.
- **한 번의 통과로 결정적 GREEN 이라고 기록하지 않는다.** `reference_objectdb_leak_gate_nondeterministic` 의 규율을 따른다.

**결론은 "양쪽 결과를 관측했고 원인 미확정"까지다.** 생산 결함 지목도, 환경 단정도 하지 않는다.

**후속 요구:** 이 단언을 벽시계 경합에 견디게 다듬는 것이 S5 소유자 몫이다. 흔들리는 씰은 나이틀리를 간헐적으로 빨갛게 만들고, 그러면 진짜 회귀가 묻힌다.

### 5.5 본 트리 WIP 보존

더티 3파일 보존. `battle_scene_match_event_driver.gd` 는 3-way clean, 문서 2건은 다국어 세션 WIP 와 충돌해 **S5 절만 덧붙였다**(S6·S7 때와 동일). 원장 작업본이 S4 착지 이전에서 갈라진 문제는 그대로이며 소유자 통보 대상이다.

### 5.6 남은 것

**실플레이 확인이 남았다.** 전투 도중 강제종료 후 마지막 득점 경계에서 재개되는지, 정상 득점의 저장 대기 구간에서 입력이 먹히지 않는지 사용자가 봐야 한다.

`performance_accepted=false` 유지.
