# 지시문 S12 — 지도 경계 재개가 런 중 장착한 초식을 잃는다 (Codex)

발행: 관제탑 2026-09-14. **사용자 실플레이 결함.** 기준은 발행 시점 최신 HEAD.

선행: [S4 판정](tower_run_autosave_s4_review_verdict.md), [S5 지시문 §4](tower_run_autosave_s5_combat_checkpoint_codex_directive.md), [S11 판정](tower_run_autosave_s11_review_verdict.md).

---

## 0. 사용자 보고

> 저장했다가 불러오기하면 초식 슬롯에 게임에서 획득한 초식이 없고, 뜬금없이 무공 슬롯에 내 초식이 포함되어 있는 버그가 있음(능력치나 아이템은 보존되어 있음). 그 초식은 실제로 발동도 안 됨. 이런 버그가 가끔 걸리더라.

캡처: 세린(viper), 장착 초식 = 기본 3종(선풍각·무영발·월영참) + 빈 슬롯 2, 무공 줄 끝에 **비급** 메달(`+` 배지). 인게임 HUD 도 초식 구슬 3개 + 빈 2개.

## 1. 관제탑이 특정한 원인 — 두 재개 경로의 비대칭

| 재개 경로 | `<char>_skill_config.equipped_skills` |
|---|---|
| **전투 체크포인트(S5)** | `tower_combat_owner_checkpoint.gd:116` manifest 가 `equipped_skills`(commando 는 `equipped_permanent`)·`item_skill_slot_bonus` 를 **저장·복원** |
| **지도 경계(S4)** | 흐름 스냅샷에 **없음.** `tower_ascent_flow_snapshot_progress.gd:632` 는 `fallen_monk_skill_config_snapshot`(타락승 노드 전용)만 담는다 |

### 1.1 왜 비급이 무공 줄에 뜨고 초식은 안 도는가

- 비급 획득 시 `runtime_perk_unlock_choice_apply.gd:69-75` 가 퍽을 올리고 **`skill_config.unlock_and_equip_skill(unlocked_skill)`** 로 초식을 장착한다(`runtime_perk_unlock_swap_flow.gd:694`·`runtime_perk_level_side_effects.gd:200` 도 같은 소유자).
- 지도 경계 복원 `_restore_runtime_perk_build_state`(`flow_economy_progress.gd:1914`) → `runtime_perk_state.apply_unlock_save_snapshot`(`:1670`) 은 **퍽 소유·레벨만 되돌리고 `unlock_and_equip_skill` 을 부르지 않는다.**
- 결과: 무공 줄에는 비급이 "소유"로 뜨고(`unlocks_skill` 표시), `equipped_skills` 는 캐릭터 기본값이라 초식 슬롯에 없고 발동도 없다.

### 1.2 "가끔"의 정체

마지막 저장이 **전투 체크포인트면 살고, 지도 경계면 잃는다.** 강제종료 시점이 어디였느냐의 차이다. 타락승 노드는 자기 스냅샷이 따로 있어 그 노드 직후 재개만 우연히 맞는다.

## 규율

- 격리 브랜치 `codex/autosave-s12-equipped-chosik-20260914`. **본 트리 편집·통합·푸시 금지.** 반송이어도 브랜치에는 커밋하라.
- 레인 가드 준수. 커밋 직전 `D:/tmp/stutter_audit_0902/LANE_BUSY.flag` 확인. 커밋 메시지는 파일로 `-F <경로>`.
- **새 격리 트리 금지.** `D:/codex_tmp/bosspong_autosave_s10_20260913`(S9 까지 착지, 미잠금) 재사용. 본 트리 HEAD 에서 갈라라.

---

## 2. ★처방 — 부작용 재생이 아니라 데이터 보존

**A. 지도 경계 스냅샷이 캐릭터 초식 장착 상태를 데이터로 담는다.**

- S5 의 `Owners.schema(stage, character)` 가 이미 캐릭터별 slice 를 정의한다(`<prefix>_skill_config`: `equipped_skills`|`equipped_permanent`·`runtime_cooldown_multiplier`·`item_cooldown_multiplier`·`item_skill_slot_bonus`, commando 는 `commando_weapon_controller` 까지). **그 slice 를 재사용**해 `build_state` 에 담아라. 새 manifest 를 발명하지 마라.
- 복원 순서: **퍽 스냅샷 적용(`apply_unlock_save_snapshot`) → 초식 장착 상태 설치.** 반대로 하면 퍽 적용의 동기화가 장착을 덮을 수 있다.
- **`unlock_and_equip_skill` 을 복원에서 재호출하지 마라.** 순서·슬롯·타락승 교체 이력이 달라진다. S5 §4 의 원칙("이미 소비한 선택은 보존, 재계산 금지")과 같다.

**B. 타락승 스냅샷과의 관계를 정리하라.** `fallen_monk_skill_config_snapshot` 이 같은 owner 를 만진다. 둘 다 있을 때 **어느 것이 진실인지** 정하고 이중 적용을 막아라. 관제탑 권고: 일반 장착 상태가 정본이고 타락승 스냅샷은 그 노드의 미완료 교환 복원용으로만.

**C. 스키마.** `build_state` 에 키를 **추가**하는 형태로. 키가 없는 옛 저장은 **현재 장착을 유지**(지금 동작)한다. 저장 스키마 버전을 올릴 필요가 있는지 판정하고 근거를 적어라(S1 정책 8~12 수용·MF-C v12 참조).

## 3. 범위

**만들지 않는 것.** 하나라도 손대면 반송이다.

- 비급·초식 획득 로직, 퍽 카탈로그, 타락승 교환 로직 자체.
- S5 체크포인트의 manifest(이미 옳다). **재사용만.**
- `stable_boundary` 목록, S1 store·codec 디스크 계약.
- HUD 표시(무공 줄의 비급 메달은 장착이 복원되면 정상 표시가 된다 — 그래도 캡처로 확인하라).

## 4. 씰

공허 GREEN 금지. 단언 수·실패 배열·실제 종료 코드. 불씨 off/on 양쪽. **캐릭터 5종**(smasher·viper·commando·blacksmith·optimus) 전부.

| 씰 | 양성 | 역레그 |
|---|---|---|
| **지도 경계 왕복** | 비급으로 초식 하나를 배운 뒤 NODE_MODAL 저장 → **새 프로세스** 복원 → `equipped_skills` 동일·초식 슬롯에 표시·**실제 발동** | 장착 상태를 빼면 기본 셋으로 돌아가 RED |
| 두 경로 동일 | 같은 상태를 전투 체크포인트로 저장·복원한 결과와 **`skill_config` 스냅샷이 동일** | 어느 한쪽이 다르면 RED |
| 순서 | 퍽 적용 → 장착 설치 | 뒤집으면 장착이 덮여 RED |
| 재생 금지 | 복원이 `unlock_and_equip_skill` 을 부르지 않는다(호출 계수 0) | 부르면 RED |
| 타락승 공존 | 타락승 교환 직후 저장·복원에서 이중 적용 없음 | 이중 적용 시 슬롯 중복 RED |
| 옛 저장 | 키 없는 v11/v12 파일이 현재 장착을 유지하며 열린다 | 거절하거나 비우면 RED |
| commando | `equipped_permanent`·무기 컨트롤러가 같은 규칙 | 빠지면 RED |

## 5. 표준 게이트

focused 스모크(래퍼 exit·terminal 줄), 헤드리스 로드, 접촉 경로 warning scan(`-Paths` 는 **`res://` 형태**), `git diff --check`, CI/pre-push 등재·락스텝. **자동저장 형제 씰**(S0a·S1·S3·S4·S5·S6·S7·S9·S10·S11) 재실행. **씰 검증은 본 트리 `D:/main/bosspong/godot` 에서 표준 래퍼·기본 타임아웃으로**(S11 씰 사고 참조).

**캐릭터 정보창은 가시 작업이다.** 재개 뒤 초식 슬롯에 배운 초식이 있고 무공 줄이 정상인 것을 **실창 Vulkan 캡처**로 확인하라.

## 6. ★생산 전제를 나열하라

신규 씰이 고정하는 전제를 전부 나열하라. 캐릭터 기본 초식 목록을 고정한다면 그 값과 출처를 명시하라. 관제탑이 착지 시점 HEAD 에서 재검사한다.

## 7. 보고

1. `build_state` 에 담은 키와 S5 slice 재사용 방식.
2. 복원 순서와 타락승 스냅샷과의 우선 규칙.
3. 스키마 판정.
4. 씰 표(양성·역레그 실제 줄), 불씨 off/on, 캐릭터 5종.
5. 실창 캡처.
6. §6 생산 전제 목록.
7. 선재 RED 분리(S3 팬아웃 41건은 fb25 B 선재).
8. 브랜치 tip 과 접촉 경로 전체.
9. **범위 밖으로 판단해 하지 않은 것.**
