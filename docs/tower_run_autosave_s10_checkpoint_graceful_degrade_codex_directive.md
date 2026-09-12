# 지시문 S10 — 전투 체크포인트의 우아한 실패와 종료 대기 (Codex)

발행: 관제탑 2026-09-13. **사용자 실플레이 로그에서 확인된 결함 2건 + 종료 정지.** 기준은 발행 시점 최신 HEAD.

선행: [S5 §2 판정](tower_run_autosave_s5_input_review_verdict.md), [S5 rev2 판정](tower_run_autosave_s5_rev2_review_verdict.md), [S9 지시문](tower_run_autosave_s9_resume_route_serve_codex_directive.md).

---

## 0. 사용자 보고

> 게임을 종료하면 체감상 15초 정도 컴퓨터가 정지되어 버리는데 이것도 자동저장 영향인가

**일부는 그렇다.** 관제탑이 로그로 확인했다. 그리고 그 로그에서 **사용자가 말하지 않은 결함 하나가 더** 나왔다.

## 1. 관제탑이 로그에서 본 것

로그: `user://logs/godot2026-09-13T07.50.32.log` (1,012줄, smasher).

### 1.1 결함 A — 스테이지 2 에서 `stage2_boss_rage_state` 가 없어 매 득점 10초 대기 + 실패창

```
498: TOWER_COMBAT_INCOMPLETE owner=stage2_boss_rage_state
530: TOWER_COMBAT_SAVE_FAILED sequence=2 reason=combat_required_owner_missing budget_usec=10000000
549: TOWER_COMBAT_CONTINUE_UNSAVED sequence=2
582: TOWER_COMBAT_INCOMPLETE owner=stage2_boss_rage_state
608: TOWER_COMBAT_SAVE_FAILED sequence=3 reason=combat_required_owner_missing
849: TOWER_COMBAT_SAVE_FAILED sequence=3 reason=combat_required_owner_missing
850: TOWER_COMBAT_CONTINUE_UNSAVED sequence=3
```

**한 세션에서 실패창이 세 번 떴고 사용자가 두 번 "저장 없이 계속"을 눌렀다.** 스테이지 2, smasher.

`tower_combat_owner_checkpoint.gd` 의 `STAGES[2]` 가 `stage2_boss_rage_state` 를 **무조건 요구**한다. 그런데 스테이지 2 가 그 소유자를 항상 만들지 않는다(`stage_debug_picker.gd:385` 주석이 같은 사실을 이미 적어 두었다). 9/12 의 스테이지 2 보스 복원(악어장군)과 맞물렸을 가능성이 크나, **원인이 무엇이든 "소유자 하나 없음 = 10초 대기 + 대화상자"는 플레이 가능한 동작이 아니다.**

### 1.2 결함 B — 새 전투 레인에서 `validate_combat_encounter` 가 매번 거부 → 재시도 폭주 → 종료 시 4초 정지

```
914: [ResultTexturePrewarm] ... "phase":"loading:smasher:7:dalji"
922: TOWER_SAVE_FAILURE       reason=validate_combat_encounter generation=2212
923: TOWER_SAVE_ASYNC_FAILURE reason=validate_combat_encounter generation=2212
   ... 같은 두 줄이 44회 ...
1012: TOWER_SAVE_DRAIN_TIMEOUT budget_msec=4000 active=0 pending=1 dirty=true
```

`stage=7` 이면서 `dalji` 인 전투는 **9/13 착지한 산적 전투 레인(`63845dfd3`)** 으로 보인다. S5 의 `resolve_encounter` / `validate` 가 이 레인의 encounter 를 만들지 못하거나 거부한다.

핵심은 **거부가 결정적(deterministic)인데 코디네이터가 그것을 일시 실패처럼 재시도한다**는 점이다. 44회 재시도 뒤 종료 시점에 `pending=1 dirty=true` 로 **4초 예산을 전부 태우고** 포기했다. 이 4초는 사용자의 15초 중 자동저장 몫으로 **확정**이다.

### 1.3 종료 15초 중 나머지 11초

**로그로 귀속 불가.** 재시도는 encode 전에 실패하므로 디스크를 치지 않는다. 남는 후보는 씬 teardown(`clear_all` 중 `remove_child` 오류 다수), `ProjectResourceLoader.clear_caches()`, 드라이버 셰이더 캐시 기록이다. **§5 에서 계측한다.**

## 2. 진단 — 둘은 같은 뿌리다

S5 의 owner manifest 와 encounter validator 는 **"이 스테이지엔 이 소유자가 있다", "encounter 는 이 모양이다"를 정적으로 박아 놓았다.** 게임이 하루 만에 그 전제를 벗어났다(보스 복원·새 레인). 관제탑이 1차 판정 §3 에서 지적한 바로 그 취약점이다.

rev2 가 "무한 정지"를 "10초 + 대화상자"로 바꾼 것은 옳았다. 그러나 **그것은 드문 실패를 위한 정책**이다. 스테이지 하나·레인 하나에서 **체계적으로** 나는 실패에 10초 대기를 매 득점마다 거는 것은 안 된다.

## 규율

- 격리 브랜치 `codex/autosave-s10-checkpoint-degrade-20260913`. **본 트리 편집·통합·푸시 금지.** 반송이어도 브랜치에는 커밋하라.
- 레인 가드 준수. 커밋 직전 `D:/tmp/stutter_audit_0902/LANE_BUSY.flag` 확인. 커밋 메시지는 파일로 `-F <경로>`.
- **사용자 실 저장 파일·로그는 읽기만 하라.**

---

## 3. ★요구 1 — 체크포인트 불가는 "건너뛰기"지 "막기"가 아니다

**소유자 누락·encounter 미해결·검증 거부는 이 전투에서 체크포인트를 만들 수 없다는 뜻이지, 다음 서브를 막을 이유가 아니다.**

- `accepted_score` 에서 capture 가 불완전하면 **그 전투의 체크포인트를 포기**하고 `filter_result` 가 결과를 **즉시** 통과시킨다. 대기 없음, 실패창 없음.
- 포기 사실은 **한 번만** 로그로 남긴다(`TOWER_COMBAT_CHECKPOINT_SKIPPED reason=... stage=... variant=...`). 매 득점마다 찍지 마라.
- 포기한 전투에서 강제종료하면 **그 전투 이전 경계로 돌아간다.** S5 이전 동작이다. **보고서에 그렇게 적어라.**
- **실패창은 "만들 수 있는데 쓰기가 안 되는" 경우에만** 남긴다. 디스크 가득·권한 거부처럼 재시도가 의미 있는 경우다.

**결함 A 는 이것으로 플레이 가능해진다.** 스테이지 2 에서 체크포인트가 없더라도 득점이 막히지 않는다.

## 4. ★요구 2 — 결정적 실패는 재시도하지 마라

`validate_*` 계열 거부는 **같은 입력이면 영원히 같은 결과**다. 코디네이터가 그것을 `retrying` 으로 두고 1초마다 다시 넣는 것은 낭비이고, 종료 시 4초를 태우는 원인이다.

- 워커가 **검증 단계에서** 거부한 요청은 `retrying` 이 아니라 **`rejected`(종결)** 로 표시한다. 재시도 대상에서 뺀다.
- **종료 drain 은 `rejected`·불완전 요청을 기다리지 않는다.** 기다릴 것이 없으면 즉시 끝낸다.
- 드레인이 기다리는 것은 **실제로 디스크에 쓰는 중인 워커 하나**뿐이다.

**결함 B 의 4초는 이것으로 0 에 가까워진다.**

## 5. ★요구 3 — 종료 15초를 계측하라

자동저장 4초 외의 11초를 **측정으로 귀속**하라. 추측하지 마라.

- `application_quit_coordinator` 의 단계마다 벽시계를 찍어라: `request_quit` → 오디오 drain → 저장 drain → `_release_current_scene_if_present`(씬 teardown) → `clear_caches` → `tree.quit`.
- **`tree.quit` 이후 프로세스 종료까지**는 Godot 밖이다. 그 구간이 크면 드라이버·OS 몫이라고 **그렇게 적어라.** 게임 코드로 고칠 수 없는 부분을 고쳤다고 하지 마라.
- 계측 결과가 씬 teardown 이면 `clear_all` 의 `remove_child` 오류(로그 `10.50.46` 참조)와 함께 보고하라. 그것은 **이 배치 범위 밖**이며 소유자 통보 대상이다.

## 6. 요구 4 — 산적 레인의 encounter 를 판정하라

`resolve_encounter` 가 산적 레인에 대해 무엇을 돌려주는지, `validate` 가 왜 거부하는지 **정확히** 적어라.

- 그 레인이 체크포인트 대상이어야 하는지는 **관제탑이 정하지 않는다.** 대상이면 encounter 를 올바로 만들고, 아니면 §3 의 "건너뛰기"로 흐르게 하라.
- **어느 쪽이든 재시도 폭주는 없어야 한다.**

## 7. 범위

**만들지 않는 것.** 하나라도 손대면 반송이다.

- `stage2_boss_rage_state` 를 스테이지 2 에서 항상 만들게 하는 수리. **그것은 스테이지 2 소유자 몫이다.** S10 은 없어도 막히지 않게 하는 것이다.
- 산적 레인 자체의 전투 로직.
- 재개 경로 공 물리(S9). 별도 진행 중.
- `stable_boundary` 목록, S1 store·codec 의 디스크 계약.

## 8. 씰

공허 GREEN 금지. 단언 수·실패 배열·실제 종료 코드. 불씨 off/on 양쪽.

| 씰 | 양성 | 역레그 |
|---|---|---|
| **소유자 누락 = 건너뛰기** | 필수 소유자 하나를 뺀 전투에서 득점이 **대기 없이** 다음 서브로 간다 | 막기로 되돌리면 10초 대기가 검출돼 RED |
| 건너뛴 전투의 강제종료 | 그 전투 이전 경계로 재개된다 | 체크포인트가 있는 것처럼 굴면 RED |
| 로그 1회 | 포기 로그가 전투당 1회 | 매 득점마다 찍으면 RED |
| **결정적 거부 = 종결** | 검증 거부 요청이 `rejected` 로 종결, 재시도 0회 | `retrying` 으로 두면 재시도 계수가 올라 RED |
| **종료 drain 즉시** | 종결·불완전 요청만 있을 때 drain 이 **즉시** 끝난다 | 4초를 기다리면 RED |
| 실 쓰기는 기다린다 | 디스크에 쓰는 중인 워커는 예산 안에서 기다린다 | 기다리지 않으면 부분 파일이 검출돼 RED |
| 실패창 보존 | 쓰기 실패(디스크 가득)에서는 여전히 실패창이 뜬다 | 안 뜨면 RED |
| S5 기존 씰 | 전부 GREEN 유지 | 회귀하면 RED |

## 9. 표준 게이트

focused 스모크(래퍼 exit·terminal 줄), 헤드리스 로드, 접촉 경로 warning scan(`-Paths` 는 **`res://` 형태**), `git diff --check`, CI/pre-push 등재·락스텝.

**§5 계측은 실창에서 한다.** 헤드리스 종료는 드라이버 구간이 없다.

## 10. ★생산 전제를 나열하라

신규 씰이 고정하는 전제를 전부 나열하라. **특히 "어느 스테이지에 어느 소유자가 있다"를 다시 박지 마라.** 관제탑이 착지 시점 HEAD 에서 재검사한다.

## 11. 보고

1. §3 건너뛰기의 형태와, 포기한 전투에서 강제종료 시 동작.
2. §4 종결 상태의 형태와 종료 drain 의 새 조건.
3. **§5 계측 표.** 단계별 벽시계와 `tree.quit` 이후 구간.
4. §6 산적 레인 encounter 판정.
5. 씰 표(양성·역레그 실제 줄), 불씨 off/on.
6. §10 생산 전제 목록.
7. 선재 RED 분리. 본 트리 Ponk 단언은 미커밋 `stage4_map_state.gd` 발 선재다. 자동저장 형제 씰 3종은 실플레이 중이면 판정 불가다.
8. 브랜치 tip 과 접촉 경로 전체.
9. **범위 밖으로 판단해 하지 않은 것.** `stage2_boss_rage_state` 의 부재 원인과 소유자를 반드시 적어라.
