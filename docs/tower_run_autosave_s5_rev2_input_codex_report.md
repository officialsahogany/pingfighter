# S5 rev2 §2 재제출: 저장 대기 입력과 실패 모달

작성: Codex, 2026-09-11. 대상 판정은
`tower_run_autosave_s5_rev2_review_verdict.md` **§2 한 건**이다.

**§2 지정 검증 충족. 후보 구현 커밋은 `2c0f066d2bca28171df4ec85326409c3e7e31d97`.**
정상 대기의 생산 입력 전달, 실패 모달의 정지·복구, OFF/ON 역검출,
접촉 warning·load·실창 Vulkan을 확인했다. 추가 실행한 기존 소스 구조 씰
1종의 선재 실패는 별도 RED로 남긴다(§5). 성능 승인은 하지 않았다.

| 구분 | 값 |
|---|---|
| 브랜치 | `codex/autosave-s5-combat-checkpoint-20260910` |
| 격리 트리 | `E:/codex_tmp/bosspong_autosave_s5_23dbaac5d` |
| 직전 tip | `275605d6eddb3d959af702fe04766fd3d802c48d` |
| 이번 구현 | 위 tip의 직접 자식 `2c0f066d2bca28171df4ec85326409c3e7e31d97` |
| 범위 | 런타임 7개 `.gd`, 검사 지원 3개 `.gd`, 소유권 문서 2개 |
| 본 트리 | 읽기만 수행. 편집·통합·착지·푸시 없음 |
| 성능 | `performance_accepted=false` |

## 1. 정상 대기 입력

`tower_combat_save_overlay`의 `waiting`/`idle`은
`MOUSE_FILTER_IGNORE`, `FOCUS_NONE`이다. `_gui_input`과
`_unhandled_input`도 `failed`에서만 소비한다. 저장 중 표시는 유지하며
대기 진입 시 포커스를 잡지 않는다. 실패에서 빠져나갈 때 오버레이와 버튼의
포커스를 해제한다. 전체 화면의 마우스·키보드 차단과 버튼 포커스는
명시적인 실패 선택창에만 남겼다.

기존 receipt, 10초 예산, 재시도, 저장 없이 계속, 결과 1회 해제 정책은
변경하지 않았다. 다른 승인 항목의 수리는 재작업하지 않았다.

## 2. 실패 모달의 생산 경로

`tower_combat_checkpoint_gate._set_wait_state`가 실패 진입·이탈의 정본이다.
여기서 새 `tower_combat_save_modal_lifecycle`을 호출한다.

- 진입: 기존 resume-safety 속도 캡처, 실제 skill tooltip driver의 스킬·아이템
  쿨다운과 발동창·커맨드 시각 정지, `GameplayLoopAudioCleanup.stop_all` 호출.
- 이탈: 해당 정지 소유권을 반납하고 마지막 정지 소유자가 나가면 실제 앵커를
  이동해 복구한다. 다른 모달이 없을 때 기존 resume safety를 무장한다.
- 재시도, 저장 없이 계속, 늦은 실제 durable, 흐름 reset, 씬 teardown을 덮는다.
  reset은 구 gate를 교체하기 전에, overlay의 `_exit_tree`는 owner가 살아 있을 때
  정리한다. 반복 정리는 멱등이며 registry/scene 참조도 끊는다.

정상 대기는 다른 모달을 열 수 있으므로 기존 모달의 pause를 공유하고 임의로
resume하면 안 된다. `battle_scene_skill_tooltip_driver`에 선택적 `lease_id`
인자를 추가했다. 기존 2인자 호출은 기본 소유권 0의 멱등 동작을 유지하고,
저장 실패창은 별도 ID로 정지를 소유한다. 아래 모달 또는 실패창 중 어느 쪽이
먼저 닫혀도 남은 소유자의 정지가 풀리지 않는다.

물리는 `battle_physics_gate_coordinator`에서 실패 상태를 확인해 intro/형제
모달 업데이트보다 먼저 차단한다. 점수판의 soft hold에만 기대지 않는다.
`battle_scene_modal_gate_controller`에도 같은 상태를 연결해 모바일 제어 등
기존 modal 소비자가 실패창을 인식하게 했다. 실패창 자체의 대기 poll과
Coordinator의 비동기 쓰기는 계속 진행한다.

## 3. 새 씰과 실제 관찰

기존 `tower_combat_checkpoint_smoke`의 private write/read/wait 경로에
`tower_combat_save_input_fixture`을 연결했다. CI/pre-push 목록은 변경하지 않았다.

**입력:** 실제 accepted score를 만든 뒤 worker latch로 `waiting`을 유지한다.
실제 Viewport에 F8과 마우스 press/release를 넣는다. 전투 owner의
`_unhandled_input`에서 **실물 `BattleSceneInputController`**와 기존 하위 router를
거쳐 별점 수집 및 공 스폰 시작 callback에 도달한다.

```text
양성 OFF/ON: S5_WAIT_INPUT stars=1 spawn_starts=1 dispatches=5
역레그 OFF/ON: S5_WAIT_INPUT stars=0 spawn_starts=0 dispatches=0
```

역레그는 자식 overlay를 기존의 상시 STOP/FOCUS_ALL/visible 입력 소비 구현으로
바꾼다. 같은 양성 단언 세 개가 실패한다. 입력 컨트롤러를 직접 호출해 통과한
것이 아니다. 하위 intro와 결과 callback은 관측용 fixture이며, 전체 배틀 씬을
사람이 조작한 플레이 검증으로 주장하지 않는다.

**개폐:** 실물 Smasher 스킬 상태·휠 발동창/커맨드 버퍼·active item runtime의
시각을 검사한다. 미래 벽시각에서도 쿨다운이 고정되고, 닫힌 뒤 실제 앵커가
정지 시간만큼 이동하는지 확인한다. 생산 frame controller가 update를 차단하고
다시 허용하는지, 키·외부 클릭이 실패창 아래로 새지 않는지도 검사한다.
loop stop은 실물 cleanup 호출 경로에 둔 관측용 audio owner로 1회 호출을 확인했다.

검사한 종료 경로는 retry, continue, late durable, 아래 모달 먼저 닫기,
실패창 먼저 닫기, teardown, reset의 **7개**다. 하강 중인 공에 대해서도 실물
resume safety의 `ball_vel == Vector2.ZERO`, 점수 차단, 원속 기억을 확인했다.
정지 훅을 제거하는 역레그는 실제 쿨다운/발동창과 중첩 정지 단언을 깨뜨린다.

## 4. 이번 실행 결과와 증거

증거 루트: `E:/tmp/autosave_s5_input_20260911/`.
모든 행은 이번 코드에서 직접 실행한 wrapper의 종료값이다.
역레그의 exit 1은 실패 검출 성공이며 양성 PASS로 바꾸어 적지 않았다.

| 검사 | 실제 결과 | 증거 로그 |
|---|---|---|
| S5 양성 불씨 OFF | exit 0, PASS=1 FAIL=0, 자식 단언 41+158+181=380 | `sealed_positive_0_.log` |
| S5 양성 불씨 ON | exit 0, PASS=1 FAIL=0, 자식 단언 380 | `sealed_positive_1_.log` |
| 상시 입력 차단 역레그 OFF/ON | 각각 exit 1, 입력 단언 3개 검출 | `sealed_positive_0_waiting_input.log`, `sealed_positive_1_waiting_input.log` |
| 실패 정지 훅 제거 역레그 OFF/ON | 각각 exit 1, 실제 타이머·중첩 소유권 단언 검출 | `sealed_positive_0_failure_lifecycle.log`, `sealed_positive_1_failure_lifecycle.log` |
| 접촉 `.gd` warning | exit 0, 10/10, GDScript warning 없음 | `sealed_warning_1_.log` |
| 헤드리스 load | exit 0, graceful shutdown과 passed 확인 | `sealed_load_1_.log` |
| 관련 모달 회귀 4종 | exit 0, PASS=4 FAIL=0 TOTAL=4 | `repaired_modal_1.log` |
| 실창 Vulkan | exit 0, 자식 단언 41+158+198=397, 13장 | `visual_vulkan_1_.log` |

모달 회귀 4종: `active_item_cooldown_modal_pause`,
`battle_scene_frame_controller_modal_loop_audio`, `runtime_perk_skill_cooldown_pause`,
`character_info_skill_cooldown_pause` smoke.

실창 캡처 디렉터리:
`E:/codex_tmp/bosspong_autosave_s5_23dbaac5d/godot/.godot/codex_captures/s5_rev2_22716_20260910175336208`.
760×750에서 waiting, 7언어 실패창, 한국어 idle, 두 버튼 hover/pressed
**13장을 직접 열어 확인**했다. 본문·버튼의 잘림과 CJK 빈 글리프가 없었고,
입력 비차단 여부는 그림이 아닌 위 Viewport 단언으로 확인했다.

`evidence_manifest.json`은 10개 지정 검사 결과, 실행 소스 10개와 PNG 13개의
SHA-256을 담는다. 판정 조건 10/10 충족. manifest SHA-256:

```text
e8c7ace1fa914846e05bed1134d354c071d77af964f29d01b8e84fa3f6e60036
```

검증 뒤 staging 직전 소스 10개의 해시가 manifest와 같음을 확인했다.
`git diff --check`와 exact-path staged diff 검사도 exit 0이었다.
저장 레인 표시를 지우거나 토큰을 주입하지 않았다. 실행에는 저장소의
`-AllowDuringPlay` 가드·BelowNormal·고유 로그 경로 및 자식 실행 전 레인 검사를
사용했다. 레인 가드가 실행과 후보 커밋을 허용했다.

## 5. 초기 실패와 남는 RED

초기 개발 실행 두 번은 새 검사 코드의 typed Array 대입과 active-item getter
이름 오류로 실패했다. 수정 후 재실행했고, 그 실패 로그는 최종 증거에서 제외해
보존했다(`first_positive.log`, `second_positive.log`). 첫 오류로 정리가 끊겨
나온 누수·drain timeout도 최종 양성에서는 재발하지 않았다.

추가 캐릭터 정보창 회귀의 초기 실패 원인은 격리 트리의 LFS 포인터 이미지와
미복원 `.ctex`였다. 후보 HEAD의 LFS SHA-256 및 동일 `.import`를 확인한
원본 12개·파생 캐시 12개, 합계 **8,221,595 bytes**만 격리 트리에 보충했다.
본 트리는 읽기만 했고 에디터/import 실행은 없었다. 복사 영수증은
`hydration.json`, `hydration_sealed_modal_1_.log.json`에 있다. 이 파일들은
커밋 대상에서 제외했다. 동일 코드의 `repaired_modal_1.log`는 4/4 PASS다.

외부 실행 보조 스크립트의 빈 인자·단일 행 배열 처리 오류도 바로잡았다.
`final_*`, `sealed_v_u_l.log`, `sealed_1__.log`, `sealed___.log`는 잘못된
실행 인자의 기록이며 지정 검증 증거로 세지 않는다. Vulkan 증거는 표의
`visual_vulkan_1_.log` 하나다.

**추가 실행한 `tower_ascent_flow_owner_refactor_smoke`는 RED를 유지한다.**
runtime 579줄 > 상한 550 및 기존 eager 선언 위치/개수 검사 등 38개 실패다.
검사 파일·flow state·flow runtime은 `275605d6e`와 내용이 동일하다.
그 기준 Git 객체에 실패한 소스 술어를 다시 적용해 이번 로그의 38개와 정확히
일치함을 확인했다. 증거는 `baseline_source_audit.json`이다.
이는 읽기 전용 소스 대조이며 **기준 Godot 프로세스를 재실행했다는 뜻은 아니다.**
§2 범위 밖인 이 구조 씰과 세 파일을 수리하거나 GREEN으로 기록하지 않았다.

## 6. 이전 증거와 경계

무관 항목의 기존 결과는 `tower_run_autosave_s5_rev2_codex_report.md` §7과
`E:/tmp/autosave_s5_rev2_20260910/evidence_manifest.json`을 이전 증거로 인용한다.
그 전체 역레그 34건·선행 회귀 매트릭스를 이번에 재실행했다고 주장하지 않는다.
당시 승인한 저장 정책·이벤트 배제·시각 정규화·번역/폰트 수리는 재작업하지 않았다.

Stage 8 등록은 여전히 본 트리 WIP의 별도 착지 대상이다. 이번 후보에 가져오지
않았으며 그 등록이나 기존 미봉인 항목을 해결했다고 기록하지 않는다.
성능 실험·독점 성능 수용은 수행하지 않아 `performance_accepted=false`다.

작업 시작 시 본 트리 관찰 HEAD는 `9c44dfecf`, 후반 관찰은 `0fdacc8d1`이었다.
별도 세션의 본 트리 변경을 이 후보에 반영하지 않았다. 이 작업은 격리 후보의
수정·검증·후속 커밋까지만 수행했고 본 트리 WIP에 쓰기, 통합, 푸시는 하지 않았다.
