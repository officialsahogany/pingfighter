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
