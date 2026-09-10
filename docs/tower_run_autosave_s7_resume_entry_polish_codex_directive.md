# 지시문 S7 — 재개 진입 로고·BGM 결함 수리 (Codex)

발행: 관제탑 2026-09-11. **사용자 실플레이에서 관측된 결함 2건이다.** 기준은 발행 시점 최신 HEAD.

선행: [S4 판정](tower_run_autosave_s4_review_verdict.md), [설계 rev2](tower_run_autosave_resume_design_rev2.md).

---

## 0. 사용자 보고

> 1. 메인화면에서 이어하기를 누르면 잠깐 제일 처음 게임 시작할 때 게임 로고 화면이 한 번 더 나타나는 게 어색함
> 2. 이어하기로 게임이 불러와졌을 때 이전 메인화면의 BGM이 꺼지지 않고 계속 재생되어 인게임 BGM과 중복되어 재생되는 경우가 있음

**둘 다 S4 재개 경로의 결함이다.** 관제탑이 원인을 특정했다.

## 규율

- 격리 브랜치 `codex/autosave-s7-resume-entry-polish-20260911`. **본 트리 편집·통합·푸시 금지.** 반송이어도 브랜치에는 커밋하라.
- 레인 가드 준수. 커밋 직전 `D:/tmp/stutter_audit_0902/LANE_BUSY.flag` 확인. 커밋 메시지는 파일로 `-F <경로>`.
- **S5·S6 브랜치와 독립이다.** 본 트리 HEAD 에서 갈라져라.

---

## 1. 결함 1 — 재개만 펭귄 로고를 건너뛰지 않는다

`skip_battle_logo_once` 는 `battle_scene_ready_lifecycle.gd:23-27` 에서 `penguin_logo_intro.begin()` 을 가르는 플래그다.

```gdscript
if not startup._consume_skip_battle_logo_once(owner):
    var logo_intro: Object = startup._get_module(module_getter, "penguin_logo_intro")
    if logo_intro != null and logo_intro.has_method("begin") and bool(logo_intro.begin(owner)):
```

**설정하는 쪽이 재개만 뺐다.**

```gdscript
# godot/scripts/ui/main_menu_scene.gd:604-606
func _start_character_select_entry_transition() -> void:
    if not _resume_selected:
        _request_skip_battle_logo_once()
```

새 게임 시작은 건너뛰고, 온라인 매치도 건너뛰고(`game_selection_state.gd:204`), **이어하기만 로고를 다시 본다.** 일관성이 없고 사용자가 어색하다고 보고했다.

### 1.1 순서 주의

`_on_start_pressed` 계열에서 `run_entry.install(...)` 이 **먼저** 돌고(`main_menu_scene.gd:354`), 그 안의 `tower_ascent_resume_entry.gd:67` 이 `consume_skip_battle_logo_once()` 로 **플래그를 지운다.** `_start_character_select_entry_transition()` 은 그 뒤(`:360`)다.

**따라서 요청을 install 뒤에 두면 살아남는다.** install 안의 consume 은 낡은 플래그 정규화 목적이니 그대로 두고, 요청 시점만 바로잡아라. 같은 함수 안이라도 순서를 확인하고 고쳐라.

### 1.2 요구

- **이어하기도 펭귄 로고를 건너뛴다.**
- 정상 새 게임·온라인 매치의 기존 동작은 불변.
- 재개가 **실패해 폴백**할 때 플래그가 잘못 남아 다음 진입의 로고를 삼키지 않게 하라. `run_entry.fail()`·`fallback_once()` 경로를 확인하라.

---

## 2. ★결함 2 — 재개 분기가 형제 분기의 메뉴 BGM 해제를 상속하지 않았다

**이쪽이 더 중요하다.**

메뉴 BGM(조선의 달북)은 씬 전환에서 끊지 않고 `/root` 상주 플레이어로 승격된다. 해제 소유자가 따로 있다.

```
main_menu_scene.gd:398-402   # 메뉴 BGM은 여기서 끊지 않는다 ... start_battle_bgm 이 해제한다
```

`battle_scene_stage_intro_flow_lifecycle.gd` 의 **새 런 분기**는 그것을 정확히 지킨다.

```gdscript
# :77-81
if match_flow != null and bool(match_flow.try_start_tower_new_run_map(registry, owner)):
    flow.set("_stage_landing_intro_started", true)
    # 새 런의 노드맵 BGM이 이 진입에서 켜진다. 메뉴 흐름 BGM(조선의
    # 달북) /root 상주 플레이어를 여기서 해제하지 않으면 두 곡이
    # 겹쳐 들린다. 진입이 거부되면(재시도 경로) 해제하지 않는다.
    _release_menu_flow_bgm(owner)
```

**S4 가 그 위에 붙인 재개 분기에는 그 해제가 없다.**

```gdscript
# :29-36
if resume_entry != null:
    var resume_driver: Object = _get_module(module_getter, "battle_scene_match_flow_driver")
    if resume_driver != null:
        resume_driver.try_start_tower_resume(registry, owner)
    if int(resume_entry.activation_count) > 0 or str(resume_entry.state) == "failed":
        flow.set("_stage_landing_intro_started", true)
    _queue_redraw(owner)
    return          # ← start_battle_bgm 에 닿지 않는다
```

`return` 이 `start_battle_bgm`(`:102`, `:169`)보다 위에 있다. **재개는 해제 소유자 둘 중 어느 쪽에도 닿지 않는다.** 그래서 메뉴 BGM 이 살아남아 재개한 노드맵·전투 BGM 과 겹친다.

**형제 분기의 주석이 이 증상을 그대로 예언하고 있다.** 새 진입점이 형제의 훅을 상속하지 않는 GRT-058 계열이고, 표시만 착지하고 소유 계약을 못 가져온 GRT-031 계열이다.

### 2.1 요구

1. **재개 분기도 메뉴 흐름 BGM 을 해제한다.**
2. **해제 시점은 재개한 화면의 BGM 이 실제로 켜지는 시점**이다. 분기 진입만으로 끄면 무음 구간이 생긴다.
3. **활성화에 실패했거나 재시도 중이면 해제하지 마라.** 형제 분기가 명시한 규칙("진입이 거부되면 해제하지 않는다")을 그대로 따른다.
4. 재개 목적지에 따라 켜지는 BGM 이 다르다. **노드맵 재개와 전투 재개, 그리고 실패 폴백을 각각 판정하고 보고하라.** 한 경로만 고치고 끝내지 마라.
5. `_battle_bgm_started` 래치와 이중 시작 금지 계약을 깨지 마라. `start_battle_bgm` 은 1회 계약이다.

---

## 3. 범위

**만드는 것:** 위 두 결함의 수리와 그 씰.

**만들지 않는 것.** 하나라도 손대면 반송이다.

- 전투 득점 체크포인트(S5), 런 종료 폐기(S6). 별도 브랜치다.
- 전시 플래그·F10 배선.
- 메뉴 BGM 곡·믹스·덕킹 커브의 재튜닝. **해제 시점만 고친다.**
- 펭귄 로고 연출 자체의 변경. **건너뛰기 여부만 고친다.**
- `export_snapshot()` 의 `stable_boundary` 목록.

## 4. 씰

공허 GREEN 금지. 단언 수·실패 배열·실제 종료 코드. 불씨 off/on 양쪽.

| 씰 | 양성 | 역레그 |
|---|---|---|
| **재개 로고 생략** | 이어하기 진입이 `penguin_logo_intro.begin()` 을 **부르지 않는다** | 가드를 되돌리면 로고가 시작돼 RED |
| 새 게임 불변 | 새 게임·온라인 매치의 기존 로고 동작이 그대로 | 회귀하면 RED |
| 폴백 플래그 | 재개 실패 폴백 뒤 다음 진입의 로고 동작이 정상 | 플래그가 남아 로고를 삼키면 RED |
| **재개 BGM 단일** | 재개 활성화 뒤 `/root` 상주 메뉴 BGM 플레이어가 **해제돼 있다** | 해제를 빼면 살아남아 RED |
| 목적지별 | 노드맵 재개·전투 재개 **양쪽** 모두 해제 | 한쪽만 고치면 다른 쪽이 RED |
| 실패 시 미해제 | 활성화 거부·재시도 구간에서는 **해제하지 않는다** | 무조건 해제로 바꾸면 무음이 검출돼 RED |
| 이중 시작 금지 | `_battle_bgm_started` 1회 계약 유지 | 두 번 시작하면 RED |

**BGM 은 구조로만 판정하기 쉽다.** 플래그가 아니라 **실제 플레이어 노드의 존재·재생 상태**를 단언하라. 살아 있는 `/root` 상주 플레이어를 이름으로 찾아 확인하는 축이 필요하다.

## 5. 표준 게이트

focused 스모크(래퍼 exit·terminal 줄), 헤드리스 로드, 접촉 경로 warning scan(`-Paths` 는 **`res://` 형태**), `git diff --check`, CI/pre-push 등록·락스텝.

**로고는 가시 작업이다.** 이어하기 진입에서 펭귄 로고가 뜨지 않는 것을 **실창 Vulkan 캡처**로 확인하라. 구조 GREEN 은 픽셀 GREEN 이 아니다.

**BGM 은 청감 항목이다.** 헤드리스 단언으로 계약을 봉인하되, 실제 1판에서 겹침이 사라졌는지 확인하고 보고하라. 확인하지 못했으면 그렇게 적어라.

## 6. ★생산 전제를 나열하라

S3~S6 과 동일하다. 신규 씰이 생산 상태에 대해 고정하는 전제를 전부 나열하라. 가능하면 값을 박지 말고 생산 상수·resolver 에서 유도하라. 관제탑이 착지 시점 HEAD 에서 재검사한다.

## 7. 보고

1. 로고 플래그를 세운 정확한 지점과 `install()` 의 consume 과의 순서.
2. 메뉴 BGM 해제를 건 지점과 그렇게 고른 이유.
3. **노드맵 재개·전투 재개·실패 폴백 세 경로의 개별 판정.**
4. `_battle_bgm_started` 1회 계약 보존 근거.
5. 씰 표(양성·역레그 실제 줄), 불씨 off/on.
6. **실창 Vulkan 캡처**와 청감 확인 여부.
7. §6 생산 전제 목록.
8. 선재 RED 분리. **본 트리 Ponk 단언은 미커밋 `stage4_map_state.gd` 발 선재다.**
9. 브랜치 tip 과 접촉 경로 전체.
10. **범위 밖으로 판단해 하지 않은 것.**
