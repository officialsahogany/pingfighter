# S0a 후보 검수 판정 — 조건부 수용, 1건 반송 (관제탑)

작성: 관제탑 2026-09-08. 대상 브랜치 `codex/autosave-s0a-restore-validator-20260908`.

| 항목 | 값 |
|---|---|
| 실제 브랜치 tip | **`cd8d0f869`** (문서 커밋) |
| 검증 코드 tip | `2e6c7c788` |
| 후보 기준 | `4ad6dbef9` |
| 검수 시점 본 트리 HEAD | `23d60619d` (후보보다 2커밋 앞섬) |

**전달받은 tip `cddef869` 는 존재하지 않는 객체다.** `git cat-file -e` 가 실패한다. 실제 값은 위 표와 같다. 모바일 전달 중 탈자로 보이며 후보 자체의 문제는 아니다. 착지 시에는 `cd8d0f869` 를 쓴다.

## 판정 요약

**결함 1~4 는 실제로 수리됐다.** 관제탑이 diff 를 직접 읽어 확인했고, 두 곳은 지시문이 요구한 것보다 낫다.

**반송 1건:** `get_header_subtitle` 훅. 범위 밖이고 **미커밋 본 트리 WIP 와 바이트 단위로 겹친다.**

**미결 1건:** 헤드리스 로드가 여전히 BLOCKED 다. 후보 책임이 아니다.

---

## 1. 수용 — 관제탑이 코드로 확인한 것

| 결함 | 확인 | 비고 |
|---|---|---|
| 1 phase | `snapshot.has("phase")` + `typeof == TYPE_INT` + 명명 상수 allowlist. `clampi` 제거, `_phase = snapshot_phase` 직접 대입 | **지시문보다 낫다.** 검사를 owner 변경 **이전**으로 올렸고, 일반 COMBAT 을 정상화 대신 **거절**한다. 기존에는 clampi 로 NODE_MODAL 이 됐다 |
| 2 목표 수 | `_snapshot_route_target_count_valid(phase, count)` 로 분리. 종료·선택·정산에 0 허용, 나머지 1~2, 3개는 전 phase 거절 | 표의 근거가 실제 `export_persistable_snapshot()` 값이다. 관제탑이 값을 지정하지 않은 요구를 지켰다 |
| 3 실패 정리 | 첫 live 설치 직전 `rollback.capture()`, 이후 실패 전부 `_reject_snapshot_restore` / `_finish_snapshot_restore` 경유 | **지시문보다 넓다.** 관제탑이 지목한 `:175`·`:261` 외에 `_begin_event_combat_victory`·`resolve_defeat`·retired-event `_enter_route_aim` 의 간접 bool 반환까지 감쌌다 |
| 4 run_id | `TowerAscentRunIdentity` 의 독립 static RNG, 4×32비트 hex, 접두사·재사용 계약 보존 | `:` 미생성 확인. 차등 시드로 권위 RNG 비소진 증명, 역레그에서 구 방식이 256개 중 고유 2개로 붕괴 |

**결함 3 의 판단이 옳다.** `_reset_runtime_state()` 만으로는 owner 설치를 되돌릴 수 없다는 것이 지시문이 물은 질문이었고, 후보는 되돌릴 수 없음을 확인한 뒤 보상 모듈을 신설했다. 과설계가 아니다.

**씰은 공허 GREEN 이 아니다.** `_expect` 호출 지점 55개, `_checks` 카운터와 `_failures` 배열, `quit(0 if _failures.is_empty() else 1)` 로 실제 종료 코드를 낸다. 역레그 5종이 각각 wrapper exit=1, `PASS=0 FAIL=1` 을 실제로 냈다.

**CI/pre-push 락스텝 확인.** 양쪽에 같은 항목 1개씩만 추가됐다.

**inventory 누락 8건은 선재다.** 관제탑이 본 트리 HEAD 에서 8개 파일을 각각 `git cat-file -e` 로 확인했고 **전부 부재**다. 후보가 만든 누락이 아니다.

---

## 2. 반송 — `get_header_subtitle` 훅을 제외하고 다시 내라

`godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd:539`

```gdscript
	if _header_subtitle.begins_with("생성 지도 검증판 · "):
		return TowerAscentNodeModalLocalization.text(TowerAscentNodeModalLocalization.KEY_HEADER_TITLE)
```

**반송 사유 셋.**

1. **미커밋 본 트리 WIP 와 동일하다.** 관제탑이 `git diff HEAD` 로 확인했다. 본 트리 WIP 에 **주석 한 줄을 뺀 같은 2줄**이 이미 있다. 이 헝크를 착지시키면 다른 사람의 미착지 작업을 중복 착지시키거나 충돌한다. 후보가 이 사실을 보고서에 적은 것은 옳은 규율이다. 그러나 헝크는 빼야 한다.
2. **지시문 범위 밖이다.** 지시문은 "길어진 ID 로 레이아웃이 깨지지 않는지 **확인하라**"였다. 표시를 바꾸라고 하지 않았다. 이 배치는 비가시 로직으로 선언했고 그래서 Vulkan 캡처를 면제했다. 표시 변경은 그 면제의 전제를 깬다.
3. **기법이 취약하다.** 한국어 리터럴 접두사 매칭인데, 그 리터럴은 `flow_snapshot_progress.gd:58` 과 `flow_map_progress.gd:129` 에도 있다. 세 곳 중 하나만 바뀌면 조용히 동작을 멈춘다.

**다만 문제 자체는 실재한다.** 새 ID 는 접두사 포함 42·47자로 기존보다 길고, 그 두 생산 지점이 ID 를 제목에 박아 넣는다. 결함 4 의 직접적 결과다.

**요구:** 게터에서 걷어내는 대신 **두 생산 지점이 run ID 를 `_header_subtitle` 에 넣지 않게 하라.**

- `flow_snapshot_progress.gd:58` 과 `flow_map_progress.gd:129` 의 `"생성 지도 검증판 · %s" % run_id` 에서 ID 를 뺀다.
- `get_header_subtitle()` 은 **기준 HEAD 그대로 둔다.** 본 트리 WIP 와 겹치지 않는다.
- 이러면 리터럴 매칭이 사라지고, 폭 검사도 그대로 통과할 것이다. 통과하지 않으면 그 사실을 보고하라.
- run ID 를 화면 어딘가에 남겨야 한다는 근거가 있으면 **바꾸지 말고 보고만 하라.** 관제탑이 판단한다.

수정은 같은 브랜치 위에 새 커밋으로 올린다. 다른 결함의 수리를 건드리지 마라. 씰 재실행은 접촉 경로와 신규 씰, 기존 4종의 불씨 on/off 만으로 충분하다.

---

## 3. 미결 — 헤드리스 로드

관제탑이 검수 시점에 확인했다. `D:/tmp/stutter_audit_0902/LANE_BUSY.flag` 가 **여전히 존재한다.** 후보의 BLOCKED 보고는 사실이다.

- 이것은 **선재 코드 오류도 수리 회귀도 아니다.** 후보를 반송할 사유가 아니다.
- 그러나 **착지 전에 반드시 통과해야 하는 게이트다.** 레인이 비면 후보의 격리 `godot/` 에서 `./tools/run_headless_load_check.ps1` 을 실행한다.
- 결과가 나오기 전까지 이 후보를 "전체 게이트 통과"로 기록하지 않는다. 후보 보고서도 같은 태도이며 이를 수용한다.

---

## 3.5 반송 수정 검수 (추가: 2026-09-08, 후보 tip `6688a6aaa`)

**반송 1건은 해소됐다.** 관제탑이 diff 를 직접 읽어 확인했다.

| 요구 | 결과 |
|---|---|
| 게터를 기준 HEAD 로 복원 | **완료.** `git diff 4ad6dbef9 6688a6aaa -- tower_ascent_flow_runtime.gd` 가 **빈 출력**이다. 바이트 동일 |
| 생산 2지점에서 run ID 제거 | **완료.** `flow_map_progress.gd:129`·`flow_snapshot_progress.gd:66` 이 `"생성 지도 검증판 · %s" % run_id` → `"생성 지도 검증판"` |
| 다른 결함 수리 유지 | **완료.** `clampi` 0건, `rollback.capture`·`_reject_snapshot_restore` 4지점, `_new_run_id` 존재 확인 |
| 범위 | 수정 커밋이 건드린 것은 godot 3파일뿐이다 |

**관제탑 추가 정적 검증 — 문자열 축약의 회귀 위험.** 실행 검증이 막혀 있으므로 관제탑이 소비자를 전수했다.

- 씰 중 이 문자열을 고정하는 것은 **없다.** `tower_ascent_map_overlay_render_smoke.gd:182` 의 `get_header_subtitle` 은 테스트 대역의 자체 정의이지 생산 문자열 단언이 아니다. `character_info_overlay_*` 의 `_header_subtitle_cache` 는 HUD 오버레이의 **동명 별개 필드**다.
- 생산 소비자는 `tower_ascent_flow_renderer.gd` 의 draw 3지점뿐이며 받은 문자열을 그릴 뿐이다.
- 문자열이 **짧아지는** 방향이므로 폭 초과가 새로 생길 수 없다.

따라서 이 수정의 회귀 위험은 낮다. **그러나 낮은 것과 입증된 것은 다르다**(§3.6).

## 3.6 미충족 게이트 — 현재 tip 은 한 번도 실행되지 않았다

`6688a6aaa` 에서 실행 검증이 **0건**이다. 후보 커밋 메시지가 이를 명시했고 관제탑이 수용한다.

| 게이트 | `2e6c7c788` | `6688a6aaa` |
|---|---|---|
| 5종 스모크 매트릭스 off/on | 10/10 PASS | **미실행** |
| 접촉 경로 warning scan | 8/8 PASS | **미실행** |
| 헤드리스 로드 | BLOCKED | **BLOCKED** |
| `git diff --check` | PASS | PASS |

**레인은 지금도 점유 중이다.** 관제탑이 검수 시점에 확인했다.

| 항목 | 값 |
|---|---|
| 플래그 | `D:/tmp/stutter_audit_0902/LANE_BUSY.flag` |
| 소유자 토큰 | `c353b6eaf8bc4698a9c805930ac39c41` |
| 갱신 시각 | 2026-09-08 11:27:50 |

후보가 관측한 11:17:02 보다 **더 최신이다.** 다른 세션이 능동적으로 점유 중이며 곧 풀릴 것으로 단정할 수 없다. **플래그를 읽기만 했고 제거·복제하지 않았다.**

**판정: 착지 불가.** 반송은 해소됐으나 현재 tip 의 실행 증거가 없다. 레인이 비면 `6688a6aaa` 에서 5종 매트릭스 off/on, 접촉 warning scan, 헤드리스 로드를 실행한 뒤 다시 판정한다. **`2e6c7c788` 의 GREEN 을 현재 tip 의 GREEN 으로 승격하지 않는다.**

## 4. 착지 시 확인할 것

1. 후보 기준은 `4ad6dbef9`, 본 트리 HEAD 는 `23d60619d` 다. **2커밋 드리프트가 있다.** 착지 시 그 사이 커밋이 접촉 경로를 건드렸는지 확인하고 merge-base 기준 3-way 로 통합한다. HEAD 대비 단순 diff 는 금지다.
2. **본 트리 WIP 보존.** 접촉 파일 중 `tower_ascent_flow_runtime.gd` 는 본 트리가 더티다. 반송 수정 후에는 후보가 이 파일을 건드리지 않아야 하며, 착지 시 이 파일이 스테이징에 들어가면 사고다.
3. CI/pre-push 두 목록의 락스텝을 착지 시점에 다시 대조한다.
4. 브랜치 tip 은 `cd8d0f869` 가 아니라 **반송 수정 후의 새 tip** 이다.
