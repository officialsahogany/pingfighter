# S4 후보 검수 판정 — 수용. 착지는 다국어 WIP 대기 (관제탑)

작성: 관제탑 2026-09-10. 대상 브랜치 `codex/autosave-s4-resume-entry-20260910`, tip **`6ba290e6c`** (39경로), 기준 `0cb849ab2`.

선행: [S4 지시문](tower_run_autosave_s4_resume_entry_codex_directive.md), [S3 판정](tower_run_autosave_s3_review_verdict.md), [설계 rev2](tower_run_autosave_resume_design_rev2.md), [후보 보고서](tower_run_autosave_s4_implementation_report.md).

## 판정 요약

**수용. 반송 없음.** 지시문의 순서 계약을 코드 수준에서 전부 지켰다.

**착지 대기 사유는 다국어 파일 WIP 하나다**(§4). full Vulkan 은 §5 에서 통과했다.

---

## 1. 계약 준수 — 관제탑이 코드로 확인

| 지시문 요구 | 확인 |
|---|---|
| §3-1 시드 재추첨 금지 | `tower_ascent_resume_entry.gd` 에 `request_tower_start_card_entry`·`_store_selection` 호출 **0건** |
| §3-2 resume 표식이 bootstrap 이전 | `battle_scene_selection_startup_lifecycle.gd` 가 `selection_state.get("tower_resume_entry")` 로 `resuming` 을 세우고 `reset_plaza_progress_if_new_game` 을 `if not resuming:` 로 가둠 |
| §3-4 활성화가 `has_pending_new_run_map` 보다 먼저 | `battle_scene_stage_intro_flow_lifecycle.gd:31` 에서 `try_start_tower_resume`, `:71-72` 에서 `has_pending_new_run_map`. **순서 맞음** |
| §3-5 파싱·검증·설치·표시 분리 | `inspect_slot` / `install` / `prepare_step` / `claim_activation` / `finish_activation` / `fail` / `fallback_once` 로 단계가 갈림 |
| §3-7 이벤트 승리 분기 우선 | 전제표에 "기존 `victory_pending` 을 먼저 분기" 명시 |
| §3-9 실패는 1회 폴백 | `fallback_once(tree)` 단일 진입 |
| §4 durable 대기 수단 | **영수증(receipt) 방식.** `_new_receipt`·`_update_receipt`·`get_request_status`. 메인 스레드 차단 아님 |
| §5 새 여정 | `main_menu_run_controls.gd` 신설. `set_busy` 로 전환·인트로·설정·종료확인 중 잠금, 확인 입력 분리 |
| §2 완료 한계 문구 | 후보가 **"비전투 안정 경계까지 재개 완료, 전투 진행 재개는 미구현"** 을 그대로 사용 |
| 씰 비공허 | 불씨 OFF/ON 양성 통과, **역검증 18건 전부 의도한 RED** |
| 게이트 | 접촉 28파일 warning·headless load·로딩 예산·메뉴 Vulkan 통과 |

### 1.1 지시문보다 나은 것

**보스 변형 재추첨도 막았다.** 관제탑은 시드만 지목했는데, 후보는 재개 시 `resolve_stage1_boss_variant`(재해결) 대신 저장된 값을 `normalize` 하도록 갈랐다. 같은 계열인데 관제탑 목록에 없던 항목이다.

### 1.2 범위 밖 접촉 — `.gitattributes`

QA 캡처 PNG 를 LFS 로 등록하는 1줄이다. 이 저장소의 LFS 규율상 **PNG 를 커밋하기 전에** 등록하는 것이 옳은 순서다. 정당하다.

`.tmp/s4_validation/**` 는 후보 커밋에 **들어 있지 않다.** 확인했다.

---

## 2. §8 생산 전제 재검사 — 관제탑 몫 수행

후보가 전제 9행을 제출했다. 대부분 "기존 X 를 참조"·"동적 순회" 형태로 드리프트에 강하다.

**고정값을 쓰는 전제 1건을 실물 확인했다.**

| 전제 | 착지 시점 HEAD 확인 |
|---|---|
| "warmup step 19 initialize 이후 step 20" | `battle_boot_warmup_sample_labels.gd:23-24` 가 `19: "19_initialize_battle"`, `20: "20_first_redraw"`. **참** |
| `item_luck` Lv2 · `dash_acceleration` Lv3 prerequisite | 둘 다 생산 실재(`runtime_perk_catalog.gd`·`runtime_perk_progression.gd`, ball 경로) |

후보가 스스로 적은 한계도 수용한다. **"다중 게임 프로세스의 동시 파일 소유는 추가 지원하지 않는다."**

---

## 3. ★8축 적용 — 의존 폐포 HEAD 검사

`c43806ff7` 사고(커밋된 자식이 미추적 부모를 `extends`)로 신설된 축을 S4 에 적용했다.

후보가 커밋하는 `.gd` 전부에서 `res://` 참조와 `extends` 대상을 뽑아 후보 트리 실재를 대조했다.

```
checked=187  missing=0
```

**통과.** 이 검사는 이후 착지 검수에 상시 포함한다.

---

## 4. 착지 절차와 대기 사유

검수 시점 드리프트 4커밋이었고 후보 경로와 **겹침 0**. 착지 시점에 재측정한다.

| 경로 | 본 트리 더티 | 방법 |
|---|---|---|
| 신규 모듈·씰·픽스처·QA 도구 | 없음 | 신규 추가 |
| **`language_settings_data.gd`** | **★1034/138** | **★§4.1 — 착지 보류 사유** |
| `character_select_screen.gd` | 48/12 | 임시 인덱스 + WIP 재병합 |
| `battle_scene_stage_intro_flow_lifecycle.gd` | 18/0 | 동일 |
| `main_menu_scene.gd` | 9/1 | 동일 |
| `battle_scene_match_flow_driver.gd` · `battle_scene_match_event_driver.gd` | 1/1 · 1/0 | 동일 |
| 문서 2종 | 더티 | 헝크 |

### 4.1 다국어 파일이 착지를 막는다

`language_settings_data.gd` 에 **1034줄 추가·138줄 삭제**의 미커밋 번역 작업(영어·중국어 표)이 있다. S4 도 같은 파일에 새 여정 문구를 넣는다.

앞선 배치들의 충돌은 파일당 몇 줄 수준이었고 합집합으로 풀렸다. **이번은 규모가 다르다.** 그 작업이 커밋된 뒤 착지하는 것이 안전하다.

**검수는 5축 + 8축으로 한다.** 경로 집합 · 제외 대상 부재 · 형제 항목 계수 · blob SHA 대조 · §8 전제 재검사 · §3 의존 폐포 검사.

---

## 5. 남은 상태

- 본 트리 Ponk 단언은 선재(`stage4_map_state.gd` 미커밋). S4 범위 밖이다.
- **S4 착지 후에도 전투 진행 재개는 안 된다.** 전투 득점 체크포인트는 별도 배치다.
- 전시 플래그·F10 저장 폐기 배선도 별도 배치다.
---

## ★full Vulkan 재실행 결과 (2026-09-10, 관제탑 직접 수행)

`db7080ba7` 로 Stage 7 baseline 이 수리돼 재실행했다. **S4 는 통과했고, wrapper exit=1 은 S4 와 무관한 baseline 충돌이다.**

```
S4_VULKAN_CHECKS scope=full_resume assertions=14 failures=[]
```

### 실행 방법

후보 기준 `0cb849ab2` 가 수리 `db7080ba7` 보다 앞서므로 후보 트리에는 부모 파일이 없었다. 수리가 건드린 9경로를 후보 트리에 **덮어 올려** 실행했다.

- 두 쪽의 접촉 경로가 **겹치지 않음**을 먼저 확인했다(`comm -12` 빈 출력).
- 덮기 전 후보 트리는 clean 이었다(`override.cfg` 만 미추적).
- 실행 후 신규 7개 삭제·수정 2개 복원으로 **원상복구했고**, 마지막 1건은 CRLF 때문에 `checkout-index -f` 로 필터를 적용해 되돌렸다. 최종 상태는 덮기 전과 동일하다.
- **후보 커밋은 건드리지 않았다.**

### wrapper exit=1 의 귀속

```
ERROR: Battle FX must use attach_to_canvas / BattleFxRegistry.attach_host: Stage7AkamuAfterimageFxHost_pso
```

연결 고리 넷이 **전부 현재 HEAD 에 커밋돼 있다.**

| 고리 | 근거 |
|---|---|
| PSO 프리워머가 Stage 7 잔상 호스트를 preload | `battle_pso_prewarmer.gd:98-99` |
| 그 호스트가 계약 파일을 상속 | `stage7_akamu_afterimage_fx_host.gd:1` = `extends ".../battle_field_fx_host.gd"` |
| 계약 파일이 registry 미경유 호스트를 거절 | `battle_field_fx_host.gd` 의 `push_error(...)` |
| PSO 인스턴스는 프리웜용이라 attach 하지 않음 | 호스트 이름 접미 `_pso` |

**따라서 이 오류는 관제탑 오버레이의 산물이 아니라 HEAD 의 선재 충돌이다.** 1a 가 전한 "테트리서 빔·크리스탈 2 호스트가 계약 밖" 과 같은 계열이고, PSO 프리웜 인스턴스가 그 세 번째다.

**S4 판정: 검수 통과.** full Vulkan 도 S4 단언 기준으로 통과했다. 착지 대기 사유는 이제 **다국어 파일 WIP(1034/138) 하나**다.

---

## 5. 착지 검증 — `23dbaac5d` (2026-09-10)

착지 완료. 차단 사유였던 다국어 WIP 는 **실측으로 해소됐다**(§5.4).

### 5.1 착지 대조 5축

| 축 | 결과 |
|---|---|
| 경로 집합 | **39 경로.** 후보 `6ba290e6c` 와 동일 집합 |
| 제외 대상 부재 | 전투 체크포인트·전시 플래그·F10 배선·W1·W2·S0b·`stable_boundary` 접촉 **0건** |
| 형제 항목 계수 | 형제 씰 4종(S0a·S1·S2·S3) CI 등재 유지 |
| **blob SHA 대조** | **39/39 SAME.** 후보 블롭과 착지 블롭이 전부 일치 |
| **§8 생산 전제 재검사** | 착지 시점 HEAD 에서 통과. `battle_boot_warmup_sample_labels.gd:23-24` 가 여전히 `19: "19_initialize_battle"` / `20: "20_first_redraw"` 를 갖는다 |

**축 8(의존 폐포 HEAD 검사)** 도 함께 돌렸다. `checked=187 missing=0`. `db7080ba7` 이 수리한 계열의 재발 없음.

### 5.2 본 트리 WIP 보존

더티 8파일 전부 보존했다. 7건은 3-way 병합 clean, 1건은 수동 판정.

| 파일 | 처리 |
|---|---|
| `ui/main_menu_scene.gd` | **충돌 1건 수동 해소.** S4 의 `if not _resume_selected:` 가드를 로고 스킵 호출에 유지하고, WIP 의 `character_select_change_pending = false` 무조건 초기화는 가드 **밖**에 둔다. 둘 다 살아 있다 |
| 나머지 7건 | `git merge-file` 3-way clean |

커밋 블롭은 부모+후보만 담았다. WIP 는 작업본에만 남아 있고 착지 커밋에 딸려가지 않았다.

### 5.3 게이트

| 게이트 | 결과 |
|---|---|
| focused 스모크 (불씨 OFF) | `Smoke summary: PASS=5 FAIL=0 TOTAL=5` · `All Godot smoke tests passed.` |
| focused 스모크 (불씨 ON) | 동일 |
| warning scan (`res://` 7경로) | `checked 7/7` · `Godot warning scan passed with no GDScript warnings.` |
| 헤드리스 로드 | `graceful headless shutdown complete` · `Godot headless load check passed.` · exit 0 |

첫 스모크 시도는 관제탑 자체 가드가 `LANE BUSY - skip`(exit 1) 을 냈다. **측정 오염이 아니라 차단**이며, 레인이 비고 나서 재실행한 결과가 위 표다.

### 5.4 ★관제탑 자체 정정 — 없는 차단을 근거로 세웠다

§4 말미에 "착지 대기 사유는 다국어 파일 WIP(1034/138) 하나"라고 적었다. **재보지 않고 위험하다고 단정한 것이고, 그 판단이 S5 까지 함께 세웠다.**

시험 `git merge-file` 은 **clean** 이었다.

```
base 7718 / WIP 8614 / S4 7760 / merged 8656
8656 = 8614 + 42
```

병합본과 WIP 의 차분은 정확히 **42줄, 전부 S4 가 더한 문구**였다. 겹치는 구간이 없다.

**규율:** 크기만 보고 병합을 차단하지 않는다. 차단 전에 시험 3-way 를 돌리고 그 수치를 근거로 댄다.

### 5.5 완료 범위 — §2 의 한계 문장 유지

**비전투 안정 경계까지 재개 완료, 전투 진행 재개는 미구현.**

전투 중 강제종료는 여전히 그 전투 이전 경계로 돌아간다. S5 가 붙기 전까지 "전투 진행까지 이어하기 완료"로 판정하지 않는다.

S4 가 만든 **durable 대기 영수증**(`_new_receipt` / `_update_receipt` / `get_request_status`)은 씰로 계약만 봉인돼 있고 소비자가 없다. **S5 가 그 소비자다.**

### 5.6 남은 상태

- **S5 선행 조건 해소.** Codex 가 인용한 "S4 미착지" 차단이 풀렸다. 기준 SHA = `23dbaac5d`
- 전시 플래그·F10 저장 폐기 배선(결정 3)은 아직 지시문 미발행
- 선재 유지: 본 트리 Ponk 단언(미커밋 `stage4_map_state.gd`), inventory 누락 7건, `battle_fx_scope_contract_smoke.gd` 미착지
