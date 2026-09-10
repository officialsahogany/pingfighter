# S5 후보 1차 검수 판정 — 조건부 수용, 보완 후 재제출 (관제탑)

작성: 관제탑 2026-09-10. 대상 브랜치 `codex/autosave-s5-combat-checkpoint-20260910`, tip **`41bb2bc05`**(구현 tip `768aeeea6`). 기준 `23dbaac5d`.

선행: [S5 지시문](tower_run_autosave_s5_combat_checkpoint_codex_directive.md), [S4 판정](tower_run_autosave_s4_review_verdict.md), [후보 보고서](tower_run_autosave_s5_combat_checkpoint_codex_report.md).

## 판정 요약

**설계와 구현의 뼈대는 수용한다. 착지는 하지 않는다.**

후보 스스로 "최종 검증 게이트 미충족·착지 승인 상태 아님"이라고 밝혔고 그 판단이 옳다. 관제탑은 거기에 더해 **코드 검수에서 세 건을 새로 찾았다.** 그중 §3 은 실제 플레이에서 관측 가능한 결함이다.

---

## 1. 계약 준수 — 관제탑이 코드로 확인

| 요구 | 확인 |
|---|---|
| 경계 위치 | `match_score_event_controller.gd:114-124`. 취소·부활 조기반환 **아래**, 점수·불씨·퍽·보스 반응·다음 서버·scoreboard·오디오 **뒤** |
| **`current_scene != source` 가드 계승** | `tower_combat_checkpoint_gate.gd:43` `owner.get_tree().current_scene != owner`. S3 가 세운 방어가 형태를 바꿔 살아 있다 |
| `configure_ember_goal` 순서 | 진입 목표 → `force_score` → sync. `order` 역레그가 "복원 점수가 0:3 으로 남는다"를 RED 로 잡는다 |
| 득점 재생 금지 | `score_for()`·`Ember.accept_score()` 미사용. `replay` 역레그가 이중 발동을 잡는다 |
| **기존 export 제한 유지** | `export_persistable_snapshot()` 무접촉. codec 완화는 `combat_live=true` 안쪽에만 걸린다. `export` 역레그가 확장 시 RED |
| 마지막 점 | terminal 이 `UPDATE_RESET_GAME` 으로 나가 승리 연출·패배 정산 소유자로 간다. `terminal` 역레그가 서브 개방을 RED 로 잡는다 |
| 씰 비공허 | 양성 189~201 단언, `failures=[]`. **역레그 20개 전부 wrapper exit 1·engine_errors=0** |
| §0 한계 문장 | 보고서 §11 에 **그대로** 옮겼다. 더 세게 주장하지 않았다 |

필드 전수표는 지시문이 요구한 수준을 넘는다. 보스 일회성·융합·소비 아이템·RNG 를 `{rng_seed, rng_state}` 로 분해한 처리까지 정확하다.

---

## 2. 범위 — 위반 없음

전시 플래그·F10·W1·W2·S0b·불씨 수치·보스 페이즈 정책 전부 무접촉. 접촉 18경로가 보고서 목록과 일치한다.

`_restore_snapshot_without_save` 의 `stable_boundary` 게이트 완화는 **복원 측**이고 CP 봉투가 있을 때만 열린다. 지시문이 금지한 것은 export 제한이므로 위반이 아니다.

---

## 3. ★결함 1 — 저장 실패 시 스코어보드가 무한히 멈춘다

**가장 중요한 지적이다.**

`tower_combat_checkpoint_gate.gd` `filter_result` 는 durable 이 아니면 `0`(`UPDATE_NONE`)을 돌려주고, `scoreboard_state.gd:148-152` 는 그때마다

```gdscript
timer = get_total_duration()
animation_frame = int(floor(timer * 60.0))
return UPDATE_NONE
```

로 타이머를 상한에 **못 박고** 프레임마다 되돌아온다. **어디에도 시간 예산이 없다.**

무한 정지에 빠지는 경로가 셋이다.

| 경로 | 기전 |
|---|---|
| 필수 owner 누락 | `tower_combat_owner_checkpoint.gd:150,156` 이 `{}` 반환 → `complete=false` → `_try_submit` 이 첫 줄에서 영구 early-return → `_receipt` 영영 null → `filter_result` 영구 `0` |
| 기반 durable 부재 | `_try_submit` 이 `previous.run_id` 불일치·빈 스냅샷에서 return. 기반 저장이 영구 실패하면 영구 대기 |
| 쓰기 영구 실패 | 디스크 가득·권한 거부. `state == "retrying"` 이므로 1초 간격으로 **영원히** 재시도 |

**후보도 이것을 알고 있다.** "누락 owner … 닫힌 상태를 유지한다", "영구 실패를 해소하는 별도 저장 오류 UI 는 이 후보에 없다."

### 3.1 왜 이대로는 안 되는가

지시문 §6 은 실패 정책을 후보에게 위임했고 "막는다"는 정당한 선택이다. **관제탑이 반려하는 것은 정책이 아니라 그 정책의 구현 형태다.**

플레이어가 보는 것은 **멈춘 스코어보드 하나뿐이다.** 메시지도, 진행 표시도, 빠져나갈 길도 없다. 크래시와 구별되지 않는다. 유일한 탈출이 강제종료인데, **그 강제종료가 바로 이 게이트가 지키려던 그 한 점을 버린다.** 보호 장치가 자기가 막으려던 피해를 스스로 일으킨다.

### 3.2 요구

1. **경계를 유한하게 만들어라.** durable 대기에 상한을 둔다.
2. **관측 가능하게 만들어라.** 대기 중에는 저장 중임이 보이고, 상한을 넘으면 정지가 아니라 **명시적 실패 상태**가 보여야 한다. 침묵하는 정지는 금지다.
3. 상한 이후의 처리(라운드를 여는가, 실패를 알리고 멈추는가)는 **사용자 결정 안건**으로 올린다. 관제탑 권고는 "저장 실패를 알리고 플레이어가 선택하게 한다"이다. 조용히 여는 것도, 조용히 멈추는 것도 아니다.

---

## 4. ★결함 2 — 이벤트 전투 경계가 새 분기를 타는데 씰이 없다

`tower_ascent_flow_snapshot_progress.gd:332-338` 이 `combat_checkpoint_gate.has_restore()` 일 때 **이벤트 승리 분기보다 먼저 return** 한다. `_prepared` 와 `_prepared_resolution_id` 를 세우지 않는다.

같은 파일 `:256` 은 CP 가 있으면 `has_unresolved_combat()` 요구를 **건너뛴다.**

그런데 `accepted_score` 는 `_phase == 0`(COMBAT)만 본다. **미해결 이벤트 COMBAT 도 phase 0 이다.** 즉 이벤트 전투 도중 득점하면 체크포인트가 생기고, 복원은 위 새 분기로 들어간다.

**이 경계는 S0a 가 명시적으로 허용하고 S4 가 명시적으로 복원하는 경계다.** 그런데 S5 씰 매트릭스 10 레그 어디에도 없다. §8 전제가 "생성된 지도에서 stage1 boss node 선택"이라고 밝힌 대로, 픽스처는 평범한 보스 노드만 쓴다.

**요구:** 둘 중 하나다.

- 이벤트 COMBAT 체크포인트의 왕복 씰을 추가하고, 복원 후 그 이벤트를 승리했을 때 카드·완료 처리가 정상인지 단언한다. 또는
- `accepted_score` 가 미해결 이벤트 COMBAT 을 **명시적으로 거절**하고, 그 거절을 씰로 못 박는다. 이 경우 이벤트 전투는 S5 범위 밖임을 보고서에 적는다.

어느 쪽이든 **판정 없이 지나가서는 안 된다.**

---

## 5. ★결함 3 — §8 stage 8 전제가 실물과 어긋난다

후보 §8 은 이렇게 적었다.

> S4 기준에서 stage8_minotaur_state 스크립트는 있으나 gameplay registry 등록이 없다.

**관제탑이 현재 HEAD 에서 재검사했고 그렇지 않다.**

| 항목 | 실물 |
|---|---|
| 모듈 등록 | `gameplay_stage_module_catalog.gd:592` 에 `stage8_minotaur_state` 가 경로·라벨과 함께 있다 |
| manifest 8필드 | `stage8_minotaur_state.gd:39-56` 에 `boss_special_gauge`·`awakened`·`_has_score_round_generation`·`_last_score_round_generation`·`_awakening_trigger_armed`·`_awakening_intro_pending`·`_awakening_intro_done`·`_rng` 전부 실재 |
| 도달 가능성 | `tower_ascent_boss_registry.gd:86` `floor_08_minotaur` 가 **`STATUS_PORTED`** 다. 12층 탑의 8층이다 |

**이것이 §3 과 맞물려서 중요하다.** stage 8 이 도달 가능한 생산 층인데 그곳에서 capture 가 실패하면, §3 의 무한 정지가 실제 플레이어에게 발생한다.

**요구:** 재도출하라. capture 가 stage 8 에서 실제로 성공하면 §8 전제를 정정하라. 다른 이유로 실패한다면(예: 프레임 deps 빌더가 stage 8 을 배선하지 않음) **그 이유를 정확히 지목**하고, §3 무한 정지와의 관계를 함께 적어라.

---

## 6. 지적 4 — `_clear_history_clocks` 는 이름 기반 전역 변형이다

`tower_combat_checkpoint_gate.gd` 말미의 재귀는 스냅샷 전체를 훑어 **`msec` 라는 이름의 키를 무조건 0 으로 만든다.** 허용목록이 없다.

**현재는 옳다.** 유일한 소비자 `ember_round_presentation.gd:334` 가 `event_msec <= 0` 이면 연출을 재생하지 않으므로, 재개 시 불씨 차감 연출이 다시 뜨지 않는다. 의도한 결과다.

**그러나 취약하다.** 앞으로 flow 스냅샷 어딘가에 의미 있는 `msec` 가 생기면 조용히 0 이 된다. 경고도 없고 씰도 못 잡는다. **명시적 경로 목록으로 바꾸는 편을 권한다.** 반려 사유는 아니다.

---

## 7. 증거 귀속 — 후보의 자기 보고가 정확하다

- 완전 OFF/ON × 11 매트릭스는 **`b7e53fd4f` 이미지**다. 중간 보강분은 ON 201 단언까지 통과했다.
- **tip `768aeeea6` 에는 이전 PASS 를 전용하지 않았다.** 정확한 처신이다.
- 회귀·warning·headless load 는 레인 점유로 미완. `performance_accepted=false`.

**관제탑은 이 귀속을 그대로 받는다.** 재제출 시 tip 이미지에서 전 게이트를 다시 돌려야 한다.

### 7.1 후보가 보고한 선재 RED 중 하나는 격리 트리 산물이다

후보 §9 의 "S4 reader 파싱 오류 = `main_menu_fog_left/right/lower.png` preload 부재"는 **본 트리 결함이 아니다.** 그 세 파일은 기준 `23dbaac5d` **이후** 드리프트(`fb6bf6347` 계열 메인메뉴 배치)에서 추가됐다. 격리 트리가 그 시점에 없었을 뿐이다. 선재 코드 RED 로 세지 마라.

---

## 8. 타이밍

메인 스레드 capture 8.730~13.848 ms. S2 의 안정 경계 스냅샷(3.865~8.739 ms)보다 무겁다. owner 전수 캡처가 얹혔으니 당연하다.

72FPS 예산이 13.9 ms 다. **득점 순간 한 프레임을 통째로 먹을 수 있는 크기다.** 다만 그 순간은 스코어보드 정지 구간이라 체감 위험이 낮다.

후보가 "체감 지연 없음"을 주장하지 않고 baseline 차분 부재를 이유로 `performance_accepted=false` 를 명시한 것은 옳다. **관제탑도 승인하지 않는다.** 이 값은 착지 차단 사유가 아니라 미승인 항목으로 남긴다.

---

## 9. 드리프트

후보 기준 `23dbaac5d`, 현재 본 트리 `8b29f013f`. 사이 7커밋.

접촉 18경로 중 겹치는 것은 **`docs/godot_port_architecture.md`·`docs/godot_module_ownership_ledger.md` 둘뿐**이고 양쪽 다 절 추가형이다. 코드 경로 충돌 0. **착지 자체는 지금도 가능하다.** 막는 것은 §3·§4·§5 와 미완 게이트다.

---

## 10. 재제출 요구 정리

1. **§3** durable 대기를 유한·관측 가능하게. 상한 이후 처리는 사용자 결정으로 올린다.
2. **§4** 이벤트 COMBAT 을 씰로 덮거나 명시적으로 거절.
3. **§5** stage 8 전제 재도출.
4. **§6** `msec` 정규화를 경로 목록으로(권고).
5. tip 이미지에서 OFF/ON 매트릭스·역레그·회귀·warning·headless load 전부 재실행.
6. §7.1 의 선재 RED 오귀속 정정.

**§1·§2 는 다시 하지 않아도 된다.** 관제탑이 코드로 확인했다.
