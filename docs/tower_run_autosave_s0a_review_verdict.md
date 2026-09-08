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

---

## 3.7 최종 게이트 검증 확인 — 착지 가능 (추가: 2026-09-09)

레인이 4시간 만료 규칙으로 풀려 후보가 남은 게이트를 완주했다. **관제탑이 후보 보고를 믿지 않고 증거 로그를 직접 열어 대조했다. 전부 일치한다.**

| 게이트 | 후보 주장 | 관제탑이 로그에서 실제 확인한 줄 |
|---|---|---|
| 스모크 불씨 off | 5/5 | `Smoke summary: PASS=5 FAIL=0 TOTAL=5` + `All Godot smoke tests passed.` |
| 스모크 불씨 on | 5/5 | 동일 두 줄 |
| 신규 씰 단언 | 620 | `S0A_VALIDATOR ember=0 checks=620 failures=0 phases=7` 및 `ember=1` 동일 |
| 접촉 경로 warning | 3/3 | `gd_warning_scan: checked 3/3` + `Godot warning scan passed with no GDScript warnings.` |
| 헤드리스 로드 | 통과 | `[ApplicationQuitCoordinator] graceful headless shutdown complete` + `Godot headless load check passed.` |

**레인 사용은 정당하다.** 가드가 스스로 `is 7.0 hours old; treating it as stale` 를 출력하고 허용했다. 이 만료 규칙은 `assert_no_interactive_godot_game.ps1` 에 원래 있는 동작이며, 플래그 삭제·토큰 복제 같은 우회가 아니다. 관제탑이 해당 경고 줄을 로그에서 확인했다.

**헤드리스 로드의 첫 실패는 환경 문제로 수용한다.** 격리 트리에 `.ctex` 3개가 없어 wrapper exit=1 이었고, 소스와 `.import` 해시가 본 트리와 일치하는 항목만 보충한 뒤 통과했다. 코드 변경 없이 해소됐으므로 코드 회귀가 아니다. 알려진 신규 워크트리 임포트 캐시 공백이다.

**tip 은 `6688a6aaa` 그대로이고 코드 변경이 없다.** 재검증이 새 커밋을 만들지 않았다.

**판정: 검증 게이트 충족. 착지 가능.** 남은 것은 통합 절차뿐이며 §4 를 반드시 따른다.

## 4. 착지 절차 — ★드리프트가 21커밋으로 늘었다

검수 시점 본 트리 HEAD `fba22cce3`. 후보 기준 `4ad6dbef9` 대비 **21커밋** 앞섰다(첫 검수 때는 2커밋). 관제탑이 경로별로 실측했다.

### 4.1 경로별 착지 판정

| 경로 | 드리프트 겹침 | 본 트리 더티 | 착지 방법 |
|---|---|---|---|
| `flow_snapshot_progress.gd` | 없음 | clean | 그대로 적용 |
| `flow_state.gd` | 없음 | clean | 그대로 적용 |
| `flow_map_progress.gd` | 없음 | clean | 그대로 적용 |
| `flow_economy_progress.gd` | 없음 | clean | 그대로 적용 |
| `tower_ascent_run_identity.gd` (+uid) | 신규 | 없음 | 신규 추가 |
| `tower_ascent_snapshot_restore_rollback.gd` (+uid) | 신규 | 없음 | 신규 추가 |
| `tests/tower_ascent_restore_validator_smoke.gd` (+uid) | 신규 | 없음 | 신규 추가 |
| **`flow_runtime.gd`** | 없음 | **★더티** | **착지 대상에서 완전히 제외** |
| **`.github/workflows/godot-ci.yml`** | **★있음** | **★더티** | **헝크 단위 3-way** |
| **`godot/tools/run_pre_push_checks.ps1`** | **★있음** | **★더티** | **헝크 단위 3-way** |

### 4.2 `flow_runtime.gd` 는 손대지 마라

반송 수정으로 후보의 이 파일은 `4ad6dbef9` 와 바이트 동일해졌고 드리프트도 이 파일을 건드리지 않았다. 즉 **후보와 본 트리 HEAD 가 동일**하며 착지할 변경이 0바이트다.

그런데 본 트리 워킹 카피는 더티다. 그 더티가 바로 §2 에서 반송한 남의 헤더 WIP 다. **이 파일이 스테이징에 들어가면 그 WIP 가 동반 착지된다.** 파일 단위 `git add` 금지.

### 4.3 두 목록 파일은 반드시 3-way

드리프트가 두 목록에 **씰 3개와 릴리스 익스포트 게이트 스텝**을 추가했다.

```
res://tests/release_parser_compatibility_smoke.gd
res://tests/active_item_hq_icon_collection_smoke.gd
res://tests/ember_round_presentation_smoke.gd
+ "Release export gate regression (no templates required)" 스텝
```

후보는 같은 영역에 `tower_ascent_restore_validator_smoke` 1줄을 더한다. **후보 버전으로 통짜 checkout 하면 위 4개가 전부 사라진다.** 두 파일 다 본 트리에서 더티이기도 하다.

- 목록 추가 1줄만 헝크로 집어 넣는다.
- 착지 후 두 목록의 락스텝을 `comm` 으로 재대조한다.
- `tools/verify_focused_smoke_inventory.ps1` 을 착지 시점 HEAD 에서 다시 돌린다.

### 4.4 공통

1. 스테이징 직전 HEAD·인덱스·스코프 diff 를 재스냅샷한다. 착지 도구가 더티 파일을 통짜로 집는 사고가 이 저장소에 있었다.
2. 커밋 블롭은 부모와 후보 것만이어야 한다. 3-way 합집합을 그대로 커밋하면 WIP 가 딸려 간다.
3. inventory 누락 8건은 선재이며 이 후보가 해소하지 않는다. 착지 후에도 RED 다. GREEN 으로 기록하지 않는다.
4. 착지 후 본 트리에서 5종 매트릭스와 접촉 경로 warning 을 다시 돌린다. **격리 트리의 GREEN 을 본 트리 GREEN 으로 승격하지 않는다.**

---

## 5. 착지 검증 — 통과 (추가: 2026-09-09, 착지 커밋 `1e6c6435f`)

**관제탑이 착지 결과를 직접 검증했다. §4 절차가 지켜졌다.**

| §4 요구 | 검증 방법 | 결과 |
|---|---|---|
| 13경로만 착지 | `git show --stat` | **정확히 13개.** 의도한 집합과 일치 |
| `flow_runtime.gd` 제외 | 커밋 파일 목록 검색 | **부재.** 커밋에 없다 |
| 그 파일의 남의 WIP 보존 | `git status` + `git diff` | **더티 유지.** 헤더 훅 2줄 그대로 살아 있다 |
| 목록 통짜 덮어쓰기 금지 | 착지본에서 형제 항목 계수 | **CI 4/4, pre-push 4/4.** 드리프트 씰 3개와 릴리스 익스포트 게이트 스텝 전부 생존 |
| 후보 내용 그대로 | 착지본 ↔ 후보 **blob SHA 대조** 7파일 | **전부 SAME.** 3-way 병합 과정에서 오염 0 |
| WIP 동반 착지 없음 | 위 blob 대조 + 경로 집합 | 확인 |

착지 부모는 `769fc5cf2` 로, 후보 기준보다 **27커밋** 앞선 시점이다(관제탑 §4 작성 시 21, 직전 확인 22). 그럼에도 `.gd` 경로는 드리프트 겹침이 끝까지 0이었고, 두 목록만 3-way 로 처리됐다.

### 5.1 본 트리 매트릭스 4/5 — Ponk 실패는 선재 WIP 다

관제탑이 귀속을 검증했다.

- 실패 단언은 `ember_run_life_rules_smoke.gd` 의 Ponk 맵 전환 예약이다.
- 본 트리 `stage4_map_state.gd` 가 **미커밋 더티**이고, 그 내용이 `PLAYER_SCORE_DESTRUCTION_TRIGGER := 3` → `4` 다. 관제탑이 `git diff` 로 직접 확인했다.
- 첫 득점의 보스 페이즈 점수가 3이므로 4로 올린 WIP 에서는 전환이 예약되지 않는다. 단언이 깨지는 것이 당연하다.
- **S0a 착지 커밋은 그 맵 파일도 그 씰도 건드리지 않았다.** 관제탑이 커밋 파일 목록으로 확인했다.
- 후보 격리 트리에 그 WIP 헝크만 잠시 얹어 동일 실패를 재현하고, 원복해 PASS 로 되돌린 반증도 보고됐다.

**따라서 이 RED 는 S0a 회귀가 아니다.** 그리고 **WIP 를 고쳐서 GREEN 을 만들지 않은 판단이 옳다.** 남의 미착지 작업이다.

### 5.2 inventory 8 → 7

`character_select_live2d_touch_cursor_smoke.gd` 가 그 사이 다른 세션에서 착지해 실재한다. 관제탑이 착지본에서 8개를 각각 확인했고 이것만 PRESENT 다. **나머지 7건은 여전히 선재 RED 이며 S0a 가 해소하지 않는다.**

### 5.3 ★착지가 만든 부작용 — 남의 헤더 WIP 가 죽은 코드가 됐다

착지로 두 생산 지점이 이제 `"생성 지도 검증판"` 을 그대로 대입한다. 뒤의 ` · <run id>` 가 사라졌다.

그런데 본 트리에 보존된 남의 WIP 는 이렇게 검사한다.

```gdscript
	if _header_subtitle.begins_with("생성 지도 검증판 · ")
```

`"생성 지도 검증판"` 은 `"생성 지도 검증판 · "` 로 시작하지 않는다. 더 짧다. **이 분기는 이제 절대 참이 되지 않는다.**

WIP 소유자가 알아야 한다. 그 헝크는 목적을 이미 착지본이 달성했으므로 **폐기가 맞다.** 관제탑은 남의 WIP 를 건드리지 않으므로 지우지 않았다. 조용히 남겨두면 나중에 "왜 안 먹히지" 로 시간을 쓴다.

**S0a 판정: 착지 완료.** 남은 RED 는 Ponk WIP 1건과 inventory 선재 7건이며 둘 다 이 배치 범위 밖이다.
