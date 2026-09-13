# S8 flow owner 구조 씰 리베이스 결과 (2026-09-13)

인계 tip: `d5e2869a37ae85da3be95a0cca9ed7ba0325d776`.
최종 리베이스 기준: 작업 중 고정한 본 트리 HEAD
`7d0da3637806afa6cb440cb4fb7f8930fc6b6fb4`.
요청 시작 때 고정한 `60fdd6ad8504c03612189bccf5c4ff01d070a817`에서
검증 중 본 트리가 두 UI 커밋 전진해 `144d8eabf`에서 전체 씰을 다시 실행했다.
그 뒤 추가된 문서 커밋 2개도 재적용했다. `144d8eabf` → 최종 기준 사이의
`godot/`, `tools/`, `.github/workflows/`는 전부 동일하므로 실행 증거를 유지한다.
시작 기준과 최종 기준 사이에서 이 후보가 수정한 flow 생산 파일 5개와
기준 S8 씰도 동일하다.
기준 고정 뒤 본 트리에 추가된 HUD 커밋 `324e16faa`는 이 후보의 부모에
포함하지 않았다. 종료 시점 본 트리 HEAD도 외부 receipt에 별도로 남긴다.
브랜치와 트리는 기존 `codex/flow-owner-refactor-seal-repair-20260911`,
`E:/codex_tmp/bosspong_flow_seal_s8_40b4930de`를 이어받았다.
검수 판정 문서를 읽고 본 트리의 **커밋된 HEAD**에만 재적용했다.
본 트리 작업본·인덱스 편집, 통합, 푸시는 하지 않았다.
이번 증거 루트는 `E:/tmp/flow_seal_s8_rebase_20260913_60fdd6ad8`이다.

## 현재 변경과 소유권

- 유일한 rebase 충돌은 `flow_state.gd`의 S3/불씨 블록이었다.
  FloorCombatLedger·FloorEmberCharge 상수와 필드, 불씨 헬퍼 4개,
  S3 헬퍼 2개를 기존 eager 필드 블록 뒤에 배치했다. 모든 생성 필드는
  여전히 첫 함수 앞에 있다. `_request_run_autosave`의
  **granted && MAP_TRANSITION 저장 억제**를 보존했다.
- `EAGER_DEPENDENCY_TYPES`를 생성 표현식 → 필드 이름 목록으로 구체화했다.
  FloorEmberCharge, inline RunStats/RunStatsBindings, 결산용 두 번째
  BossRegistry도 봉인한다. **40개 생성 표현식, 41개 eager 필드 + prewarm 2
  + factory 1 = 실제 `.new(` 44개**다. FloorCombatLedger는 static 호출만 한다.
  타입별 정확한 생성 수뿐 아니라 **각 필드 자체가 첫 함수 앞에서 해당 타입을
  생성하는지** 검사하므로, 두 번째 BossRegistry만 뒤로 옮겨도 실패한다.
- runtime은 기존 후보의 -67줄을 그대로 유지한다. 기준 물리 598줄 → 531줄,
  씰의 `newline count + 1` 기준 **599 → 532 / cap 550**이다.
  **96.73%, 18줄 여유**이므로 95% 경고를 의도적으로 수용한다. 현재 남은
  new-run 준비·런 진입·입력·업데이트·그리기는 coordinator의 기존 역할이다.
  경고를 숨기기 위한 추가 분리나 상한 변경은 하지 않았다.
- 추가로 현재 HEAD의 map-overlay가 씰 기준 **515/500**으로 이미 초과했다.
  `_grant_floor_ember_charge`와 `get_floor_ember_charge_visual_model`을
  기존 economy 소유자로 본문 그대로 이동해 **496/500**으로 복구했다.
  경제 지급과 그 표시 모델을 같은 소유자에 둔다. 상속 사슬, public API,
  transition 호출 위치와 타이밍은 그대로다. 여유는 4줄이며 다음 배치도
  동일 500줄 상한을 적용받는다.

`source_invariance.json`: flow state의 **68개 메서드 전부 불변**,
runtime의 기존 25개·snapshot의 기존 18개 메서드는 실패 reset 이동 외 불변,
이동한 resume 메서드 2개는 기존 두 dynamic dispatch를 정규화하면 동일하다.
불씨 지급/표시 메서드 2개와 나머지 economy/map-overlay 본문도 동일하다.
S3 trigger SHA-256은
`30913ef6fbffbaf7fd73d02ed1ad164e67558f65f770e90d0c861ba06079522b`로 동일하며
`export_snapshot` 및 `stable_boundary`는 수정하지 않았다.

## 이번 검증

S8 및 자동저장 형제 S0a·S1·S2·S3·S4·S5·S6·S7을 불씨 OFF/ON 전부
`144d8eabf`에서 재실행했고 최종 기준과 실행 코드 동일성을 확인했다.
`head144_off.log`와 `head144_on.log`는 각각
**`Smoke summary: PASS=8 FAIL=1 TOTAL=9`, wrapper exit 1**이다.
실패한 테스트는 S3 하나다. 전체 GREEN으로 제출하지 않는다.

| 최종 OFF/ON 씰 | 단언 또는 checks (OFF / ON) | 결과 |
|---|---|---|
| S8 owner | 194 / 194 | GREEN |
| S0a restore validator | 620 / 620 | GREEN |
| S1 save store | 447 / 447 | GREEN |
| S2 async | 255 / 255 | GREEN |
| S3 fanout | 1631 / 1644 | RED: rest 40/41 + live-slot 감지 각 1 |
| S4 resume entry | write 15, read 193, supervisor 9 (양쪽) | GREEN |
| S5 combat checkpoint | write 173/181, read 170, wait 208, supervisor 16 | GREEN |
| S6 run-end discard | write 206, read 52, supervisor 9 (양쪽) | GREEN |
| S7 resume polish | 84 / 84 | GREEN |

각 GREEN은 해당 engine exit 0과 terminal을 확인했다. 묶음 wrapper는
S3 실패를 정확히 전파해 1로 끝났다. S3의 모닥불 구간은 아래 기준 HEAD
재현으로 선재 RED를 분리한다.

| S8 양성/역레그 | 단언/실패 | 실제 engine / wrapper |
|---|---|---|
| S8 양성 | `194`, `failures=[]`, `runtime_lines=532 cap=550` | `0 / 0` |
| `reverse_eager_floor` | FloorEmberCharge 필드만 첫 함수 뒤로 이동, 1건 실패 | `1 / 1` |
| `reverse_eager_registry` | 두 번째 BossRegistry 필드만 이동, 1건 실패 | `1 / 1` |
| `reverse_constructor` | 미등재 `.new()` 1개 추가, 계수 1건 실패 | `1 / 1` |
| `reverse_warning` | 실제 `push_warning` 제거, warning child 출력 1건 실패 | `1 / 1` |
| `reverse_trigger` | 전달하는 changed 반전, 48건 실패 | `1 / 1` |
| `reverse_ember_guard` | 억제 phase를 COMBAT으로 변조, 16건 실패 | `1 / 1` |
| `reverse_s3_drop` | 실제 new-map 저장 지점 생략, 45단언 중 요청/파일 3건 실패 | `1 / 1` |

각 S8 역레그도 194단언을 실행했다. 원복 후 파일을 mutation 전 보관본과
정확히 대조했으며 `validation_summary.json`의
`all_reverse_sources_restored_exactly=true`로 기록한다. 역레그 검출 경로와
생산 코드가 후속 rebase에서도 동일하므로 이 반증을 재사용한다.
S3 drop은 파일 부재 단언 뒤 `snapshot` 접근 오류가 뒤따른다. 이를 숨기지
않으며, 반증 근거는 앞선 구체적인 export/request/file 실패 3건이다.

접촉 6개 GDScript는 `head144_warning.log`에서 `checked 6/6`,
`Godot warning scan passed with no GDScript warnings.`, wrapper **0**이다.
`head144_load.log`는 `Godot headless load check passed.`, wrapper **0**이다.
`head144_harness.log`도 `agent harness verification: ok`, wrapper **0**이다.
이전 2026-09-11 후보의 하네스 실패 2건은 현재 기준에서는 재현되지 않는다.
immutable Git tree inventory는 `tests=525 missing=5 allowed=5 new=0 stale=0
errors=0`, exit **0**이며, inventory 검사기 자체의 19개 정·역 테스트도
exit **0**이다. 기존 allowlist 5건을 이번 배치에서 해결한 것은 아니다.

인접 소유자 검사도 실행했다. `positive_final.log`의 S8·FB25·S10 묶음은
**PASS=3 FAIL=0 TOTAL=3, wrapper 0**이다. FB25는 57 checks,
S10은 write 82/read 11/supervisor 13에서 실패가 없다. `adjacent_on.log`의
run-stats·settlement·S9 geometry는 개별 engine 0 및 `ok`를 확인했다.
다만 이 최초 7종 묶음 자체는 캐시 오류로 **PASS=4 FAIL=3, wrapper 1**이며,
그 결과를 전체 GREEN으로 바꾸어 적지 않는다. 실패한 FB25는 위 양성 묶음에서,
S9 checkpoint는 `head144_s9_checkpoint.log`에서 재확인했다.
후자는 write 23/read 22/supervisor 18, `failures=[]`,
**PASS=1 FAIL=0 TOTAL=1, wrapper 0**이다.
S9 일반 재개도 캐시 준비 후 최종 기준에서 재실행했다.
`final7d_s9_serve.log`: normal 21/resume 18/supervisor 18,
`failures=[]`, **PASS=1 FAIL=0 TOTAL=1, wrapper 0**이다.
이로써 실행한 인접 7종도 각 최종 재실행 또는 원래 개별 실행에서 통과했다.
최종 범위의 `git diff --check`는 **exit 0**이다. 마지막 변경은 이 보고서뿐이며,
실행 코드가 같은 문서 커밋 뒤에는 이미 통과한 Godot 검사를 반복하지 않았다.

### S3 선재 RED

첫 기준 후보의 전체 S3는 OFF **1631단언/40실패**, ON **1644단언/41실패**다.
모두 `_fresh("rest")`의 `production arrival rest`와 그 뒤 ignite/선택/중복
저장 검사에서 발생한다. production 파일 5개를 첫 기준 HEAD와 **바이트 내용
동일한 텍스트**로 일시 적용해 `S3_ONLY=rest`를 양쪽에서 재실행했다.
`baseline_source_hashes.json`이 5/5 일치를, `validation_summary.json`이
**동일한 40/41개 실패 배열(중복 포함)**을 증명한다. 이 5파일의 기준 blob은
최종 `7d0da3637`에서도 같으므로 최종 기준에도 성립한다.

두 baseline 실행 및 `144d8eabf`의 OFF/ON 실행에는 live-slot signature
변경 감지 1건씩도 있었다. 최종 S3 실패 합계는 OFF **41**, ON **42**다.
동시에 본 트리 실게임 PID 10068이 실행 중이었으며, 이 추가 감지를
모닥불 실패와 분리한다. 파일 변경 주체를 이 실행만으로 귀속하지 않는다.
첫 기준 후보의 전체 S3 실행에는 이 감지 실패가 없었다. 테스트의 실제 저장
endpoint는 `tower_s3_*` 전용 경로다. 실게임을 종료하거나 저장 파일을
되돌리지 않았다. S3 모닥불/도착 기능 수정은 이 구조 배치의 범위 밖이다.

### 검증 환경과 범위

초기 실행은 갱신된 import와 직접 PNG 로드의 원본 누락으로 RED였다.
실패 로그에 나온 리소스만 source SHA-256(또는 LFS oid)과 LF 정규화한
`.import` 내용이 일치하는 donor에서 준비했다. 동시 편집 중인 본 트리
리소스와 맞지 않으면 다른 등록 트리에서 동일 해시를 찾았다. 전체 캐시
복사나 headless import를 수행하지 않았다. 중복을 제거한 캐시 준비는
**754개 / 4,258,361,407바이트**, 원본 실물화는 **75개**다. 정확한 파일과
바이트는 각 `*.hydrate*.json`에 있다. Git rebase가 이 75건의 LFS stat dirt를 거부해
**그 75건만** SHA 검증 후 임시 보관하고 Git pointer로 복귀시켰으며,
rebase 직후 원본 바이트를 다시 복원했다(`binary_hold.json`). 자산과 캐시는
커밋하지 않았다. 최초 실패 로그와 retry exit도 증거 루트에 보존한다.

모든 Godot 실행은 공식 wrapper의 `-AllowDuringPlay` 및 BelowNormal,
고유 로그, `finally` 우선순위 복원 경로를 사용한다. 이 배치는 표시 동작을
바꾸지 않는 함수 이동이므로 별도 Vulkan pixel acceptance를 주장하지 않는다.
전체 focused/nightly GREEN이나 실게임과 분리된 성능 측정을 주장하지 않는다.

## 현재 생산 전제와 제출 범위

기존 facade API 12개와 10단계 extends 사슬, 스키마 버전, runtime 550줄,
map-overlay/public owner 각 500줄 상한을 유지한다. 95% 경계는
522 무경고 / 523 경고 / 550 허용·경고 / 551 실패·경고이며 실제 새 엔진
자식의 `WARNING:` 출력을 검사한다. 저장 전달은 정상 10호출뿐 아니라
phase 3 × granted 2 × source 2 × changed 2 × accepted 2의 **48조합**에서
정확히 40회 전달·8회 억제한다. 수량과 데이터 보존을 함께 검사한다.
CI/pre-push focused **525개 항목이 순서까지 동일**하고 S8은 양쪽에 1회다.
전체 focused 525종과 nightly 전체 suite의 성공을 주장하지 않는다.

이번 후보는 기존 9경로에 `tower_ascent_flow_map_overlay_runtime.gd`,
`tower_ascent_flow_economy_progress.gd`를 더한 **11경로**다. 임포트 원본
실물화·캐시·로그·일회성 검증 스크립트는 커밋 대상에서 제외한다.
최종 tip은 제출 응답과 외부 receipt에 기록한다. 상태는 `review_pending`이다.

---

# 아래는 2026-09-11 원래 후보 보고서 (당시 수치와 실행 이력)

기준 HEAD: `40b4930de72f87b52fd61a259ac12bd5b83f79b2`.
브랜치: `codex/flow-owner-refactor-seal-repair-20260911`.
작업 트리: `E:/codex_tmp/bosspong_flow_seal_s8_40b4930de`.
증거 루트: `E:/tmp/flow_seal_s8_20260911`.
본 트리 HEAD에서 직접 분기했다. 자동저장 배치 브랜치를 기반으로 삼거나
cherry-pick하지 않았다. 본 트리 편집·통합·푸시 없이 격리 후보로 제출한다.

## 1. 선언 위치: A 선택

`tower_ascent_flow_state.gd`의 `_run_save_trigger`를 기존 eager 필드 블록
마지막(293행)으로, `_run_save_action`과 `_request_run_autosave`를 그 뒤
296·300행으로 옮겼다. 첫 함수보다 먼저 shared dependency를 생성한다는
기존 조직 계약을 유지한다. 두 헬퍼의 본문·시그니처·인수 기본값은 동일하다.

`source_invariance.json`은 flow state의 **64개 메서드 본문 불변**을 확인한다.
실물 flow가 S3 trigger를 eager 생성하는지도 씰이 검사한다. 이후 probe를
주입해 실제 두 헬퍼를 호출하고, source 있음/없음 × changed true/false ×
accepted true/false 전달값, 동기 실행 횟수 및 반환값을 검사한다.
양성 terminal은 `S8_TRIGGER_FORWARD actions=2 calls=10`이다.

S3 trigger 소스는 기준과 동일하며 SHA-256은
`30913ef6fbffbaf7fd73d02ed1ad164e67558f65f770e90d0c861ba06079522b`이다.
필드 초기화에 자체 `_init` 작업이나 다른 flow 필드 의존이 없으므로 이
선언 이동은 저장 시점·중첩 coalescing·scene guard·복원 중 억제를 바꾸지 않는다.

## 2. 생성자 계수

`RunSaveTrigger`는 shared eager dependency이므로 **37개 eager 목록에 포함**한다.
기존 `.new()` 계수와 renderer 예외 대신 모든 `.new(` 호출을 세어
인수가 있는 생성자 추가도 누락하지 않는다. 총 **40개**를 다음처럼 분리한다.

| 범주 | 수 | 계약 |
|---|---:|---|
| `EAGER_DEPENDENCY_TYPES` | 37 | 첫 함수 앞에 선언, 타입별 생성자 정확히 1개 |
| `PREWARM_DEPENDENCY_TYPES` | 2 | CanvasLayer·currency FX host를 살아 있는 owner의 entry prewarm에서만 생성 |
| `FACTORY_DEPENDENCY_TYPES` | 1 | 인수형 `TowerAscentScriptedEventNode.new(...)`가 `_create_scripted_event_node`에 정확히 1개, 필드가 함수를 eager 호출 |

계수 단언을 삭제하거나 목록을 비우지 않았다. 이전에 암묵적으로 제외했던
event factory도 명시적으로 봉인했다. 추가 생성자 역레그는 계수 단언으로 실패한다.

## 3. coordinator 크기: A 선택

`prewarm_resume_render_step`, `get_resume_prepare_failure`, 실패 필드와 reset을
기존 `tower_ascent_flow_snapshot_progress.gd`로 이동했다. 이 소유자가 이미
prepare/cancel/activate resume 및 `_resume_activation`을 소유한다.
새 owner나 상속 단계는 추가하지 않았다. 소비자는 기존 public flow API를 쓴다.

공유 new-run asset/render prewarm 두 메서드는 runtime에 남는다. 부모
snapshot에서 하위 runtime 구현을 호출하므로 두 호출만 `bool(call(...))`로
전환했다. 기존 순서·인수·단계별 false 반환은 유지한다. 그 두 dispatch를
동등하게 정규화한 비교에서 이동한 메서드 본문은 기준과 일치한다.
기존 runtime 25개, snapshot 18개 메서드는 실패 reset 이동 외에 그대로다.

| 측정 | 씰의 `newline count + 1` |
|---|---:|
| 기준 | 579 |
| 재개 코드 27줄 이동 후 | 552 |
| `get_header_subtitle` 앞의 연속 빈 줄 40줄 정리 후 | **512** |
| 상한 | **550, 변경 없음** |

지시문의 578은 마지막 개행 뒤 빈 행을 세지 않는 물리 행 수다. 같은 방식으로
최종 물리 행 수는 511이다. 상한을 실측에 맞춰 올리지 않았다. 코드 이동과
공백 정리의 기여를 별도로 공개한다. ownership ledger와 architecture를 갱신했다.

## 4. 95% 경고와 실제 방출 검증

`lines * 100 > 550 * 95`이면 다음 형식의 Godot warning을 낸다.

```text
WARNING: S8_RUNTIME_SIZE_WARNING lines=523 cap=550 usage=95.09% threshold=95%
```

522까지 경고 없음, 523부터 경고, 550은 경고를 동반한 허용,
551은 경고와 크기 실패다. 양성 fixture의 `emitted`에는 523·550·551이 들어간다.
현재 512/550은 93.09%이므로 production 파일 자체에는 크기 경고가 없다.

test sink만 검사하면 실제 `push_warning` 제거를 놓칠 수 있다. 따라서 같은
씰을 `--s8-warning-probe`로 fresh child에서 실행해 **실제 engine warning 출력**,
실제 exit 0 및 engine error 부재까지 검사한다. child는 레인 가드를 다시
확인하고 PID/시간별 고유 log를 쓰며, 외부 smoke wrapper의 timeout에 포함된다.
실제 `push_warning(message)`만 `pass`로 바꾸면 sink 검사는 여전히 통과하지만
fresh child 출력 단언이 RED가 된다.

## 5. CI / pre-push 등재

두 focused 목록에 `tower_ascent_flow_owner_refactor_smoke.gd`를 각각 한 번
추가했다. **464개 항목의 순서와 내용이 동일**하다. flow owner를 변경하는
배치가 nightly를 기다리지 않고 구조 실패를 발견하게 하려는 선택이다.
랜덤 seed·파일 시각·성능 수치에 의존하는 합격 기준은 없다.

단독 양성 실행은 `positive_0_first.json` **20.65초**, `positive_1_final.json`
**27.05초**였다. 후자는 캐시 준비와 겹쳤다. 이는 로컬 전체 래퍼 시간이며
CI 실행 시간이나 uncontended 성능 측정으로 일반화하지 않는다.
fresh warning child 비용을 포함한 수십 초 검사는 두 번의 구조 회귀를
조기에 차단할 가치가 있다. CI 원격 실행·전체 focused 464종·nightly 실행은
이번 검증 범위가 아니다.

## 6. 양성 및 역레그

최종 양성은 **138 assertions**, `failures=[]`이다. 초기 역레그들은 child의
engine-error 부재 단언을 추가하기 전 137 assertions 버전에서 실행했다.
검출 경로는 그대로이며 추가 단언은 warning child의 가짜 GREEN만 더 막는다.
모든 파일 mutation은 해당 래퍼 종료 후 focused patch로 복구했다.

| 실행 / 증거 로그 | 실제 결과 |
|---|---|
| `positive_1_final.log` | `S8_FLOW_SEAL assertions=138 failures=[] runtime_lines=512 cap=550`; `PASS=1 FAIL=0 TOTAL=1`; wrapper **0** |
| `reverse_eager.log` | `failures=["RunSaveTrigger must remain an eager flow-state field"]`; `PASS=0 FAIL=1 TOTAL=1`; engine/wrapper **1** |
| `reverse_constructor.log` | `failures=["the sealed shared flow dependency list must remain exact across eager fields, entry prewarm and the event factory"]`; engine/wrapper **1** |
| `reverse_warning.log` | `failures=["above 95% must emit an actual engine warning"]`; child 0이나 warning 없음 → engine/wrapper **1** |
| `reverse_trigger.log` | changed를 `not changed`로 변조. `request forwards changed, accepted result and optional source unchanged` **8건**; engine/wrapper **1** |
| `reverse_s3_drop_final.log` | S3 실제 `begin_new_run_map` 저장 요청 생략. **45 assertions**, snapshot export/request/file 생성 **3건 실패**, engine/wrapper **1** |

S3 역레그는 기존 fixture를 `S3_ONLY=new_map`,
`S3_DROP_SITE=begin_new_run_map`으로 구동했다. 저장 파일이 없으므로 뒤따르는
snapshot 접근도 오류를 낸다. 이는 의도한 저장 생략의 후속 오류이며, 합격 근거는
그보다 앞의 구체적 요청/파일 실패 단언이다. 캐시 누락은 이 최종 역레그에 없다.

## 7. 자동저장 형제 씰 / 표준 게이트

실행된 최종 조합은 S8 OFF/ON 및 형제 8종 OFF/ON **18개 모두 통과**했다.
이것은 여러 래퍼 결과를 합친 조합 집계이며 단일 `PASS=18` 출력은 아니다.

| 래퍼 증거 | 실제 terminal / exit |
|---|---|
| `siblings_0_final.log` | `Smoke summary: PASS=9 FAIL=0 TOTAL=9`, **0** (S8 + 형제 8종) |
| `siblings_1_final.log` | `Smoke summary: PASS=7 FAIL=1 TOTAL=8`, **1** (S5 실행 시작 시 로그 디렉터리 경합) |
| `s5_1_retry.log` | `Smoke summary: PASS=1 FAIL=0 TOTAL=1`, **0** (S5 ON 재실행) |
| `positive_1_final.log` | `Smoke summary: PASS=1 FAIL=0 TOTAL=1`, **0** (S8 ON) |

ON 묶음의 S5는 `Could not find file '.../godot/.godot/codex_logs'`로 시작하지
못했다. 동시 래퍼의 빈 로그 폴더 정리 경합으로 분리한다. 격리 cache 안에
task-owned keep 파일을 두어 디렉터리를 유지한 후 S5만 재실행했다.
래퍼 source는 변경하지 않았다. 실패한 원래 묶음의 exit 1도 그대로 보존한다.

| 형제 씰 | OFF / ON 실제 단언 | 최종 실패 |
|---|---|---|
| S0a restore validator | 620 / 620, 7 phases | 0 / 0 |
| S1 save store | 442 / 442, `failure_array=[]` | 0 / 0 |
| S2 async save | 214 / 214, `failures=[]` | 0 / 0 |
| S3 fanout | 1665 / 1678, `failures=[]` | 0 / 0 |
| S4 resume entry | supervisor 9 / 9; writer 15 / 15; reader 192 / 193 | 모두 `[]` |
| S5 combat checkpoint | supervisor 13 / 13; write/read/wait **41/158/181**, 양쪽 동일 | 모두 `[]` |
| S6 run end discard | supervisor 9 / 9; write/read **200/52**, 양쪽 동일 | 모두 `[]` |
| S7 entry polish | 84 / 84 | 모두 `[]` |

S4·S5·S6의 자식별 실제 종료 코드도 모두 0이다. S3 전체 저장 지점/거절/
중복/다른 scene/unstable boundary 검사가 통과했다. S5는 write/read뿐 아니라
실패 modal·대기 입력을 포함하는 wait fixture까지 실행했다.

`warning_final.log`: `gd_warning_scan: checked 4/4`,
`Godot warning scan passed with no GDScript warnings.`, wrapper **0**.
`-Paths`는 모두 `res://` 형태다.

`load_second.log`: `[ApplicationQuitCoordinator] graceful headless shutdown complete`,
`Godot headless load check passed.`, engine/wrapper **0**.
`git diff --check` **0**. `inventory_regression.log`: **19 cases**, exit **0**.
정확한 9경로의 staged Git tree를 대상으로 inventory 검증도 실행했다:
`tests=464 missing=6 allowed=6 new=0 stale=0 errors=0`, exit **0**.
기존 allowlist의 미착지 씰 6개를 이번에 복구했다고 주장하지 않는다.

## 8. 씰이 고정하는 생산 전제

- public facade의 12개 API: `begin_vertical_slice`, `restore_snapshot`,
  `export_snapshot`, `collect_muhon`, `resolve_defeat`, `begin_floor_nine_resolution`,
  `resolve_gauntlet_victory`, `begin_floor_twelve_true_ending`, `begin_run_settlement`,
  `handle_input`, `update_selective`, `draw`.
- facade schema version은 RunState와 동일. public owner **500줄 이하**,
  map-overlay owner **500줄 이하**, runtime **550줄 이하**. 모든 줄 수는
  빈 행과 마지막 개행 뒤 행을 포함하는 기존 `_line_count` 규칙이다.
- `CHAIN`의 기존 **10개 extends 관계** 그대로. 새 상속 계층 없음.
- `EAGER_DEPENDENCY_TYPES`의 명시적 **37개 타입**이 첫 함수보다 앞에서 각각
  한 번 생성된다. RunSaveTrigger를 포함한다. renderer 인수형 생성도 포함한다.
- 총 `.new(` **40개**. 두 prewarm Node와 단일 event factory도 계수에서 제외하지 않는다.
- event factory 호출 필드는 eager이며 생성자 한 개는 그 factory에만 있다.
  currency FX prewarm은 Node 생성 전에 live owner를 검사한다.
- `_play_scripted_event_currency_fx`, `get_scripted_event_currency_fx_status`는
  prewarmed host만 사용한다. runtime의 `update_selective`·`draw`는 남아 있고
  lazy `.new()`를 하지 않는다. 기존 봉인 범위의 문자열 기반 조직 검사를 유지한다.
- 550 상한의 **엄격한 >95%** 경고는 523·550·551에서 실제 방출되며 551은 실패한다.
  fresh child 로그의 Godot `WARNING:` prefix와 실제 exit/terminal도 검사한다.
- 두 S3 헬퍼는 flow·Callable·changed·Dictionary·선택적 Node를 변형 없이
  한 번 전달한다. Callable은 동기 실행되고 결과를 그대로 반환한다.
- snapshot 재개 준비는 공유 runtime의 `prewarm_entry_map_assets_step()`와
  `prewarm_new_run_map_render_step(owner, registry)`를 같은 순서로 호출할 수 있어야 한다.
  실패 상태 reset과 재개 prepare/activate/cancel API를 기존대로 유지한다.
- CI/pre-push 양쪽에 이 씰이 한 번씩 있고 focused 목록이 동일하다.

## 9. 선재 실패와 환경 준비

`baseline_source.json`에서 기준 HEAD에 원래 술어를 적용한 **38건**이 일치한다.
`baseline_engine_initial.log`도 그 **38개 구조 오류**와 engine/wrapper **1**을
기록했다. 이 첫 실행에는 빈 import cache로 인한 별도 engine 오류 **37건**도
있었다. 따라서 이를 캐시까지 깨끗한 실행이라고 주장하지 않는다.

첫 형제 묶음은 누락된 import artifact 때문에 `PASS=0 FAIL=8 TOTAL=8`이었다.
S0a·S1·S2·S3 자체 단언은 통과했어도 그 실행들을 GREEN으로 집계하지 않는다.
main source/import 및 일치하는 다른 검증 트리의 source/import 해시를 대조한
derived 파일만 독립 캐시에 복사했다. 준비량은 **94파일 / 707,304,087바이트**다.
전체 `.godot` 복사·공유, editor 종료, headless import는 하지 않았다.

`harness_final.log`: wrapper **1**, 선재 **2건**:

1. `tools/remove_completed_agent_worktree.ps1`가 기준 Git tree에 없음.
2. 기준 `docs/agent_operating_posture.md`에 검사기가 요구하는 literal
   `docs/agent_storage_lifecycle.md` route가 없음.

검사기는 `tools/verify_agent_harness.ps1:1071-1083`이다. 그 검사기·누락 파일·
운영 문서는 S8이 수정하지 않았다. `harness_baseline.json`에서 두 실패 술어가
기준 Git tree에도 성립함을 확인했다. `.agents/skills` mirror는 정상 생성했다.
이 두 하네스 문제는 범위 밖으로 남긴다. 본 트리 미커밋 Ponk 파일을 가져오지
않았으며, 그것으로 인한 본 트리 단언을 S8 회귀로 귀속하지 않는다.

## 10. 접촉 경로와 제출

정확히 **9경로**를 후보 커밋으로 제출한다. 최종 SHA는 제출 응답에 명시한다.

1. `.github/workflows/godot-ci.yml`
2. `godot/tools/run_pre_push_checks.ps1`
3. `godot/scripts/tower_ascent/tower_ascent_flow_state.gd`
4. `godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd`
5. `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd`
6. `godot/tests/tower_ascent_flow_owner_refactor_smoke.gd`
7. `docs/godot_module_ownership_ledger.md`
8. `docs/godot_port_architecture.md`
9. `docs/tower_ascent_flow_owner_refactor_seal_repair_codex_report.md`

## 11. 범위 밖으로 판단해 하지 않은 것

자동저장 기능·저장 지점 변경, S5/S6/S7 배선 변경, `export_snapshot()`의
`stable_boundary` 변경, Stage 8 registry 등록, Ponk 수정, 선재 하네스 수명주기
수리, 본 트리 편집·통합·푸시는 하지 않았다. 화면 표시 변경이 없는 구조
이동이므로 별도 Vulkan pixel acceptance나 성능 인과 실험을 주장하지 않는다.
