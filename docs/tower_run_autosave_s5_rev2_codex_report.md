# S5 rev2 후보 보완 보고서

작성: Codex, 2026-09-10. 대상은 같은 격리 브랜치의 `41bb2bc05` 후속 후보다.
구현 및 씰 기준 tip: **`a3ca76777d39e069520cafa4802ee75cedcbf806`**.
**요구한 후보 검증 게이트를 충족했다.** 양성 2건, 역레그 34건의 검출, 선행 회귀
OFF/ON 각 6종, warning·load·Vulkan을 최종 코드에서 확인했다(§7).
**착지·본 트리 편집·통합·푸시는 하지 않았다.**
`performance_accepted=false`를 유지한다.

## 1. 유한 대기, 실패 화면과 두 선택

`tower_combat_checkpoint_gate.gd`에 단조 시계 기준 **10초** 예산을 두었다.
accepted score에서 시작하며 정상 scoreboard hold 1.75초를 포함한다. 기존 관찰의
1초 미만 writer 비용보다 충분히 크되 영구 실패를 방치하지 않는 선택이다.
정상 경로가 예산 안에 끝나는 것을 씰로 확인했다. 모든 장치의 최대 저장 시간을
보장하는 수치는 아니며 독점 성능 승인을 대체하지 않는다.

| 상태·선택 | 실제 동작 |
|---|---|
| 대기 | 점수 경계부터 `저장 중..` 표시. next serve/terminal은 기존 receipt gate를 따른다 |
| 10초 초과 | `저장 실패`와 결과 설명, 두 버튼 표시. owner 누락·기반 durable 부재·writer 지연 모두 같은 유한 경계 |
| 다시 시도 | 10초 예산 재무장. 기존 진행 중 worker를 유지하고 실패 작업은 기존 coordinator retry 사용. 실제 durable 뒤에만 결과를 한 번 해제 |
| 저장 없이 계속 | pending result를 한 번 해제. 미저장 checkpoint·coordinator 작업·receipt를 버리지 않고 성공으로 바꾸지 않음 |
| 늦게 실제 완료 | 실제 receipt가 durable이면 정상 완료로 화면을 닫음. 사용자 선택을 가짜 durable로 기록하지 않음 |

미접수 checkpoint는 Gate의 `is_dirty()`가 소유하고, 접수된 비동기 작업은 기존
Coordinator도 dirty로 유지한다. receipt가 없는 누락 owner/base를 Coordinator가
저장한 것처럼 표현하지 않았다. 후속 점수는 기존 최신 슬롯 정책을 따른다.

화면은 stage-loading step 5에서 생성·prewarm하는
`tower_combat_save_overlay.gd`가 소유한다. score 경계에서는 새 텍스처/폰트를
읽지 않는다. 기존 D2 패널의 측정된 내부 영역과 UI-007 공용 버튼 drawer를 재사용했다.
UI-001 hover 진입/이탈·press를 실제 GUI 입력으로 검증했다. 760×750 canvas에
클립하고 실패 화면에서 입력을 받으며, idle일 때 숨기고 process를 끈다.

기존 `battle_ui_localization.gd`에 다음 **5키 × 7언어(ko/en/zh/ja/es/pt-BR/ru)**를 넣었다.
한국어 기본, 말줄임 `..`, em dash 없음. 긴 버튼 문구는 공용 버튼의 232×50 label
영역에 맞게 20부터 최소 14까지 글자 크기를 줄인다.
한국어는 기존 NanumSquareB, 나머지는 기존 UI의 `ThemeDB.fallback_font` 및 플랫폼
대체 폰트를 사용한다. 한국어 자산 안에 빈 윤곽으로 매핑된 한자가 있어서 단순한
missing-character fallback만으로는 충분하지 않았다. 자산 자체는 수정하지 않았다.

```text
저장 중..
저장 실패
다시 시도
저장 없이 계속
저장 없이 계속하면 기록하지 못한 점수와 소모 상태가 강제종료 후 되돌아갈 수 있습니다.
```

## 2. 신규 씰과 실창 Vulkan 증거

기존 별도 writer/reader OS 프로세스 왕복 뒤에 private user directory의 `wait`
프로세스를 추가했다. 실제 ResumeEntry → Flow → owner 복원 → ScoreEvents → Gate →
Coordinator 경로를 거친다. 최초 timeout은 실제 10초 벽시계와 실제 worker로 검사한다.
워커에는 mutex로 보호한 데이터 latch만 주며 Node나 scene callback을 넘기지 않는다.
7언어 캡처가 끝나고 재시도 버튼을 실제로 누른 다음 latch를 해제한다.
skip·owner/base 누락의 후속 경계는 단조 시계 주입으로 시간을 진행한다.

| 신규 역레그 | RED로 검출할 계약 |
|---|---|
| `wait_timeout` | 예산을 제거하면 정해진 검사 시간 안에 실패 화면이 안 나옴 |
| `wait_retry_twice` | 재시도 후 다음 서브를 두 번 열면 실패 |
| `wait_skip_success` | 미저장 계속을 durable 성공으로 바꾸면 실패 |
| `wait_missing_owner` | owner 누락을 무한 대기로 되돌리면 실패 |
| `wait_normal_surface` | 정상 durable 경로에 실패 화면이 나타나면 실패 |
| `wait_event` | 미해결 이벤트 COMBAT 거절을 제거하면 실패 |
| `wait_history` | 무관한 gameplay `msec`까지 0으로 만들면 실패 |

양성 OFF/ON은 writer 41 / reader 158 / wait 85 / supervisor 13, 총 **297단언**이다.
실제 ON Vulkan은 41 / 158 / 102 / 13, 총 **314단언**, 모든 실패 배열 `[]`,
각 child exit 0, wrapper exit 0이며 다음 terminal을 직접 확인했다.

```text
S5_CHILD_CHECKS mode=wait assertions=102 failures=[] ember=1 reverse=
S5_COMBAT_SUPERVISOR assertions=13 failures=[] ember=1 reverse=
tower_combat_checkpoint_smoke: ok
S5 combat save Vulkan QA passed. captures=13
S5_REV2_WRAPPER_EXIT=0 mode=vulkan ember=1 reverse= wait_reverse=
```

실제 최초 timeout 도달은 OFF `10012818 usec`, ON `10011498 usec`,
Vulkan `10020028 usec`였다(`S5_WAIT_TIMEOUT ... worker_held=true`).
폴링·프레임 스케줄링 오차를 포함해 약 10초에서 실패 화면에 들어갔다.
완료된 뒤 억지로 실패로 만든 양성 검사가 아니다.

최종 캡처 디렉터리:
`E:/codex_tmp/bosspong_autosave_s5_23dbaac5d/godot/.godot/codex_captures/s5_rev2_37088_20260910120008159/`.
`ko_waiting.png`, 7언어 `*_failure.png`, `ko_failure_idle.png`,
`ko_retry_hover.png`, `ko_retry_pressed.png`, `ko_continue_hover.png`,
`ko_continue_pressed.png`의 **13장**이다. 실제 production overlay를 실제 Vulkan
viewport에 올린 캡처다. 바탕 owner는 private fixture의 Node이며 인간이 전체 전투를
플레이한 캡처나 독점 성능 증거로 표현하지 않는다.

7언어의 모든 caption을 TextLine으로 shape한 실제 glyph의 outline도 검사했다.
headless에는 플랫폼 CJK face가 없으므로 5언어 outline 검사를 하고, Vulkan에서는
중국어·일본어까지 검사한다. 기존 한국어 폰트의 `保存`이 빈 outline으로 검출되는
검출 대조도 포함했다. 단순 `has_char()`로 빈 윤곽을 PASS 처리하지 않는다.
outline 조회 API는 [Godot TextServer 문서](https://docs.godotengine.org/en/stable/classes/class_textserver.html#class-textserver-method-font-get-glyph-contours)의 계약을 따른다.

![한국어 실패 화면](../godot/.godot/codex_captures/s5_rev2_37088_20260910120008159/ko_failure_idle.png)
![재시도 press](../godot/.godot/codex_captures/s5_rev2_37088_20260910120008159/ko_retry_pressed.png)
![중국어 glyph](../godot/.godot/codex_captures/s5_rev2_37088_20260910120008159/zh_failure.png)
![일본어 glyph](../godot/.godot/codex_captures/s5_rev2_37088_20260910120008159/ja_failure.png)
![긴 러시아어 문구](../godot/.godot/codex_captures/s5_rev2_37088_20260910120008159/ru_failure.png)

## 3. 이벤트 COMBAT 선택: 명시적 거절

`accepted_score()`가 capture 전에 `_event_combat_is_excluded()`를 호출한다.
`flow.get_event_combat_state()`가 비어 있지 않고 status가 `resolved`가 아니면
`event_combat_checkpoint_out_of_scope`로 false를 반환한다. 기존 current-scene 가드는
그 앞에 유지된다. 씰은 실제 scripted-event owner에 unresolved COMBAT을 설치한 뒤
거절과 coordinator accepted-request 수 불변을 검사한다. 거절을 제거한 전용
Gate subclass가 해당 단언을 RED로 만든다.

**이벤트 전투 중 강제종료는 그 이벤트 전투 이전 경계로 돌아간다.**
이벤트 승리의 카드·completion·보상 프로토콜은 기존 S4가 맡는다. S5가 이벤트
COMBAT checkpoint를 새로 만들거나 그 복원 분기를 승격시키지 않았다.

## 4. Stage 8 재도출

관제탑이 본 `gameplay_stage_module_catalog.gd:592` 등록은 실제로 존재한다.
다만 확인한 대상은 **본 트리의 미커밋 워킹 카피**다. `git show 23dbaac5d:...`
및 이 후보의 catalog에는 `stage8_minotaur_state` 등록이 없다. 해당 경로의
기준 이후 커밋 드리프트는 없었고 main scoped diff는 +30/-2였다.
그 안에 Stage 8 일곱 모듈 등록과 별도 stage4/5 경로 변경이 함께 있다.
그 WIP를 통째로 또는 일부라도 가져오지 않았다.

반면 `floor_08_minotaur`의 **STATUS_PORTED**와
`stage8_minotaur_state.gd`의 manifest 8필드는 기준에도 존재한다.
최종 후보에서 실제 production registry로 capture한 결과:

```text
TOWER_COMBAT_INCOMPLETE owner=stage8_minotaur_state
S5_STAGE8 capture_complete=false registry_present=false
TOWER_COMBAT_SAVE_FAILED sequence=1 reason=combat_required_owner_missing budget_usec=10000000 dirty=true
```

따라서 이 후보에서 실패하는 정확한 이유는 필드 부재가 아니라 **필수 owner의
registry 등록 부재**다. rev2 §1을 통해 무한 정지 대신 제한 시간 뒤 선택 화면으로
간다. Stage 8의 정상 CP 저장/복원을 완료했다고 주장하지 않는다. 착지 검토 때는
그 시점의 실제 등록·live owner와 8필드 capture를 다시 대조해야 한다.

## 5. `msec` 정규화

권고를 수용했다. 전체 snapshot의 같은 이름 키를 재귀적으로 0으로 만들던 처리를
`ember_history`, `run_state/ember_history` 두 명시적 경로의 event `msec`만
0으로 바꾸도록 제한했다. 경제 이력 내용은 유지하되 이전 프로세스의 presentation
시계만 제거한다. 씰은 두 history의 71/72가 0이 되고 `future_gameplay.msec=73`은
남는 것을 단언한다. 역레그는 이 무관한 값을 지워 RED가 되는 것을 확인한다.

## 6. 환경 오류 오귀속 정정

기존 보고서도 함께 정정했다. `main_menu_fog_left/right/lower.png`는 기준 이후
드리프트에서 추가된 파일로, 당시 S4 reader의 preload 오류는 격리 환경의
리소스·시점 차이다. **본 트리의 선재 코드 RED로 세지 않는다.**

이번 재검증 중에는 kohaku 선택 음성 MP3가 130바이트 LFS pointer여서 headless
load가 decode 오류 4줄로 wrapper 1을 냈다. S4 reader는 smasher의 power_smashing,
drive, shield_kiting 아이콘 `.ctex` 세 개 부재로 engine error 9줄, 회귀 5/6이었다.
모두 원본 LFS OID/실제 SHA256 및 `.import` 해시가 일치하는 local blob/donor만
후보에 보충했다. source/cache journal은 `E:/tmp/autosave_s5_20260910/donor_hydration.jsonl`.
캐시 상한 4 GiB와 디스크 reserve 80 GiB를 유지했으며 source/cache 변경 표시는
코드 staging에서 제외했다. 본 트리나 donor 캐시는 변경하지 않았다.

검사 자체의 수정도 분리한다. 최초 Vulkan의 러시아어 높이 실패는 adaptive font로
고쳤다. `15927dcf7` Vulkan의 재시도 입력 3단언 실패는 고정 12초 worker가 7언어
캡처 도중 정상 완료되는 fixture 경합이었다. `4db190b61`에서 명시적 latch로 고쳤고
Vulkan 전체를 재실행했다. 중간 `tip_0_cancel.log`와 `tip_regression_1.log`의 75는
체크 사이에 요청한 fixture 수리 일시정지이며 **레인 차단이나 역레그 검출 증거가 아니다.**
이후 `4db190b61`의 Vulkan wrapper는 통과했지만 직접 이미지를 열어 중국어·일본어
빈 글자를 발견했다. FontTools로 저장된 CJK glyph의 contour 수 0을 확인했다.
이것은 코드/UI 수정 대상이었고 `a3ca76777`에서 locale font 경로와 outline 씰을
추가했다. 이 때문에 `final_*` 중간 실행도 최종 승인 증거로 사용하지 않는다.
`final_0_boss.log`의 75 역시 글리프 수리 전 자발적인 체크 사이 일시정지다.

최종 ON export 첫 시도 `sealed_1_export.log`도 wrapper 1이지만 단언 RED가 아니다.
Godot child가 시작되기 전에 `.godot/codex_logs` 디렉터리가 사라졌다.
공용 smoke wrapper가 자기 로그 삭제 후 빈 공통 디렉터리를 지우는 코드가 있어
다른 wrapper의 다음 로그 생성과 경합할 수 있음을 확인했다. 후보의 ignored
디렉터리에 `s5_rev2_evidence.keep` 한 파일을 두어 빈 디렉터리 삭제를 방지했다.
레인 가드와 wrapper 코드는 그대로이며 같은 코드에서 별도 `sealed_1_export_retry.log`로
재실행했다. reader 155단언에서 export 제한 위반 2개를 검출했고 writer/reader exit는
0/1, supervisor 9단언과 wrapper exit 1, engine error 0이었다. 원본 실패 로그는
보존하고 최종 단언 증거와 구분한다.

## 7. 최종 코드 이미지의 전체 게이트

최종 코드·씰 커밋은 `a3ca76777d39e069520cafa4802ee75cedcbf806`,
Git tree는 `faa134b7b92f71c214f4a9fb6bcc4c987a1ab1bc`다.
문서 후속 커밋과 구분하며 이전 tip의 PASS를 전용하지 않는다.
검사 로그는 `E:/tmp/autosave_s5_rev2_20260910/sealed_*.log`이고
기존 `tip_*`/`final_*`/초기 로그는 과거 실패·중간 증거로 보존한다.

**최종 집계: 양성 2건 PASS, 기존 역레그 20건과 신규 역레그 14건 모두 의도한 단언 RED 검출.**
채택한 36건 모두 engine error 0이며, 양성 wrapper 0 / 역레그 wrapper 1이다.
ON export는 최초 wrapper 시작 오류를 제외하고 `sealed_1_export_retry.log`를 채택했다.

| 레그 (각각 OFF/ON 실행) | writer / reader / wait 단언 | supervisor 단언 | 실제 child exit | wrapper exit |
|---|---|---|---|---|
| positive | 41 / 158 / 85 | 13 | 0 / 0 / 0 | 0 |
| entry_max | 41 / 9 | 9 | 0 / 1 | 1 |
| order | 41 / 155 | 9 | 0 / 1 | 1 |
| replay | 41 / 155 | 9 | 0 / 1 | 1 |
| cancel | 41 | 5 | 1 | 1 |
| durable | 41 | 5 | 1 | 1 |
| terminal | 41 / 157 | 9 | 0 / 1 | 1 |
| boss | 41 / 155 | 9 | 0 / 1 | 1 |
| consumption | 41 / 155 | 9 | 0 / 1 | 1 |
| clock | 41 / 155 | 9 | 0 / 1 | 1 |
| export | 41 / 155 | 9 | 0 / 1 | 1 |
| wait_timeout | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |
| wait_retry_twice | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |
| wait_skip_success | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |
| wait_missing_owner | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |
| wait_normal_surface | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |
| wait_event | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |
| wait_history | 41 / 158 / 85 | 13 | 0 / 0 / 1 | 1 |

없는 child는 실행하지 않은 것이다. cancel/durable은 writer에서 검출하여 reader를 시작하지 않는다.
그 밖의 기존 역레그는 reader, 신규 wait 역레그는 wait child에서 실패한다.
양성의 모든 child와 supervisor 실패 배열은 `[]`다. 아래는 역레그 child의 **실제 실패 배열 전수**이며,
OFF/ON 차이가 있는 replay만 나누었다. 다른 child의 배열은 비어 있다.

```json
{
  "entry_max": [
    "production prepare checkpoint resume"
  ],
  "order": [
    "fresh restored score remains 0:3",
    "fresh restored score remains 0:3"
  ],
  "replay": {
    "OFF": [
      "fresh restored score remains 0:3",
      "restored boundary opens serve through scoreboard",
      "fresh restored score remains 0:3",
      "restored boundary opens serve through scoreboard"
    ],
    "ON": [
      "fresh restored score remains 0:3",
      "repeat resume never decrements ember",
      "restored boundary opens serve through scoreboard",
      "fresh restored score remains 0:3",
      "repeat resume never decrements ember",
      "restored boundary opens serve through scoreboard"
    ]
  },
  "cancel": [
    "cancelled score has no write request"
  ],
  "durable": [
    "admission cannot open next serve before durable",
    "scoreboard remains input barrier while writer delayed",
    "durable receipt releases exactly one next serve"
  ],
  "terminal": [
    "terminal routes settlement/reward, no serve victory",
    "terminal attempted to reset ball for a new serve",
    "production result branch reaches correct terminal owner victory",
    "terminal routes settlement/reward, no serve defeat",
    "terminal attempted to reset ball for a new serve",
    "production result branch reaches correct terminal owner defeat"
  ],
  "boss": [
    "once receipt restored stage2_boss_skill_state.arachne_state.rage_triggered"
  ],
  "consumption": [
    "doping use count not restored to unused",
    "doping use count not restored to unused"
  ],
  "clock": [
    "relative cooldown rebased to new clock",
    "relative cooldown rebased to new clock"
  ],
  "export": [
    "resume does not broaden general COMBAT export",
    "resume does not broaden general COMBAT export"
  ],
  "wait_timeout": [
    "real delayed worker reaches finite failure surface"
  ],
  "wait_retry_twice": [
    "retry durable release occurs exactly once"
  ],
  "wait_skip_success": [
    "continue retains dirty work and never falsifies durable receipt"
  ],
  "wait_missing_owner": [
    "incomplete owner reaches failure surface instead of infinite wait"
  ],
  "wait_normal_surface": [
    "normal durable path never shows failure surface"
  ],
  "wait_event": [
    "unresolved event COMBAT explicitly refuses S5 checkpoint"
  ],
  "wait_history": [
    "clock normalization changes only explicit Ember history paths"
  ]
}
```

supervisor 실제 배열은 writer 실패에서 `["actual child exit write","child terminal write"]`,
reader 실패에서 `["actual child exit read","child terminal read"]`,
wait 실패에서 `["actual child exit wait","child terminal wait"]`다.
각 child의 `S5_CHILD_DONE mode=... failures=N`을 배열 길이 및 실제 exit와 대조했다.
양성은 `tower_combat_checkpoint_smoke: ok`, 역레그는 해당 child의 실패 terminal과
`Smoke summary: PASS=0 FAIL=1 TOTAL=1` 및 `S5_REV2_WRAPPER_EXIT=1`로 끝난다.

| 공통 게이트 | 최종 코드 이미지에서 직접 확인한 증거 |
|---|---|
| 접촉 `.gd` warning | `sealed_warning_1.log`, `gd_warning_scan: checked 16/16`, `Godot warning scan passed with no GDScript warnings.`, wrapper 0 |
| headless load | `sealed_load_1.log`, graceful shutdown 및 `Godot headless load check passed.`, wrapper 0, engine error 0 |
| 실창 Vulkan | `sealed_vulkan_1.log`, 314단언, 13캡처, `S5 combat save Vulkan QA passed.`, wrapper 0 |
| 선행 6종 OFF | `sealed_regression_0.log`, `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, wrapper 0, engine error 0 |
| 선행 6종 ON | `sealed_regression_1.log`, `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, wrapper 0, engine error 0 |
| diff | `git diff 23dbaac5d HEAD --check` exit 0, 실행 중 scripts/tests/tools/CI의 `git diff --quiet HEAD` exit 0 |
| CI/pre-push | `sealed_inventory.log`, tree `faa134b7b92f71c214f4a9fb6bcc4c987a1ab1bc`, tests=460 missing=6 allowed=6 new=0 stale=0 errors=0, exit 0 |

inventory 성공은 기존 허용 목록과 lockstep이라는 뜻이다. 다음 누락 씰 6건을
이번 후보에서 실행·수리하거나 GREEN으로 바꾼 것이 아니다.

```text
battle_fx_scope_contract_smoke.gd
mika_hanmiryang_fullmotion_runtime_smoke.gd
mika_hanmiryang_max_idle_runtime_smoke.gd
serin_chest_click_runtime_smoke.gd
serin_click_runtime_smoke.gd
serin_max_idle_runtime_smoke.gd
```

회귀 6종은 SnapshotRecovery, S0a RestoreValidator, S1 SaveStore, S2 Async,
S3 Fanout, S4 ResumeEntry다. OFF/ON 각각 S0a 620/7 phases, S1 442,
S2 214, S3 1665/1678, S4 writer 15 / reader 190 / supervisor 9를 기록했다.
실패 배열은 모두 비었고 SnapshotRecovery도 실제 `: ok` terminal과 suite exit로
확인했다. 초기 환경 오류 때의 S4 reader 191단언을 이 결과에 전용하지 않았다.

원문 로그별 SHA256, 전체 child PID/exit/terminal/실패 배열 및 캡처 해시는
`E:/tmp/autosave_s5_rev2_20260910/evidence_manifest.json`에 고정했다.
채택한 36건만의 전수 대조 결과는 같은 폴더의 `sealed_matrix_result.json`이며
`complete=36`, `expected=36`, `pending=[]`, `unexpected=[]`다.
매트릭스 OFF/ON 드라이버도 각각 실제 exit 0과 `S5_REV2_MATRIX_COMPLETED`로 끝났다.
검증되지 않은 최초 ON export 시작 오류는 별도 기록이며 이 36건에 포함하지 않는다.

```text
evidence_manifest.json     4cb7c054a72892996d711869816e9f02e41713c5bf321fc4fa181fd8b0767f8b
sealed_matrix_result.json  8ef5df8bbc8dfd8b68c9e3c6615a65d501e9fb9d614ccdad77cb4c11da278076
sealed_0_positive.log      a4d573cdabf21295d075a7f9ccde8d58574935977fe6cf7f542c6cabce9c265d
sealed_1_positive.log      b56e75ecd64da3187721d29c9c9ffc59432248964f61b171230227156dd84ac5
sealed_regression_0.log    4444a10fab6656ff111dba596f9e8ee7fc44c10b264f4bff8e508e0352f9ed65
sealed_regression_1.log    f9a08d08b8a16926a414266f72f017a3192e5586a393787ace83a1bc4603fc19
sealed_warning_1.log       924fc40475af1fd1682a323ecf6aec6eef3e5c108412a4923990dde66838d254
sealed_load_1.log          b2d477f87b0bbbe7351ea5a7a1a9d45732541a6bf8227666f676f29475e83776
sealed_vulkan_1.log        d810e1b215a12f1bec8b68f499a0d4c9268d20798539c548a8b4c4749ec14593
```

재현 명령:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_rev2_20260910/matrix_all.ps1 -Tag <새_증거_이름>
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_rev2_20260910/gates.ps1 -Tag <새_증거_이름>
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_rev2_20260910/verify.ps1 -Mode vulkan -Ember 1
```

표준 wrapper의 매 launch 레인 검사를 따랐다. 19:16 갱신 플래그가 없어진 뒤
20:32 이후 허용된 검사만 실행했다. flag 삭제·token 모방·raw exe 우회는 없었다.
검사들은 AllowDuringPlay 및 BelowNormal guard와 priority finally 복구를 사용했다.
이 동시 검증 결과는 독점 성능 측정이 아니다.

## 8. 갱신한 생산 전제

1. 기존 필드 전수표와 score 경계·취소/부활 배제·목표 복원 순서·득점 재생 금지·
   일반 COMBAT export 제한·마지막 점 라우팅은 [기존 후보 보고서](tower_run_autosave_s5_combat_checkpoint_codex_report.md)의 계약을 유지한다.
2. 기준은 실제 S4 착지 `23dbaac5d`이며 rev2는 `41bb2bc05` 위에만 이어 붙였다.
   본 트리의 이후 드리프트 및 WIP를 합치지 않았다.
3. 엔진은 4.6.2. v11/full-graph 및 S1 data/size/version guard, S4 durable image와
   request별 receipt를 전제로 한다. 저장은 private user directory로 격리한다.
4. writer와 reader는 별도 OS PID, reader는 반복 복원을 검사한다. 초기 지도/입장과
   배경 Owner는 fixture이며, 캐릭터 전원·보스 전원의 실제 물리 전투 완주를 뜻하지 않는다.
5. 최초 timeout은 실제 벽시계/worker, 누락 owner/base·skip의 후속 시간은 주입이다.
   실제 GUI 경로로 두 버튼을 누른다. UI 캡처의 해상도는 760×750이다.
   CJK glyph는 이 Windows 환경의 플랫폼 대체 폰트로 검증했으며 다른 OS의 폰트
   가용성과 실제 렌더를 별도 확인해야 한다. headless fit 검사를 CJK 시각 증거로 세지 않는다.
6. Stage 8은 §4의 등록 조건을 착지 시 HEAD와 WIP를 구분하여 재확인해야 한다.
   후보에서 확인한 것은 정확한 누락 원인과 유한 실패 처리다.
7. 같은 이름 `msec`의 새 필드는 임의로 지우지 않는다. presentation history 경로가
   추가되면 명시적 목록과 differential 씰을 함께 갱신해야 한다.
8. 캡처·owner 복원 범위는 manifest의 필수 필드와 타입, RNG/상대 시계/일회성 receipt다.
   모든 배열 내부 업무값의 별도 semantic validator나 모든 소환 entity의 완주 증거는 아니다.
9. 성능 관찰은 승인되지 않았다. **`performance_accepted=false`**이며 정지 구간
   capture 비용의 frame budget 영향은 별도 독점 측정으로 남긴다.

## 9. 브랜치, 커밋과 접촉 경로

- worktree: `E:/codex_tmp/bosspong_autosave_s5_23dbaac5d` (기존 잠금/보존).
- branch: `codex/autosave-s5-combat-checkpoint-20260910`.
- 시작 tip: `41bb2bc050fb8d39918b35ea28003353364af4fc`.
- rev2 구현: `15927dcf75ceded089c7bb33f94ca32bebd96b38`.
- 캡처 latch 수정: `4db190b61ef36892f12713af3d440c614c0b6774`.
- 최종 UI·glyph 씰: `a3ca76777d39e069520cafa4802ee75cedcbf806`.
- 본 보고 및 기존 보고 정정은 위 코드와 동일한 실행 이미지의 문서 후속 커밋이다.
- 본 트리 HEAD 관찰: `8b29f013f057f3c5779cbae9a19236230b4f5fda`. index와
  score driver, Ponk, Stage 8 registry를 포함한 무관 WIP를 읽기만 하고 보존했다.
  마지막 대조에서도 main index는 비었고 `battle_scene_match_event_driver.gd` +1/-0,
  `stage4_map_state.gd` +2/-1, `gameplay_stage_module_catalog.gd` +30/-2가 유지됐다.

S4 기준 대비 후보 접촉 경로 전수 **23개**(파생 cache/materialized asset staging 제외):

```text
.github/workflows/godot-ci.yml
docs/godot_module_ownership_ledger.md
docs/godot_port_architecture.md
docs/tower_run_autosave_s5_combat_checkpoint_codex_report.md
docs/tower_run_autosave_s5_rev2_codex_report.md
godot/scripts/core/battle_scene_match_event_driver.gd
godot/scripts/core/battle_ui_localization.gd
godot/scripts/core/match_score_event_controller.gd
godot/scripts/hud/scoreboard_state.gd
godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd
godot/scripts/tower_ascent/tower_ascent_resume_entry.gd
godot/scripts/tower_ascent/tower_ascent_run_save_codec.gd
godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd
godot/scripts/tower_ascent/tower_combat_checkpoint.gd
godot/scripts/tower_ascent/tower_combat_checkpoint_gate.gd
godot/scripts/tower_ascent/tower_combat_owner_checkpoint.gd
godot/scripts/tower_ascent/tower_combat_save_overlay.gd
godot/scripts/tower_ascent/tower_combat_score_checkpoint.gd
godot/tests/support/tower_combat_checkpoint_fixture.gd
godot/tests/support/tower_combat_wait_fixture.gd
godot/tests/tower_combat_checkpoint_smoke.gd
godot/tools/run_pre_push_checks.ps1
godot/tools/run_tower_combat_save_vulkan_qa.ps1
```

## 10. 범위 밖 및 한계

F10, 전시장에서 남의 진행 차단, 보상 W1 journal, ROUTE_AIM W2, S0b,
Ember 수치·보스 phase 정책, Stage 8 registry WIP 통합은 하지 않았다.
UI 정책의 추가 사용자 결정이나 새로운 보상/이벤트 복원 정책도 발명하지 않았다.

다만 **진행 중이던 한 랠리의 재시도는 남는다.** 이미 확정된 여러 실점과 불씨를 되살리는 문제를 막는 정책이지, 강제종료 악용을 완전히 없애는 정책은 아니다.
