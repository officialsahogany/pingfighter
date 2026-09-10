# S7 후보 검수 판정 — 수용. 착지는 S6 과 같은 메뉴 마스크 결손 수리 뒤 (관제탑)

작성: 관제탑 2026-09-11. 대상 브랜치 `codex/autosave-s7-resume-entry-polish-20260911`, tip **`18fbed237`**. 후보 기준 `5c1a2dc19`.

선행: [S7 지시문](tower_run_autosave_s7_resume_entry_polish_codex_directive.md), [S6 판정](tower_run_autosave_s6_review_verdict.md), [후보 보고서](tower_run_autosave_s7_implementation_report.md).

## 판정 요약

**수용. 반송 없음.** 두 결함을 모두 고쳤고, BGM 쪽은 **관제탑이 제안한 것보다 나은 이음매**를 찾았다.

**착지는 보류한다.** S6 과 **동일한** HEAD 결손(`main_menu_ink_cloud_mask.tres` 미착지)이 실창 검증과 헤드리스를 막는다. 후보와 무관하다.

---

## 1. 결함 1 — 로고

```gdscript
-	if not _resume_selected:
-		_request_skip_battle_logo_once()
+	# Resume install has already consumed stale entry commands. Arm this entry's
+	# token afterwards, just as the fresh-game/online routes do.
+	_request_skip_battle_logo_once()
```

가드를 없애고 순서 근거를 주석에 남겼다. 지시문 §1.1 이 지적한 그대로다. install 의 consume 이 먼저 돌고 요청이 뒤에 서므로 토큰이 살아남는다.

**실패 경로도 함께 청소했다.** `fail()` 과 `fallback_once()` 양쪽에 `consume_skip_battle_logo_once()` 를 넣어 재개가 실패해도 낡은 토큰이 다음 진입의 로고를 삼키지 않는다. §1.2 요구 3 이다.

역레그 셋이 축을 정확히 가른다. `logo_guard`(재개가 로고를 부른다), `fresh_logo`(새 게임이 안 건너뛴다), `online_logo`(온라인이 안 건너뛴다). **기존 두 경로의 불변을 따로 세웠다.**

## 2. ★결함 2 — BGM. 지시문보다 나은 이음매

지시문은 `start_battle_bgm` 계약을 깨지 말라고만 했다. **후보는 그 함수를 아예 건드리지 않았다.**

대신 `game_audio.play_bgm()` / `play_stage_bgm()` 이 **실제로 재생에 성공했을 때** 알리게 하고, 신규 소유자 `resume_menu_bgm_handoff.gd` 가 두 조건이 모두 서면 해제한다.

```gdscript
func _release_if_ready() -> void:
	if not _activated or not _started or _owner == null: return
```

**이 두 플래그 분리가 핵심이다.** 지시문 §2.1 이 요구한 "재개한 화면의 BGM 이 실제로 켜지는 시점"은 목적지마다 순서가 다르다.

| 목적지 | 순서 | 결과 |
|---|---|---|
| 노드맵 | activation **안에서** BGM 시작 → `_started` 먼저, `_activated` 나중 | commit 시점에 해제 |
| 전투 | activation 뒤 스테이지 로더가 시작 → `_activated` 먼저, `_started` 나중 | 재생 시점에 해제 |
| 활성화 거부 | `finish_resume_menu_bgm_handoff(false)` → `cancel()` | **해제하지 않는다** |

`_battle_bgm_started` 1회 래치는 손대지 않았으므로 이중 시작 문제가 애초에 생기지 않는다. **관제탑이 제시한 방향보다 낫다.**

### 2.1 관제탑이 추가로 확인한 것

`try_start_tower_resume` 의 `if not entry.claim_activation(): return true` 가 handoff 호출들보다 **위**에 있다. 그래서 활성화 이후 프레임에서 이 함수가 다시 불려도 `begin()`→`cancel()` 이 재실행되지 않는다.

**이 순서가 깨지면 전투 재개가 영영 해제되지 않는다.** `begin()` 이 매 프레임 `cancel()` 로 `_activated` 를 지우기 때문이다. 관제탑이 코드로 확인했고 현재는 맞다.

**요구(경미):** 그 순서를 씰로 못 박아라. handoff 호출을 claim 가드 위로 올리면 RED 가 되는 레그 하나면 된다. **반려 사유는 아니다.**

## 3. 범위

`game_audio.gd` 접촉(+23-2)은 해제를 실제 재생에 걸기 위한 정당한 귀결이다. 위반이 아니다.

S5·S6 기반 사용 없음. 전시 플래그·F10·W1·W2·`stable_boundary` 무접촉. `godot/.godot/s7_*` 작업 산물은 **후보 커밋에 없다.** 관제탑이 `git show --name-only` 로 확인했다(62경로).

## 4. 한계 — 후보가 정직하게 적었다

- 실창 캡처는 메뉴에서 막혔다. **후보가 "이 캡처는 펭귄 로고 생략의 픽셀 증거가 아니다"라고 명시했다.**
- **실제 한 판 청감은 미확인.**
- S4 회귀는 내부 `failures=[]` 이나 supervisor 가 엔진 오류로 실패시켰고, 그 오류는 마스크 누락 파생이다. **전체 통과로 세지 않았다.**

**전부 §5 결손이 풀리면 해소된다.** 관제탑도 이 한계를 그대로 받는다. 착지 뒤 실플레이 1판으로 사용자가 확인해야 완결이다.

## 5. ★착지 차단 — S6 과 동일 (후보 무관)

`godot/scripts/ui/main_menu_reveal_effect.gd:9` 가 preload 하는 `main_menu_ink_cloud_mask.tres` 가 HEAD 에 없다. 도입 `9ee50162e`(MT-B). 상세는 [S6 판정 §3](tower_run_autosave_s6_review_verdict.md).

**S6·S7 이 같은 한 건에 함께 막혀 있다.** 그것을 먼저 수리한다.

## 6. ★착지 기준 — 커밋 계수가 아니라 blob 대조로

**후보 기준 `5c1a2dc19` 는 본 트리 HEAD 의 조상이 아니다.** 객체는 존재하나 브랜치에서 벗어나 있다. MT-D 가 두 번 커밋됐고(`5c1a2dc19` 와 브랜치 위의 `c61ff41ea`), 후보는 버려진 쪽에서 갈라졌다.

**따라서 "드리프트 N커밋" 프레임이 성립하지 않는다.** 관제탑이 접촉 9경로의 기준 blob 을 본 트리 HEAD 와 직접 대조했다.

```
SAME  godot/scripts/audio/game_audio.gd
SAME  godot/scripts/core/battle_scene_match_flow_driver.gd
SAME  godot/scripts/tower_ascent/tower_ascent_resume_entry.gd
SAME  godot/scripts/ui/main_menu_scene.gd     (50bfc1732)
SAME  .github/workflows/godot-ci.yml
SAME  godot/tools/run_pre_push_checks.ps1
SAME  docs/godot_module_ownership_ledger.md
SAME  docs/godot_port_architecture.md
SAME  godot/tests/support/tower_ascent_resume_visual_fixture.gd
```

**9/9 동일.** 특히 `main_menu_scene.gd` 는 `dbd6ccee1` 의 WIP 되돌림이 반영된 blob 과 같다. **적용은 깨끗하다.**

## 7. 착지 절차 (해소 후)

| 경로 | 본 트리 더티 | 방법 |
|---|---|---|
| 생산 `.gd` 4종, 신규 씰·fixture | 없음 | 그대로 |
| **`docs/godot_module_ownership_ledger.md`** | **★더티** | 임시 인덱스. 착지 후 작업본에 재병합 |
| **`docs/godot_port_architecture.md`** | **★더티** | 동일 |
| CI/pre-push 2종 | clean | 착지 직전 재확인 |
| `docs/qa_evidence/autosave_s7_20260911/**` | 없음 | PNG 1장. LFS 필터 대상 여부를 착지 시 확인하라 |

**S6 과 S7 은 접촉 경로가 겹치지 않는다.** `docs/godot_module_ownership_ledger.md`·`docs/godot_port_architecture.md`·CI 2종만 공유하며 전부 절 추가형이다. **어느 쪽을 먼저 얹어도 되고, 뒤에 얹는 쪽만 재대조하면 된다.**

## 8. 남은 상태

- 마스크 결손이 **S6·S7 둘 다**의 착지 선행 조건이다.
- 착지 뒤 **실플레이 1판**으로 로고 생략과 BGM 단일을 사용자가 확인해야 완결이다. 후보가 스스로 미확인이라고 적었다.
- S5 는 별개로 오버레이 입력 축 1건이 남아 있다.

---

## 9. 착지 검증 — `2148f3768` (2026-09-11)

S6(`73f9d2c45`) 위에 얹었다. 선행 차단이던 메뉴 마스크는 `df6f5fbd9` 로 해소됐다.

### 9.1 대조

| 축 | 결과 |
|---|---|
| 경로 집합 | **62경로.** 후보 `18fbed237` 와 동일 |
| **blob SHA 대조** | **58/62 동일.** 나머지 4는 공유 경로의 3-way 병합 |
| 제외 대상 부재 | `godot/.godot/s7_*` 작업 산물 미포함 |
| 3-way 시험 | 착지 **전에** 시험 병합. 문서 2건 CLEAN, **CI·pre-push 2건 충돌** |
| 의존 폐포 | 신규 `resume_menu_bgm_handoff.gd` 포함, HEAD 헤드리스 로드 통과 |

### 9.2 CI·pre-push 충돌 — 씰 등재 자리 겹침

S6 과 S7 이 같은 목록 같은 자리에 자기 씰을 넣어 충돌했다. GRT-035 계열이다.

**둘 다 남기고 양쪽 파일에서 순서를 맞췄다.**

```
res://tests/tower_ascent_run_end_discard_smoke.gd
res://tests/tower_ascent_resume_entry_polish_smoke.gd
```

CI(`godot-ci.yml` 144-145)와 pre-push(`run_pre_push_checks.ps1` 147-148)가 락스텝이다.

### 9.3 게이트

| 게이트 | 결과 |
|---|---|
| warning scan (`res://` 8경로) | `checked 8/8` · 경고 0 · exit 0 |
| 헤드리스 로드 | exit 0 |
| `tower_ascent_resume_entry_polish_smoke` | ok (`S7_CHILD: ok`) |
| 형제 5종 | 전부 ok |
| `git diff --check` | 통과 |

### 9.4 ★남은 것 — 실플레이 청감

후보가 스스로 "실제 한 판 청감은 미확인"이라고 적었고 관제탑도 확인하지 못했다. 헤드리스 씰은 목적지 플레이어의 재생 상태와 root 메뉴 플레이어의 부재를 단언하지만, **귀로 듣는 것과 같지 않다.**

**사용자가 한 판 돌려 로고 생략과 BGM 단일을 확인해야 완결이다.** 그 전까지 "해결"로 판정하지 않는다.
