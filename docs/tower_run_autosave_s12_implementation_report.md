# S12 — 지도 경계 재개 시 장착 초식 보존

2026-09-14 · **격리 후보 / review_pending**

지도 경계 저장에 장착 초식 데이터를 추가했다. 새 프로세스에서 퍽·아이템을
복원한 뒤 저장된 장착을 설치하므로, 배운 초식이 기본 장착으로 돌아가거나
무공 줄의 비급 메달로만 남는 문제가 해결된다. 획득 함수를 재생하지 않는다.

**Focused 기능 GREEN, 의도한 역레그 RED 12/12.** 형제 씰은 S3를 제외하고
불씨 off/on 모두 통과했다. S3 선재/환경 RED와 실창 종료 RED가 남아 있으므로
전체 프로젝트 GREEN 또는 착지 완료 판정이 아니다.

## 1. 격리와 소유권

- 재사용 트리: `D:/codex_tmp/bosspong_autosave_s10_20260913`.
- 브랜치: `codex/autosave-s12-equipped-chosik-20260914`.
- 분기 기준: 작업 시작 시 본 트리 HEAD
  `6e0e9be34e4b9603e9375a9942d46811041fe67e`.
- 기존 S9 tip `2dbb4158047d7a4e9197e19c816da7768a659efc`에서 소스/index가
  깨끗함을 확인한 뒤, 위 HEAD를 대상으로 `git switch -c` 했다.
- 본 트리 소스 편집·통합·푸시 없음. 별도 Git worktree 생성 없음.
  진행 중 다른 세션의 본 트리 HEAD 이동은 후보에 반영하지 않았다.
- 후보 tip은 이 보고서를 포함한 위 브랜치의 `git rev-parse HEAD`이며,
  최종 인계 응답에 전체 SHA를 기록한다. 로컬 후보 커밋만 생성한다.

## 2. 저장 키와 S5 slice 재사용

키는 `build_state.equipped_skill_snapshot`이다.

```text
{ character: <canonical runtime id>, state: { <owner path>: { <field>: <value> } } }
```

새 owner인
[`tower_ascent_equipped_skill_snapshot.gd`](../godot/scripts/tower_ascent/tower_ascent_equipped_skill_snapshot.gd)는
기존 `tower_combat_owner_checkpoint.gd`의 `Owners.schema(1, character)`에서
`*_skill_config`와 `commando_weapon_controller` 행만 투영한다. 필드 명세를
복제하거나 S5 manifest를 수정하지 않았다.

| 기존 S5 행 | 저장하는 데이터 |
|---|---|
| 캐릭터 skill config | `equipped_skills` 또는 commando의 `equipped_permanent`, `runtime_cooldown_multiplier`, `item_cooldown_multiplier` |
| smasher/viper/commando config의 추가 필드 | `item_skill_slot_bonus` |
| commando weapon controller | `permanent_owned`, `equipped_permanent`, `rental_weapons`, `base_weapon_runtime`, `current_weapon_id`, `prepared_stage_id` |

Stage 1은 지도에서 현재 전투 stage가 없어도 기존 명세를 조회하기 위한 값이다.
씰에서 모든 캐릭터의 stage 1~8 투영 결과가 같음을 확인한다. 스킬 cooldown
시계, 전투 FX, blacksmith 방패 상태 등 다른 S5 전투 행은 지도 장착 키에
들어가지 않는다. 기존 S5 경로가 계속 소유한다.

캡처는 준비된 registry 캐시를 읽고 S5 데이터 복사 함수를 사용한다. 복원은
전체 행·필드·타입을 검사한 후 배열/사전/스칼라를 설치한다. 다른 캐릭터,
누락 필드, 잘못된 타입, 비문자열/중복 초식은 거절한다. 이미지 처리·리소스
로드·초식 재획득은 이 owner의 역할이 아니다.

## 3. 복원 순서, 타락승, 보상 복구

생산 경로는 `flow.prepare_resume_snapshot` → snapshot progress → 기존
`_restore_runtime_perk_build_state` → `apply_unlock_save_snapshot`/`_sync_owner`
→ 기존 `_restore_active_item_build_state` → **장착 데이터 설치**다.
export 시 퍽 snapshot도 현재 owner에서 갱신하여 과거 노드의 퍽 이미지와
새 장착 이미지가 엇갈리지 않게 한다.

일반 장착 키가 있으면 일반 `runtime_perk_snapshot`과 장착 데이터가 정본이다.
`fallen_monk_runtime_snapshot`/`fallen_monk_skill_config_snapshot`은 다시
설치하지 않는다. 타락승 제안·완료 이력은 기존 노드 owner가 복원한다.
타락승 이력이 있는데 일반 퍽 이미지가 없는 불완전 새 payload는 거절한다.
키가 없으면 기존 타락승 복원 경로를 그대로 사용한다.

미완료 교환은 기존 stable-save 정책상 저장할 수 없는 진행 중 거래다.
S12가 이를 새로 직렬화하지 않는다. 실제 viper 타락승 full-slot 교환을
완료한 직후 NODE_MODAL을 저장하고 새 프로세스에서 정확히 복원했다.
별도로 5종 모두 오래된/중복 타락승 이미지와 일반 키의 공존을 검사했다.
실제 full-slot 타락승 거래의 5종 행렬까지 수행했다고 주장하지 않는다.

`tower_ascent_snapshot_restore_rollback.gd`는 취소/거절 전 원래의 전체 slice를
캡처하고, 다른 보상 동기화가 끝난 마지막에 되돌린다. S12 payload에서는
기존 commando 보상 경로의 unlock 재생도 우회한다. 준비 취소와 잘못된 payload
거절 후 원래 장착·컨트롤러·배율이 같고 unlock 호출 수가 0임을 확인했다.

## 4. 스키마 판정

**snapshot schema v12 유지.** 기존 open-ended `build_state`에 선택 키를
추가하는 데이터 보존이며, S1 외곽 envelope/codec/디스크 교체 계약의 변경이
아니다. 현재 RunState의 8~12 수용 정책을 수정하지 않았다. 키가 없는 v11/v12
실제 디스크 파일은 현재 장착을 유지한다. 기본 장착과 이미 선택한 비기본
장착 모두 5종에서 검증했다. 옛 저장에 없던 선택을 퍽 소유 목록으로 추측해
복구하지 않는다.

## 5. S12 씰 — 불씨 off/on, 캐릭터 5종

최종 양성 실행은 각각 독립 writer/reader 프로세스를 사용한다. 실제 획득
owner를 통해 `unlock_dalji_vision_chain_top`을 획득하고 NODE_MODAL을 생성해
S1 store에 기록한다. reader는 생산 flow를 복원하고 InfoOwner의 슬롯 source와
실제 `DaljiVisionChosikState.update`의 `activated` 결과를 확인한다.

| 실행 | writer | reader | supervisor | 실제 래퍼 exit / terminal |
|---|---|---|---|---|
| off | 77, `failures=[]` | 339, `failures=[]` | 11, `failures=[]` | 0 / `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |
| on | 77, `failures=[]` | 339, `failures=[]` | 11, `failures=[]` | 0 / `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |

두 실행 모두 `tower_ascent_equipped_chosik_resume_smoke: ok`가 있고,
writer/reader 실제 exit는 각각 0이다. 실행 시간은 off 55.3초, on 40.3초다.
원문: [off](qa_evidence/autosave_s12_20260914/logs/s12_selected_final_0.txt),
[on](qa_evidence/autosave_s12_20260914/logs/s12_selected_final_1.txt).

| canonical id | 양쪽의 `S12_MAP` | 양쪽의 `S12_PATH_PARITY` |
|---|---|---|
| smasher | `equal=true slot=true activated=true unlock_calls=0` | `equal=true` |
| viper | 위와 같음 | `equal=true` |
| soldier (commando) | 위와 같음 | `equal=true` |
| blacksmith | 위와 같음 | `equal=true` |
| optimus | 위와 같음 | `equal=true` |

S4/S5는 같은 writer 기대값 및 전체 `skill_config.get_snapshot()`과 비교한다.
S5 fixture는 생산 encounter/score/owner codec과 generation 1→2의 실제 디스크
계약을 사용한다. 신규 fixture가 실제 득점 이벤트까지 발생시키지는 않는다.
득점/serve의 전체 체크포인트 진입은 아래 기존 S5 형제 씰이 검증한다.

| 역레그 (`S12_REVERSE`) | 결함 주입과 검출 | off/on reader 단언 / 실패 수 | 실제 exit |
|---|---|---|---|
| `missing` | map payload에서 키 제거 → 장착/발동/기대값 불일치 | 각각 339 / 15 | 각각 1 |
| `order` | 먼저 설치하고 키 제거 → 실제 퍽 적용 뒤 probe가 장착을 지움 | 각각 339 / 5 | 각각 1 |
| `replay` | 복원 후 실제 unlock 재호출 → 호출 계수 위반 | 각각 339 / 16 | 각각 1 |
| `double` | 일반 복원 뒤 실제 monk restore를 재호출 → 오래된/중복 슬롯 | 각각 339 / 4 | 각각 1 |
| `legacy` | 키 없는 v11/v12 복원 후 장착 변조 → 현재 선택 유지 위반 | 각각 339 / 18 | 각각 1 |
| `weapon` | commando controller의 prepared stage 제거 → 전체 slice 불일치 | 각각 339 / 1 | 각각 1 |

12개 모두 writer 77개/실패 0, reader exit 1, supervisor 11개 중
`["actual child exit read","child terminal read"]`, terminal은
`Smoke summary: PASS=0 FAIL=1 TOTAL=1`이다. 실패 배열 전체와 자식 PID/exit는
[verification.json](qa_evidence/autosave_s12_20260914/verification.json)에 보존했다.
malformed-array 거절과 비기본 legacy 유지 검사까지 포함한 최종 339개 버전에서
역레그 6종을 off/on 모두 재실행했다. 이전 실행 로그도 보조 증거로 남겨 두되,
위 표와 verification의 `reverse_final_*` 결과는 최종 소스의 실제 종료 결과다.
동시 표준 래퍼의 빈 `.godot/codex_logs` 폴더 정리와 다음 실행의 준비가 겹쳐
on `missing`/`replay` 두 번은 자식 실행 전 경로/파일 오류가 났다. 이를 기능
역레그로 세지 않고 순차 재실행한 `_retry` 로그의 자식 단언/exit를 사용했다.
공통 래퍼의 폴더 정리 구현은 S12 범위 밖이므로 수정하지 않았다.

`double`의 4건은 4개 비commando config의 잘못된 슬롯을 검출한 수다.
commando는 기존 monk restore가 고정 초식 제거를 거절하므로 중복 배열을
만들지 못한다. 이 실제 동작을 실패 수 5로 부풀리지 않았다.

## 6. 실창 Vulkan 캡처

공개 메뉴의 **이어하기 → 실제 main.tscn bootstrap → 저장된 NODE_MODAL →
실제 캐릭터 정보 overlay**를 2020×1246 Vulkan framebuffer로 캡처했다.
캐릭터 정보창 전용 모형이나 합성 renderer가 아니다. 모든 최종 양성 캡처에서
`S12_VULKAN_CHECKS assertions=10 failures=[]`를 기록했다.

| 캐릭터 | 불씨 off | 불씨 on |
|---|---|---|
| smasher | [캡처](qa_evidence/autosave_s12_20260914/smasher_ember_off.png) | [캡처](qa_evidence/autosave_s12_20260914/smasher_ember_on.png) |
| viper | [캡처](qa_evidence/autosave_s12_20260914/viper_ember_off.png) | [캡처](qa_evidence/autosave_s12_20260914/viper_ember_on.png) |
| soldier | [캡처](qa_evidence/autosave_s12_20260914/soldier_ember_off.png) | [캡처](qa_evidence/autosave_s12_20260914/soldier_ember_on.png) |
| blacksmith | [캡처](qa_evidence/autosave_s12_20260914/blacksmith_ember_off.png) | [캡처](qa_evidence/autosave_s12_20260914/blacksmith_ember_on.png) |
| optimus | [캡처](qa_evidence/autosave_s12_20260914/optimus_ember_off.png) | [캡처](qa_evidence/autosave_s12_20260914/optimus_ember_on.png) |

[viper 키 제거 역캡처](qa_evidence/autosave_s12_20260914/viper_legacy_missing_equipped.png)는
기본 초식 3개·빈 슬롯 2개·무공 줄의 **비급 +** 메달이라는 사용자 결함을
재현한다. 양성에서는 달지 비전이 장착 줄에 있고 잘못된 비급 메달이 없다.
역캡처 단언은 10개 중 `learned Chosik survives full bootstrap` 1건 실패다.
확대 원본 검토와 [pixel_audit.json](qa_evidence/autosave_s12_20260914/pixel_audit.json)의
명시적 카드 ROI 검사도 수행했다. 10개 모두 해당 카드 내부의 어두운 픽셀 비율은
0.8323으로, 빈 배경과 구별된다. commando는 고정 초식 뒤 세 번째 카드,
나머지는 저장 순서가 뒤집힌 첫 번째 카드가 검사 영역이다.

**실창 래퍼는 RED다.** 양성 10개와 키 제거 역레그 모두 캡처 후 정상
ApplicationQuitCoordinator 종료를 요청하면 공통 NODE_MODAL teardown 오류
4건과 native exit `-1073740940` (`0xC0000374`)이 발생한다. PowerShell 래퍼는
이를 감추지 않고 exit 1로 반환한다. backtrace는
`tower_guardian_spring_presentation_state.gd:91`의 `_notification` →
registry `clear_all` → battle teardown이다. 이 owner는 S12에서 수정하지 않았다.
키 제거에서도 재현된 공통 종료 RED로 분리했으며, 새로 관측한 오류의 완전한
근본 원인이나 종료 수정까지 완료했다고 주장하지 않는다.

초기 soldier/blacksmith/optimus off에서 발생한 리소스 누락은 일치하는
task-local 캐시를 준비한 뒤 재실행했다. 위 최종 캡처 10개는 모두 종료 오류
4건만 남아 있으며, 초기 리소스 누락 결과로 화면 통과를 주장하지 않는다.

## 7. 표준 게이트와 선재/환경 RED

표준 smoke/warning/load 래퍼는 `D:/main/bosspong/godot`를 cwd로 실행했고,
후보는 `-ProjectPath D:/codex_tmp/bosspong_autosave_s10_20260913/godot`로
지정했다. 기본 test timeout 300초를 늘리지 않았다. supervisor는 후보의 정상
project root이고, 기존 S4 방식의 private descriptor/user directory는 새 프로세스
자식에만 쓴다. 사용자 저장을 대체한 private supervisor로 씰을 우회하지 않았다.
실제 main baseline은 `-ProjectPath D:/main/bosspong/godot`로 따로 실행했다.

| 형제 씰 | off/on 결과와 단언 |
|---|---|
| S0a | 616 / 실패 0, 각각 `ok` |
| S1 | 재실행 off 447 / 실패 0, on 447 / 실패 0 |
| S3 | off 1628 / 실패 41, on 1640 / 실패 41, 각각 래퍼 실패 |
| S4 | writer 15, reader 172, supervisor 9 / 모두 `failures=[]` |
| S5 | writer off 179/on 181, reader 170, wait 208, supervisor 16 / 모두 `failures=[]` |
| S6 | writer 257, reader 49, supervisor 9 / 모두 `failures=[]` |
| S7 | 84 / `failures=[]` |
| S9 geometry / serve / checkpoint | 8 / supervisor 18 / supervisor 18, 최종 모두 `failures=[]` |
| S10 | writer 82, reader 11, supervisor 13 / 모두 `failures=[]` |
| S11 | supervisor 51 / `failures=[]`, 기본 timeout 내 종료 |

off 최초 묶음은 `PASS=8 FAIL=4 TOTAL=12`, exit 1이었다. S1의 실제 사용자
저장 sentinel 변화 및 S9 두 테스트의 캐시 누락을 분리하고 해당 3개를 다시
실행해 `PASS=3 FAIL=0 TOTAL=3`, exit 0을 얻었다. on 전체 묶음은
`PASS=11 FAIL=1 TOTAL=12`, exit 1이다. 그러므로 형제 전체 래퍼 GREEN은 아니다.

S3는 지시문에 알려진 fb25 B 선재 RED다. 이번에는 실패 배열을 직접 비교했다.
실제 main의 off는 1628개 중 **40건** 실패이며, 후보의 41건에서 추가된 것은
`real user primary backup and tombstone unchanged` 1건뿐이다. 공통 40건은
production rest/campfire fanout 실패이고, 추가 1건은 live-save sentinel이다.
실행 중 다른 게임이 저장을 쓴 것으로 해석되며 정확한 외부 writer를 추적하지는
않았다. 후보/본 트리의 나머지 실패 배열은 동일하다. 실제 main S1은 447개 통과다.
따라서 “본 트리에서 동일한 41건”이라고 단정하지 않는다.

- 접촉 `.gd` 6개: `-Paths res://...` warning scan, exit 0,
  `checked 6/6`, `Godot warning scan passed with no GDScript warnings.`
- Headless load: exit 0, `Godot headless load check passed.`
- Harness: exit 0, `agent harness verification: ok`; 생성된 skill mirror 64개와
  verifier 테스트 10개 통과. canonical skill 소스 수정 없음.
- CI/pre-push: 같은 신규 smoke를 두 목록에 추가. stage된 immutable tree
  `508b186abb01cca75c77dab225d58b712dc0b053`에서 inventory exit 0,
  `tests=535 missing=5 allowed=5 new=0 stale=0 errors=0`, `Focused smoke inventory: ok`.
  기존 allowlist 5건은 유지했고 신규 누락은 없다.
- `git diff --check` 및 최종 `git diff --cached --check` 통과.
- 전체 warning baseline, nightly 전체 `*_smoke.gd`, 전체 pre-push suite는 미실행.
  위 focused 결과로 이를 대신하지 않는다.

모든 Godot validation은 `-AllowDuringPlay` guard, 검증된 BelowNormal,
PID/timestamp 고유 로그를 사용한다. 래퍼는 `finally`에서 caller priority를
복구한다. 사용자 게임/에디터를 종료하지 않았다. editor가 열린 동안 headless
import를 실행하지 않았고, 기존 트리에만 hash-compatible source/import를
제한적으로 준비했다. 초기 일반 신규-tree reserve gate는 80 GiB 여유 미달로
거절되어, 이미 존재하는 트리의 작은 hydration에 한정해 60 GiB floor와
256 MiB 작업 상한을 사용했다. 신규 트리 생성/대규모 cache 복제는 없었다.

83개 검토 source가 HEAD blob/LFS oid와 같은 SHA256임을
[materialized_source_audit.json](qa_evidence/autosave_s12_20260914/materialized_source_audit.json)에
기록했다. 27개 LFS materialization ghost status는 실질 diff가 없고 stage하지
않는다. `.godot` 캐시는 커밋 대상이 아니다.

## 8. 신규 씰이 고정하는 생산 전제

1. 캐릭터 canonical id는 `smasher/viper/soldier/blacksmith/optimus`다.
   commando의 config/controller prefix와 session의 `soldier` id는 다르다.
   출처는 `runtime_perk_character_context.gd`와 S5 `CHARACTERS`다.
2. 기본 목록을 fixture 상수로 복제하지 않고 실제 config에서 읽어 출력한다.
   이번 기준값은 아래 표와 같다. 선택한 순서를 역순으로 바꿔도 저장 순서를
   그대로 보존해야 한다.
3. 공통 달지 비전은 5종의 실제 catalog/unlock owner에서 획득 가능하고,
   정보창은 동일한 config의 `get_snapshot().equipped_skills`를 사용한다.
4. 달지 발동 proof는 실제 상태 owner에 modifier=true, `up_pressed=true`,
   ball_active=true, gauge=500, 높이 750을 전달한다. 장착이 없으면 발동하지
   않는다. 인간이 키를 눌러 장시간 플레이한 QA라고 주장하지 않는다.
5. `Arrival.find_initial_route_seed/advance_to_node_modal`은 실제 생성 그래프의
   guardian_spring NODE_MODAL에 도달해야 한다. 임의 phase 값만 세팅한 저장은
   사용하지 않는다. autosave 디스크 transport는 실제 S1 Store다.
6. viper 실제 monk 거래 fixture는 기본 3개 + 달지 + 각시탈로 full 5칸이
   되며, unowned 초식 제안과 40 무혼으로 교환을 완료할 수 있어야 한다.
   실제 arrival/action/confirm/update를 사용하고 달지를 제외한 슬롯을 교체한다.
   동기 fixture 구성 중 중복 worker 요청만 기존 `without_requests`로 억제한다.
7. monk 일반 정본 우선 검사는 5종에 오래된 중복 스냅샷을 고의로 넣는다.
   이는 과거 호환 데이터와의 충돌 probe이며 정상 획득 결과라고 주장하지 않는다.
8. 순서 probe는 실제 perk 적용을 호출한 뒤 추가로 배열을 지우는 subclass다.
   현재 모든 퍽 적용이 항상 장착을 지운다는 주장이 아니라 future synchronization
   덮어쓰기에도 설치 순서가 안전한지를 검증한다. unlock probe는 계수만 추가한다.
9. S5 character slice는 stage 1~8에서 동일해야 한다. 실제 main bootstrap이
   prepare된 registry owners를 제공해야 하며, 맵 export는 cached owner를 읽는다.
10. commando fixture는 stage 1 준비 후 `ak47` rental 1회/잔탄 7을 추가한다.
    장착 목록 외 controller의 소비 상태도 같아야 한다.
11. 배율 0.73/0.81은 별도의 순수 데이터 복원 probe 값이다. 실재 퍽 build나
    S4/S5 생산 동등성의 기대 배율로 사용하지 않는다.
12. v11/v12 missing-key saves는 현재의 기본 및 비기본 장착을 유지해야 한다.
    잘못된 새 payload와 키가 없는 legacy는 구분한다. S1 검사로 8~12 허용,
    7/13 거절 정책도 그대로임을 확인한다.
13. 새 child의 PID는 writer와 달라야 하고, 실제 exit/terminal/engine error
    검사를 함께 통과해야 한다. 불씨 설정은 `TOWER_ASCENT_EMBER_RULES=0/1`이다.
14. Vulkan QA는 실제 공개 menu entry와 `character_info_overlay.open` 경로를
    사용하며, framebuffer 2020×1246을 요구한다. private user data만 새로 만든다.

| config 출처 | 이번 실행의 기본 표시 초식 |
|---|---|
| `scripts/characters/smasher_skill_config.gd` | `drive`, `power_smashing` |
| `scripts/characters/viper_skill_config.gd` | `shadow_step`, `marshal_kick`, `blade_rush` |
| `scripts/characters/commando_skill_config.gd` | 고정 `supply_drop`, `emergency_supply`; `equipped_permanent=[]` |
| `scripts/characters/blacksmith_skill_config.gd` | `[]` |
| `scripts/characters/optimus_skill_config.gd` | `[]` |

## 9. 접촉 경로와 제외 범위

생산/검증/문서 접촉 경로 전체:

```text
.gitattributes
.github/workflows/godot-ci.yml
docs/godot_port_architecture.md
docs/godot_module_ownership_ledger.md
docs/tower_run_autosave_s12_implementation_report.md
godot/scripts/tower_ascent/tower_ascent_equipped_skill_snapshot.gd
godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd
godot/scripts/tower_ascent/tower_ascent_snapshot_restore_rollback.gd
godot/tests/tower_ascent_equipped_chosik_resume_smoke.gd
godot/tests/support/tower_ascent_equipped_chosik_fixture.gd
godot/tools/run_tower_equipped_chosik_resume_vulkan_qa.ps1
godot/tools/tower_equipped_chosik_resume_vulkan_qa.gd
godot/tools/run_pre_push_checks.ps1
docs/qa_evidence/autosave_s12_20260914/evidence_manifest.json
```

증거 폴더의 추가 파일 전체 경로·크기·SHA256은
[`evidence_manifest.json`](qa_evidence/autosave_s12_20260914/evidence_manifest.json)에
열거했다. PNG 11개는 LFS로 저장하며 runtime export tree 밖이다. 원본 실행
로그/exit receipt는 `D:/codex_tmp/s12_evidence_20260914`에도 보존한다.

수정하지 않은 범위: 초식/비급 획득 로직, 퍽 카탈로그, 타락승 교환 로직,
S5 owner manifest, stable_boundary 목록, S1 store/codec 디스크 계약, HUD 표시,
구 저장의 잃어버린 선택 추정 복구, 공통 NODE_MODAL 종료 오류, S3 fanout 선재
실패, 본 트리 통합/커밋/푸시. 이번 후보는 보고된 장착 데이터 누락의 복원
owner와 그 보상 복구 및 검증만 소유한다.
