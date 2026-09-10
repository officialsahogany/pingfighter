# S5 rev2 검수 판정 — 보완 수용, 신규 결함 1건으로 착지 보류 (관제탑)

작성: 관제탑 2026-09-11. 대상 브랜치 `codex/autosave-s5-combat-checkpoint-20260910`, tip **`275605d6e`**(코드·씰 tip `a3ca76777`). 기준 `23dbaac5d`.

선행: [S5 1차 판정](tower_run_autosave_s5_review_verdict.md), [rev2 지시문](tower_run_autosave_s5_rev2_codex_directive.md), [rev2 보고서](tower_run_autosave_s5_rev2_codex_report.md).

---

## 0. ★관제탑 자체 정정 — 1차 판정 §5 는 틀렸다

1차 판정에서 "stage 8 owner 는 등록돼 있다"고 단정했다. **후보가 반증했고 후보가 옳다.**

```
git show HEAD:.../gameplay_stage_module_catalog.gd  | grep -c stage8_minotaur_state  → 0
git show 23dbaac5d:.../gameplay_stage_module_catalog.gd | grep -c stage8_minotaur_state → 0
워킹 카피                                            | grep -c stage8_minotaur_state  → 2
```

**관제탑이 본 것은 본 트리의 미커밋 WIP 였다.** 그 파일은 `M` 이고 scoped diff 가 +30/-2 이며 그 안에 stage 8 모듈 등록 일곱 개가 들어 있다. HEAD 에도 기준에도 없다.

`reference_directive_target_may_be_main_tree_wip` 에 기록된 함정을 관제탑이 그대로 밟았다. **판정 검색은 `git show <기준>:<경로>` 로 한다.** grep 은 워킹 카피를 본다.

**살아남는 부분은 있다.** `floor_08_minotaur` 의 `STATUS_PORTED` 와 manifest 8필드는 HEAD 에 실재한다(관제탑이 `git show HEAD:` 로 재확인). 그래서 결론은 뒤집히지 않고 **더 선명해진다.**

- 8층은 도달 가능한 생산 층이다.
- 그 owner 는 HEAD 에 등록돼 있지 않다.
- 후보가 실제 registry 로 capture 해 `S5_STAGE8 capture_complete=false registry_present=false` 를 얻었다.
- **rev2 이전이라면 그 자리에서 무한 정지였다.** rev2 §1 이 그것을 유한 실패 화면으로 바꿨다.

후보가 "필드 부재가 아니라 registry 등록 부재"라고 이유를 정확히 지목했고, WIP 를 끌어오지 않은 판단도 옳다.

---

## 1. rev2 여섯 항목 — 관제탑이 코드로 확인

| 요구 | 확인 |
|---|---|
| **§1 유한·관측 가능** | `WAIT_BUDGET_USEC := 10000000`. `poll_wait()` 이 마감을 넘기면 `wait_state="failed"`. `retry_wait()`·`continue_without_save()` 두 선택. `continue_without_save` 는 `_checkpoint`·receipt·coordinator 작업을 **버리지 않고** dirty 를 유지한다. 실패를 성공으로 바꾸지 않았다 |
| §1 문구 | `battle_ui_localization.gd` 에 **한국어 키 + 6로케일 = 7언어** 5키. 엠대시 없음, 말줄임 `..`. 기존 카탈로그 구조 그대로 |
| §1 UI | `hwangyeok_unified_button_drawer` 재사용(UI-007), hover/press/focus 상태(UI-001), `clip_contents`, 로딩 step 5 프리웜(GRT-042). 신설 일회성 스타일 없음 |
| **§2 이벤트 COMBAT** | `_event_combat_is_excluded()` 가 `get_event_combat_state()` 가 비어 있지 않고 status 가 `resolved` 가 아니면 거절. **거절을 골랐고 한계를 보고서에 적었다** |
| **§3 stage 8** | 재도출 완료. §0 참조 |
| **§4 `msec`** | `HISTORY_CLOCK_PATHS := ["ember_history", "run_state/ember_history"]` 두 경로의 event `msec` 만 0. 이름 기반 전역 재귀 폐기. `wait_history` 역레그가 무관한 `msec` 를 지우면 RED |
| **§5 오귀속** | 정정 완료. fog PNG 는 기준 이후 드리프트 산물 |
| **§6 tip 전 게이트** | 코드 tip `a3ca76777` 에서 양성 2·역레그 34 재실행. 이전 PASS 전용 없음 |

### 1.1 후보가 지시문 밖에서 잡은 것

**한국어 폰트가 `保存` 을 빈 윤곽으로 매핑한다.** `has_char()` 는 참을 돌려주므로 단순 fallback 검사로는 안 잡힌다. 후보가 실제 glyph contour 수를 세서 발견하고 로케일 폰트 경로를 붙였다. **자산은 건드리지 않았다.**

`reference_godot_ui_font_glyph_spacing`·`feedback_godot_explicit_nanum_drops_cjk` 계열의 실사례이며 **지시문이 요구하지 않은 발견**이다.

### 1.2 증거 처신

wrapper 통과 뒤에도 **직접 이미지를 열어** 중국어·일본어 빈 글자를 발견하고 `a3ca76777` 로 수리한 뒤 `final_*` 중간 실행을 최종 증거에서 뺐다. 로그 디렉터리 경합으로 난 `sealed_1_export.log` 의 wrapper 1 을 단언 RED 로 세지 않고 원본을 보존한 채 재실행했다.

**공허 GREEN 을 피하는 처신이다.** 구조 GREEN 이 픽셀 GREEN 이 아니라는 것을 스스로 적용했다.

---

## 2. ★신규 결함 — 오버레이가 정상 경로에서 매 득점마다 입력을 삼킨다

**착지를 보류하는 유일한 사유다.**

`tower_combat_save_overlay.gd` 는 이렇게 서 있다.

```gdscript
size = Vector2(760, 750)          # 전체 캔버스
mouse_filter = Control.MOUSE_FILTER_STOP
focus_mode = Control.FOCUS_ALL
z_index = 4096
...
func _unhandled_input(_event: InputEvent) -> void:
    if visible: get_viewport().set_input_as_handled()
```

그리고 가시성은 **실패 때만이 아니다.**

```gdscript
visible = gate.wait_state in ["waiting", "failed"]
```

`waiting` 은 **accepted 득점마다** 시작된다. 즉 정상 저장이 1초 안에 끝나는 평범한 한 점에서도, 스코어보드 hold 내내 오버레이가 서 있다.

### 2.1 왜 이것이 문제인가

`prepare()` 가 `owner.add_child(overlay)` 로 **전투 씬의 직계 자식**으로 붙인다. Godot 의 `_unhandled_input` 은 자식이 먼저 받는다. 그 아래에 있는 것이 이것이다.

```
battle_scene_shell.gd:246  func _unhandled_input(event) -> ... input_controller.handle_unhandled_input(...)
```

**전투 입력의 생산 진입점이다.** 별점 수집, 공 스폰 인트로 개시, 스킬·커맨드 입력이 전부 이 디스패치를 지난다.

- 매 득점마다 약 1.75초 동안 그 입력이 **컨트롤러에 닿기 전에 소비된다.**
- GRT-050 이 요구하는 "버릴지 미룰지의 선언"이 없다. `_unhandled_input` 단계 소비는 **미룸이 아니라 버림**이다.
- `_draw()` 는 `failed` 일 때만 어둠막과 패널을 그린다. **`waiting` 구간에는 화면에 거의 아무것도 없으면서 전체 캔버스 입력을 막는다.** 보이지 않는 전면 차단막이다.

### 2.2 씰이 못 잡는 이유

`wait_normal_surface` 역레그는 "정상 durable 경로에 **실패 화면**이 뜨면 RED"다. 오버레이가 `waiting` 으로 서서 입력을 먹는 것은 실패 화면이 아니므로 그 씰을 통과한다. **축이 다르다.**

### 2.3 요구

1. **`waiting` 구간에서 입력을 소비하지 마라.** 실패 화면처럼 선택을 받아야 하는 상태에서만 차단한다.
2. 저장 중 표시는 입력을 막지 않는 형태여야 한다. `mouse_filter`·`focus`·`_unhandled_input` 을 상태별로 가른다.
3. **차단이 필요한 상태에서는 GRT-058 계약을 지켜라.** 새 물리차단 진입점은 형제 모달의 훅을 상속하지 않는다. 쿨다운·발동창 pause/resume 과 루프 오디오 정지(GRT-034)를 실제 진입점에서 다뤄라. 실패 화면은 플레이어가 누를 때까지 **무한히 머문다.**
4. **씰을 축에 맞춰라.** 정상 득점 경계에서 생산 입력 컨트롤러가 **입력을 받는다**를 단언하라. 오버레이를 항상 차단으로 되돌리면 RED 여야 한다.

**관제탑은 이것을 실행으로 확인하지 않았다. 코드 경로 판독이다.** 그렇지 않다면 근거로 반증하라.

---

## 3. 성능

capture 비용과 `performance_accepted=false` 는 1차 판정 §8 그대로다. 10초 예산은 정상 경로가 닿지 않는 값이고 후보가 "모든 장치의 최대 저장 시간을 보장하는 수치가 아니다"라고 한계를 명시했다. **관제탑도 승인하지 않는다.** 미승인 항목으로 남긴다.

## 4. 드리프트

후보 기준 `23dbaac5d`, 현재 본 트리 `9c44dfecf`. 접촉 24경로 중 코드 충돌 0, 겹치는 문서 2건은 절 추가형이다. **§2 만 해소되면 착지 가능하다.**

`godot/scripts/resources/gameplay_stage_module_catalog.gd` 의 stage 8 등록 WIP 는 **이 배치의 착지 대상이 아니다.** 소유자가 따로 착지할 대상이며, 착지되면 8층 CP 저장이 살아나므로 그 시점에 재검사한다.

## 5. 재제출 요구

**§2 하나다.** 나머지는 관제탑이 코드로 확인했으니 다시 하지 않아도 된다.

§2 수정 뒤 접촉 경로의 씰과 실창 Vulkan 만 재실행하고, 무관한 레그의 이전 PASS 는 그대로 인용해도 된다. **입력 축 씰은 새로 필요하다.**
