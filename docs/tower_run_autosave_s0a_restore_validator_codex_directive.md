# 지시문 S0a — 런 스냅샷 복원 validator·실패 정리·run_id 수리 (Codex)

발행: 관제탑 2026-09-08. 기준 HEAD `d149ec8f5`, 브랜치 `feature/refactor-ui`. 불씨 배치 1(`7241b944a`) 착지 후다.

선행 문서: [설계 rev2](tower_run_autosave_resume_design_rev2.md), [선행 조사 보고서](tower_run_autosave_resume_prereq_audit_report.md), [Codex 설계 리뷰](tower_run_autosave_resume_codex_review_report.md).

## 이 배치의 성격

**자동저장 기능이 아니다.** 여기 실린 결함 4건은 **지금 HEAD 의 런 스냅샷 복원 경로에 이미 있다.** 디스크 저장이 없어서 플레이어에게 안 보일 뿐이다. 자동저장을 붙이는 순간 전부 드러난다.

그래서 이 배치는 **사용자 결정 3건(전투 중 종료 정책·새 여정 UI·전시 모드)과 무관하며, 자동저장 배치보다 먼저 단독 착지한다.** 저장 소유자·트리거·재개 진입은 이 배치의 범위가 아니다. **만들지 마라.**

## 규율

- 격리 브랜치 `codex/autosave-s0a-restore-validator-20260908`. **본 트리 편집·통합·푸시 금지.** 반송이어도 브랜치에는 커밋하라.
- 레인 가드 준수. 표준 래퍼만 사용하고 고유 로그 경로를 쓴다. 사용자 게임·에디터를 종료시키지 마라.
- 스코프 밖 파일을 건드리지 마라. 특히 저장소 신설, `stable_boundary` 목록 변경, ROUTE_AIM 승격은 **이 배치가 아니다.**

---

## 결함 1 — 알 수 없는 phase 가 조용히 유효 phase 로 둔갑한다

`godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd:182-186`

```gdscript
	_phase = clampi(
		snapshot_phase,
		PHASE_NODE_MODAL,
		PHASE_GAUNTLET_TRANSITION
	)
```

`snapshot_phase` 는 `:146` 에서 `int(snapshot.get("phase", PHASE_NODE_MODAL))` 로 읽는다. 손상되거나 미래 버전에서 온 값, 예컨대 `99` 나 `-3` 이 **거절되지 않고** 각각 `PHASE_GAUNTLET_TRANSITION`·`PHASE_NODE_MODAL` 로 정상화된다. 복원은 성공을 반환하고 플레이어는 자기가 있던 곳과 다른 화면에서 재개한다.

### 요구

- `clampi` 를 **allowlist 검사로 교체**하라. 허용 집합은 현재 export 가 `stable_boundary=true` 로 내보내는 phase 와, 미해결 스크립트 이벤트가 있는 `PHASE_COMBAT` 예외다(`:502-509` 참조).
- allowlist 밖이면 **거절**한다. 정상화하지 않는다.
- `:187` 의 이벤트 COMBAT 예외는 유지한다. 이것은 명시적 계약이다.
- phase 상수는 `tower_ascent_flow_state.gd:131-138` 이다. 리터럴 정수를 새로 박지 마라.

---

## 결함 2 — 경로 목표 검사가 모든 phase 에 걸린다

같은 파일 `:172-175`

```gdscript
	_route_target_ids.assign(_string_array(snapshot.get("route_target_ids", [])))
	if _route_source_node_id.is_empty() or _route_target_ids.size() not in [1, 2]:
		return false
```

**phase 를 보지 않는다.** 그래서 목표가 0개인 terminal 정산 스냅샷은 정상적으로 저장돼도 복원이 거절된다.

이것은 가설이 아니다. Codex 설계 리뷰가 실제 terminal 노드 fixture 로 재현했다. `RUN_SETTLEMENT, targets=0, nonempty=true, restore_ok=false` 였다. 그리고 불씨 배치 1 이 `:147-151` 에 `PHASE_RUN_SETTLEMENT` 전용 settlement 복원을 넣었는데도 `:174` 는 그대로라, **정산 복원 코드가 있는데 그 앞에서 막힌다.**

### 요구

- 목표 수 요구를 **phase 별로 분리**하라. 어느 phase 가 1~2개를 요구하고 어느 phase 가 0개를 허용하는지 표로 정하고 코드에 반영하라.
- 최소한 `PHASE_RUN_SETTLEMENT` 와 terminal 계열은 실제 생산 export 가 내는 값을 근거로 판정하라. **관제탑이 값을 지정하지 않는다.** 실제 `export_snapshot()` 결과를 fixture 로 확인하고 그 값을 계약으로 삼아라.
- 0개를 허용하는 phase 에서는 `_refresh_route_target_cache()` 와 그 뒤 소비자가 빈 목표로도 안전한지 확인하라. 안전하지 않으면 그 사실을 보고하고 범위를 좁혀라.

---

## 결함 3 — 복원 실패가 이미 바꾼 owner 를 되돌리지 않는다

같은 파일 `:175` 의 `return false` 에는 **`_reset_runtime_state()` 가 없다.**

그 지점에 도달할 때까지 이미 실행된 것들이다.

| 위치 | 이미 한 일 |
|---|---|
| `:104` 부근 | `_fallen_monk_node.restore_runtime(owner, registry)` — **live owner 변경** |
| `:118` 부근 | `_guardian_spring_node.restore_runtime(owner, registry)` — **live owner 변경** |
| 그 사이 | 그래프·완료 노드·이력·경제·수호령 상태 설치 |

즉 `false` 를 받은 호출자는 아무 일도 없었다고 믿지만 **플레이어 캐릭터와 수호령은 이미 저장본 상태로 바뀌어 있다.**

관제탑이 전수한 결과, `restore_snapshot` 안의 `return false` 중 **직전에 `_reset_runtime_state()` 가 없는 곳은 13개**다. 그중 `:11`~`:49` 는 owner 를 건드리기 전이라 무해하다. 문제는 **`:175` 와 `:261`** 이다.

### 요구

- `:175` 와 `:261` 을 포함해 **owner 변경 이후의 모든 실패 경로가 정리를 수행**하도록 하라.
- 정리가 `_reset_runtime_state()` 하나로 충분한지 확인하라. 충분하지 않으면(모달 진입·오디오·detached FX) 무엇이 남는지 보고하라. GRT-058·GRT-034 계약을 상속한다.
- **더 나은 구조가 있으면 제안만 하고 이 배치에서 구현하지 마라.** 리뷰가 권고한 "임시 데이터로 사전 검증 후 live 설치 1회"는 큰 재구조화다. 이 배치는 **실패 시 누수를 막는 것까지**다.
- `:11`~`:49` 를 건드릴 필요가 없다고 판단하면 그 근거를 보고하라.

---

## 결함 4 — run_id 가 프로세스 경과 시간 기반이다

| 위치 | 현재 |
|---|---|
| `tower_ascent_flow_map_progress.gd:106` | `"vertical-slice-%d" % Time.get_ticks_msec()` |
| `tower_ascent_flow_economy_progress.gd:94` | `"tower-run-%d" % Time.get_ticks_msec()` |

`Time.get_ticks_msec()` 는 **프로세스 시작 이후 경과 시간**이다. 게임을 켜고 같은 타이밍에 런을 시작하면 다른 실행의 런과 같은 ID 가 나온다.

자동저장이 붙으면 이것이 두 방향으로 터진다. 옛 런의 기록이 새 런 것으로 오인되어 **보상이 중복 지급**되거나, 반대로 새 런의 정상 보상이 이미 처리된 것으로 **거절**된다.

### 요구

- **충돌 저항 ID 로 교체**하라. 조건 셋이다.
  1. **권위 게임플레이 RNG 를 소비하지 마라.** 별도 `RandomNumberGenerator` 를 쓴다. 차등 시드 테스트로 증명하라.
  2. **`:` 를 포함하지 마라.** `tower_ascent_flow_state.gd:393` 이 `"%s:%s:%s" % [run_id, node_id, kind]` 로 resolution ID 를 만든다. 구분자가 ID 안에 들어가면 파싱이 깨진다. 다른 예약 문자가 있으면 함께 찾아라.
  3. 기존 접두사(`vertical-slice-`, `tower-run-`)를 유지할지는 판단에 맡긴다. 바꾼다면 그 문자열을 기대하는 소비자를 전수하라.
- **소비자를 전수하라.** 관제탑 1차 조사로는 `flow_economy_progress.gd:82`, `flow_ending_progress.gd:77,134`, `flow_snapshot_progress.gd:58,521,528,537`, `flow_state.gd:393`, `flow_map_progress.gd:90,129,203,496,527`, `stage1_pillar_hud_scene_drawer.gd:701` 이다. **완전하다고 보장하지 않는다.** 표시용으로 쓰는 곳(`_header_subtitle`)이 길어진 ID 로 레이아웃이 깨지지 않는지 확인하라.
- `flow_map_progress.gd:90` 의 `reuse_existing_run` 경로는 기존 ID 를 그대로 쓴다. 이 재사용 계약을 깨지 마라.

---

## 씰 요구

각 결함마다 **양성 1개 이상 + 역레그 1개 이상**이다. 역레그는 "수리를 되돌리면 RED 가 되는가"를 실제로 보여야 한다. 단언 0건으로 통과하는 공허 GREEN 을 금지한다.

| 결함 | 양성 | 역레그 |
|---|---|---|
| 1 phase | allowlist 안의 각 phase 가 복원되고 그 phase 로 남는다 | `phase=99`, `phase=-3`, `phase` 키 부재, 문자열 phase 가 **거절**된다. 정상화되면 RED |
| 2 목표 수 | 실제 terminal/정산 export 로 복원 성공 후 **행동 계속**(정산 화면이 실제로 열리는지) | 1~2개를 요구하는 phase 에서 0개·3개가 거절된다 |
| 3 정리 | `:175`·`:261` 실패 후 owner 의 퍽·수호령이 **복원 전 상태**다 | 정리 호출을 빼면 owner 가 저장본 상태로 남아 RED |
| 4 run_id | 같은 프로세스에서 연속 생성한 ID 가 서로 다르다. `:` 미포함. resolution ID 파싱이 유지된다 | 차등 시드 테스트로 **권위 RNG 가 전진하지 않음**을 증명. 전진하면 RED |

**기존 씰을 깨지 마라.** 최소한 아래는 전후 비교를 표로 내라.

- `tests/tower_ascent_snapshot_recovery_smoke.gd`
- `tests/tower_event_combat_lifecycle_smoke.gd`
- `tests/ember_run_life_rules_smoke.gd`
- `tests/tower_ascent_vertical_slice_smoke.gd`

불씨 규칙은 환경 변수로 on/off 가 갈린다. **기본값(on)과 off 픽스처 양쪽**에서 판정하라.

## 표준 게이트

1. 접촉한 생산 경로의 focused 스모크. 래퍼의 실제 exit 와 terminal 줄을 인용하라. helper 의 `ok` 만으로는 증거가 아니다.
2. `godot/` 에서 `./tools/run_headless_load_check.ps1`.
3. 모든 `.gd` 편집 후 `./tools/run_warning_scan.ps1 -Paths <접촉 파일>`. 전체 스캔의 선재 실패는 분리해 보고하라.
4. `git diff --check`.
5. 신규 씰을 CI/pre-push 목록에 등록하고 **락스텝을 유지**하라. `tools/run_pre_push_checks.ps1` 과 `.github/workflows/godot-ci.yml` 양쪽이다. `tools/verify_focused_smoke_inventory.ps1` 로 확인하라.

이 배치는 비가시 로직이므로 실창 Vulkan 캡처는 요구하지 않는다. 다만 결함 2 의 정산 화면 복원은 **구조 GREEN 이 픽셀 GREEN 이 아니다.** 화면이 실제로 열리는지는 로그·상태로 확인하고, 픽셀 확인이 필요하면 그 사실을 보고하라.

## 보고

1. 결함별 전/후 코드와 판정 근거.
2. 결함 2 의 **phase 별 목표 수 계약 표**와 그 근거가 된 실제 export 값.
3. 결함 3 의 정리 범위 판정. `_reset_runtime_state()` 로 부족한 것이 있으면 목록.
4. 결함 4 의 **소비자 전수 표**와 차등 시드 결과.
5. 씰 전후 비교 표. 기존 4종 + 신규. 불씨 on/off 양쪽.
6. 선재 RED 는 기준 HEAD 재현으로 분리하라. 신규 회귀 0 을 표로.
7. 브랜치 tip SHA 와 접촉 경로 전체.
8. **범위 밖으로 판단해 하지 않은 것**을 명시하라. 특히 결함 3 의 재구조화 제안.
