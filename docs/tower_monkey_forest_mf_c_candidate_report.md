# MF-C rev2 빠나몽 게스트 후보 보고

## 현재 후보: 2026-09-13 리베이스

기존 `D:\codex_tmp\bosspong_tower_monkey_forest_c_20260912`와
`codex/tower-monkey-forest-c-20260912` 브랜치를 재사용했다.
rev1 `6eb6c9302470a13ac50b19b360271ae49fa9b83b`의 세 커밋을 지정 기준
`670d2a64a9beb6daaa1c93e6719b9534b71559d4` 위로 리베이스했다.
원래 tip은 `codex/tower-monkey-forest-c-rev1-20260912`에 보존한다.
상태는 **review_pending**이며 본 트리 편집·착지·푸시는 하지 않았다.

| 커밋 | 역할 |
|---|---|
| `ea05b7e880f27ef6bcf594972a02fefc8590138d` | C-1: 저장 v12와 실제 인카운터 승리 대기 영수증 |
| `0c8930a0aabe568ac3238b87da8d5bcee10aab7d` | C-2: 공통 배틀 부트 동행 활성화·개인 상태 보관 |
| 이 보고서를 포함하는 마지막 커밋 | C-3: 해제·복원, 실제 이벤트 흐름과 렌더 재검증 |

### 정합 내용

- `complete_combat_victory`의 실제 `monkey_forest` 영수증이 적용될 때만
  `monkeyring/pending`을 지급한다. C-1 씰은 MF-B의 실제 인카운터 카탈로그를
  사용하며 산적 선택·패배·중복 결과에서는 지급하지 않는다.
- MF-A 서술자는 `Catalog.new(descriptor_override)` 테스트 스텁으로 유지한다.
  생산 서술자·노드 풀·대사·자산 등록은 추가하지 않았다.
- MF-B의 노드별 불씨 3~4 영수증, `resolve_encounter(id, node_id)` 투영을 보존했다.
  기존 게스트 해제 뒤 새 승리 대기를 기록하는 순서를 실제 이벤트 모달 진입으로
  검사한다. 기존 게스트가 있는 경우와 없는 경우 모두 저장·복원·재지급 차단을 검사했다.
- 공용 `tower_event_combat_identity`와 산적·원숭이 소유자는 기준 커밋 그대로다.
  적 원숭이 identity와 아군 게스트는 독립이며, 이벤트 종료 후 게스트가 활성이어도
  일반 Stage 2 identity로 돌아간다. 기존 공유 파이프라인의 산적·일반·원숭이
  6회 전환과 프레임 10/11의 바나나 0/1개도 재검증한다.
- 체크포인트 충돌은 산적의 퇴역 저장 필드 호환 처리와 MF-C의
  `GuestCheckpoint`를 모두 보존해 해소했다. CI/pre-push 목록과 소유권 문서의
  양쪽 추가 항목을 모두 유지했다.
- 기존 이벤트 등록·종료 씰 두 곳의 저장 키 수 기대값을 56에서 57로 갱신했다.
  등록 씰은 산적 저장의 `guest_guardian`이 빈 값이라는 내용도 검사한다.

### rev2 검증

원본 wrapper 출력·실제 exit 파일·범위 비교·캐시 해시 기록은
`D:\codex_tmp\mf_c_rev2_20260913`에 보존한다. 최종 실행은 BelowNormal을
검증한 작업 래퍼에서 저장소의 `-AllowDuringPlay` 선언 래퍼를 호출하며,
고유 로그와 `finally` 우선순위 복원을 사용한다. headless import는 실행하지 않았다.

| 검사 | 결과 / 증거 |
|---|---|
| 최종 포커스 16개 | `focused_final`: wrapper 0, `Smoke summary: PASS=16 FAIL=0 TOTAL=16`, ObjectDB 경고 0 |
| MF-C 3개 | 저장 68, 단독 동행 47, 종료·실제 이벤트·복원 74 assertions |
| 실제 승리 훅 역방향 | `reverse_hook`: wrapper 1, PASS=0 FAIL=1; `DetachedGuestReceipt`가 지급 콜백을 삼키면 대기·게스트 ID 검사가 실패 |
| 경고 | `warning_final`: wrapper 0, 24 scripts, `Godot warning scan passed with no GDScript warnings.` |
| 헤드리스 | `load_final`: wrapper 0, graceful shutdown marker와 `Godot headless load check passed.` |
| MF-C Vulkan | `vulkan01`: wrapper 0, `lingpet_guest_companion_visual_qa: ok`, 2020×1246, 120.003초, 생명력 25→25, 개인 상태 복원 |
| MF-B Vulkan | `monkey_vulkan_accepted`: wrapper 0, `tower_monkey_combat_visual_probe: ok`; 프레임 10/11/12 바나나 0/1/1, 일반 테마 복귀 changed_pixels=0 |
| 하네스 | `harness02`: wrapper 0, `agent harness verification: ok`; 누락된 ignored skill mirror만 생성 |
| CI/pre-push | `inventory01`: wrapper 0, 510 tests, errors=0; 기존 명시적 allowlist 5개 유지 |

`focused01`은 PASS=14 FAIL=1이었다. 실패는 위 저장 키 수 56 기대값이며
원본 실패 로그를 보존하고 수정 후 재실행했다. 처음 실행 파일 탐색 중 우선순위가
Normal이었던 진단 실행과 최종 BelowNormal 증거를 구별한다.

MF-C 네 캡처를 직접 열어 빠나몽 본체·3성 카드 네 장·120초 뒤 생명력 유지·
정보창의 빠나몽 표시·종료 뒤 수호령 없음 및 이동속도 4.00 복원을 확인했다.
생산 MainScene/공통 로더/수호령 업데이트/HUD/정보창을 사용하며, 공과 점수만
정지한 기능·픽셀 QA다. 단독 실전 성능이나 콜드 진입 성능은 봉인하지 않는다.
Vulkan 종료의 `ObjectDB instances leaked at exit`, `PrewarmColdInstantiate`,
미등록 `smasher_void_phantom_writhe` 프리셋 경고는 rev1에도 남았던 미봉인 항목이다.
초기 `focused01`의 산적 타격 씰에도 종료 ObjectDB 경고가 한 번 출력됐으나
최종 `focused_final` 16개에서는 0이었다. Vulkan 전체 프로세스 누수 0은 미봉인이다.

MF-B 최종 캡처는 `.godot/codex_captures/mf_b_19340_20260912235959055/`에 있다.
프레임 10·11과 포효 캡처를 직접 열어 투사체·황색 포효·두 카드·옛 정글 테마를
확인했다. MF-ART 미착지에 따른 적 기본 시트 폴백을 유지하며 최종 원숭이 아트로
승인하지 않는다. 테마 픽셀 비교는 기준 renderer 두 개와 배경·잎 여섯 셀만의
비교이며 애니메이션 HUD·배우 전체 동일성을 주장하지 않는다.

리베이스 전 자산 내용 전체 `git diff --quiet`는 0이었다. 2,231개 LFS 실물화
파일 정보만 갱신했고 인덱스 tree `4f7c2661d3141c6651f51d26183d2496bf7af252`가
그대로임을 확인했다. 추가 캐시는 소스 SHA256·정규화 `.import` 설정이 일치한
8,067,856바이트를 복사했다. 추가 MF-B Vulkan에서 드러난
`lingpet_acquire_resonance_backplate_imagegen_v1.png` 캐시 누락은 본 트리와
소스 해시가 달라 복사를 거부했고, 소스·설정이 일치하는 기존 MF-B 격리 트리에서
1,185,652바이트를 보충했다. 누락 오류 3개를 감지한 앞선 두 Vulkan 실패 로그를
보존한다. 기존 16GiB 계획과 80GiB 잔여 정책을 유지한다.
캐시·캡처·원본 로그는 커밋하지 않는다.

## MF-C rev1 기록 (6eb6c9302, 이전 기준과 검증)

요청 기준 HEAD `11ff0a545f924185f890bf24e067ccbbf74205d0`에서 분기했다.
브랜치는 `codex/tower-monkey-forest-c-20260912`, 워크트리는
`D:\codex_tmp\bosspong_tower_monkey_forest_c_20260912`이다.
본 트리 편집·통합·푸시 없이 후보로 보존하며 착지는 관제탑이 담당한다.

| 커밋 | 내용 |
|---|---|
| `4f88f1ecd05cbfd01a50c1c73694a4f8a3d03137` | C-1: 승리 1회 대기 영수증, 저장 v12, 구버전 빈 값 호환, 스텁 씰 |
| `80734411cf33e587590d5b0d6a0566fc4a1ae6f9` | C-2: 공통 배틀 부트 자동 소환, 고정 프로필, 개인 상태 보관, 생명력 면제, 수납 차단, 카드 4장 |
| `6eb6c9302470a13ac50b19b360271ae49fa9b83b` | C-3: 승리·최종 패배·리셋 해제, 보석 재도전 유지, 전투 체크포인트 복원, 렌더 및 회귀 씰 |

## 구현 계약

- MF-A/B의 노드·인카운터 카탈로그는 수정하거나 가져오지 않았다.
  `complete_combat_victory`의 적용된 트랜잭션이 `encounter_id == "monkey_forest"`이면
  `monkeyring/pending`을 기록한다. 씰만 `Catalog.new(descriptor_override)`와
  스텁 인카운터를 사용한다. 선택·패배는 지급하지 않으며 중복 승리는 재지급하지 않는다.
- 공통 스테이지 전환의 매치 리셋 뒤, 시각 자산 프리웜 전에 게스트를 세운다.
  개인 로드아웃 캐시를 만들지 않는 게스트도 시각 프리웜 완료 후 로딩을 끝낸다.
- 게스트 사양은 `lingpet_guest_companion_state.gd::SPEC` 한 곳에 있다.
  파초미끄럼·산왕호령과 순풍걸음·별빛추적은 각각 3성, 슬롯 2/2이며
  기존 레일에 패시브 카드 두 장과 성급 배지를 더해 총 네 장을 표시한다.
  순찰속도 ×1.15, 방어율 0.24, 피격 기력 +40이다.
- 컬렉션·개인 저장·도감 발견·강화 획득 경로에는 게스트를 넣지 않는다.
  Ctrl/R3 토글은 조용히 소비하며 생명력 0에서도 강제 수납하지 않는다.
- 개인 수호령이 대기 중 새로 생긴 경우 프로필·수납·생명력·스킬 소비·이동 상태를
  보관한다. 종료는 개인 저장 마이그레이션을 재실행하지 않고 중단 상태를 복원한다.
  보행형 마리보와 비행형 라비의 저장 이미지 복원을 검사했다.
- 일반 승리 노드 해결, 이벤트 승리 모달 진입, 최종 패배 정산, 런 리셋에서 해제한다.
  이벤트 승리에서 기존 게스트를 먼저 해제하므로 같은 결과가 새 대기를 지급해도
  그 대기를 지우지 않는다. 보석 소비 후 재도전은 `active`를 유지한다.
- 전투 저장은 개인 수호령 이미지와 별도의 `guest_runtime` 소비 이미지를 저장한다.
  생산 `finish_restore`가 개인 소유자를 복원한 다음 게스트를 재설치하고 두 액티브의
  쿨다운·공유 쿨다운·발동 횟수를 복원한다. 바나나·포효·잔광은 기존 정리 소유자로
  제거하고 등록된 수호령 루프 정지 메서드를 재사용한다.

## 검증

원본 로그와 wrapper exit 파일은 `D:\codex_tmp\mf_c_20260912`에 보존했다.
일반 검사는 `-AllowDuringPlay`를 선언한 저장소 wrapper로 실행했고 BelowNormal 우선순위,
고유 로그, `finally` 복원을 사용했다. headless import는 실행하지 않았다.

| 검사 | 결과 / 증거 |
|---|---|
| 저장·승리 스텁 | 56 assertions, `tower_monkey_guest_save_smoke: ok` |
| 단독 게스트 | 47 assertions, 생명력 0 및 양수 각각 120초 진행, 카드 배지·프리웜·개인 복원, `lingpet_guest_companion_smoke: ok` |
| 종료·전투 복원 | 41 assertions, 생산 승리·최종 패배·보석 소비·리셋·`finish_restore`, `tower_monkey_guest_lifecycle_smoke: ok` |
| 반복·누수 | 최종 코드의 `accepted_seal1` / `accepted_seal2` / `accepted_seal3` 모두 wrapper 0, `Smoke summary: PASS=3 FAIL=0 TOTAL=3`, ObjectDB 경고 0 |
| 음성·수호령 회귀 | `regression01`: PASS=20 FAIL=1 TOTAL=21. 실패한 대형 egg runtime은 아래 기준선 RED로 분리 |
| 산적·오디오·전투 저장 | `existing_focus`에서 각 terminal `: ok`. 전투 저장 supervisor 16 assertions 및 자식 write/read/wait 검사 통과 |
| 보석 패배 회귀 | 초기 빈 게스트 종료 호출의 FakeRegistry 오류 수정 후 `fixes01`: PASS=3 FAIL=0 TOTAL=3 |
| 경고 | `final_warning`: 22 scripts, wrapper 0, `Godot warning scan passed with no GDScript warnings.` 이후 변경 3개는 `last_warning` wrapper 0 |
| 로드 | 최종 코드 `accepted_load`: wrapper 0, `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` |
| 공백·충돌 표식 | 변경 소스·문서·검증 도구의 `git diff --check` exit 0 |

역방향 검사는 잘못된 상태에서 허용을 기대하는 카운터픽스처로 실행했다.
`c1_reverse`, `reverse_pending`, `reverse_egg`는 wrapper 1이며 각각
`RED invalid guest status must not encode`, `RED missing pending blocks guest entry`,
`RED guest rejects egg acquisition`을 출력했다. 정상 구현 파일은 역방향 검사로 바꾸지 않았다.
`reverse_cleanup`도 wrapper 1이며 승리·최종 패배·리셋 각각에서
`RED resolved node must release guest`를 출력했다.

`lingpet_egg_runtime_smoke`의 후보 실패 6건(부화 후 정보창 제목, BALL_OWNER 슬롯 해제,
두 번째 박치기 windup·쿨다운·요청 소비·애니메이터 프레임)은 기준 HEAD의 EggRuntime,
CurrentProfile, DurationState, GuardianRunState를 사용하는 복사 픽스처에서도 전부 재현됐다.
기준선은 추가로 무작위 부화 액티브 슬롯 기대값 1건이 실패했다.
`baseline_compare.json`의 `candidateOnly`는 빈 배열이다. 기준선 복사 소스는
외부 evidence 폴더에 보존했고 후보 트리에서는 제거했다. 기존 전체 수호령 GREEN이나
nightly 완료를 주장하지 않는다.

## 화면 증거와 범위

Vulkan Mobile, 2020×1246에서 생산 MainScene·공통 전환 로더·수호령 업데이트·HUD를 사용한다.
공과 점수 시뮬레이션만 고정하고 수호령은 실제 벽시계 120초 동안 갱신한다.
정보창은 생산 CharacterInfoOverlay를 렌더한다. 이는 시각·생명력 기능 증거이며
단독 레인의 실전 플레이 성능이나 최초 프레임 I/O 비용 측정은 아니다.

캡처 디렉터리: 워크트리 `godot/.godot/codex_captures/mf_c/`.
`guest_entry.png`, `guest_120s.png`, `guest_info.png`, `restored_info.png`를 보존한다.
최종 `visual09` wrapper exit 0, `lingpet_guest_companion_visual_qa: ok`,
`MF-C guest Vulkan visual QA passed.`를 확인했다. 출력은
`wall_seconds=120.007 pool_before=25.000 pool_after=25.000 restored=true`다.
캡처를 직접 열어 빠나몽 본체, 3성 배지 네 개, 120초 뒤 동일한 생명력 막대,
종료 뒤 수호령 없음과 원래 이동속도 4.00 복원을 확인했다.

전체 MainScene 캡처 프로세스 종료에는 `ObjectDB instances leaked at exit` 경고가 남는다.
캐시 해제와 45프레임 정리 대기 후에도 재현되며 누수 소유자는 아직 귀속하지 않았다.
따라서 시각·생명력 검증은 통과했지만 **전체 Vulkan 프로세스 누수 0은 미봉인**이다.
위의 세 차례 집중 씰 누수 0과 구별한다. 또한 기존 `PrewarmColdInstantiate` 및
`WritheEmberMaterial: unknown preset 'smasher_void_phantom_writhe'` 경고가 출력되어
콜드 진입 성능 GREEN은 주장하지 않는다.

문서 기본 C 접점 밖의 실제 변경 경로는 다음과 같다. 새 `.gd`에는 대응 `.uid`도 포함한다.

- 공통 부트: `godot/scripts/core/battle_scene_match_event_driver.gd`.
- 종료·복원: `godot/scripts/tower_ascent/` 아래
  `tower_ascent_event_combat_lifecycle.gd`, `tower_ascent_flow_ending_progress.gd`,
  `tower_ascent_flow_runtime.gd`, `tower_combat_checkpoint_gate.gd`,
  `tower_combat_owner_checkpoint.gd`, 새 `tower_guest_guardian_lifecycle.gd`.
- 수호령: `godot/scripts/lingpet/` 아래 `lingpet_current_profile.gd`,
  `lingpet_duration_state.gd`, 새 `lingpet_guest_companion_state.gd`,
  새 `lingpet_guest_companion_checkpoint.gd`.
- 표현·정리: `godot/scripts/stages/common/lingpet_rail_card.gd`,
  `godot/scripts/audio/gameplay_loop_audio_cleanup.gd`.
- 씰: `godot/tests/tower_monkey_guest_save_smoke.gd`,
  `godot/tests/lingpet_guest_companion_smoke.gd`,
  `godot/tests/tower_monkey_guest_lifecycle_smoke.gd`.
- 검증 도구: `godot/tools/lingpet_guest_companion_visual_qa.gd`,
  `godot/tools/run_lingpet_guest_companion_visual_qa.ps1`,
  `godot/tools/run_pre_push_checks.ps1`, `.github/workflows/godot-ci.yml`.
- 소유권 문서: `docs/godot_port_architecture.md`,
  `docs/godot_module_ownership_ledger.md`, 이 보고서.

`scenes/main.gd`는 수정하지 않았다.
rev1에서 유보했던 실제 MF-B 인카운터 연결 씰은 이번 rev2 지시로 위와 같이 완료했다.
MF-A 서술자 스텁 규칙은 유지한다.

캐시는 소스 SHA256과 정규화한 `.import` 설정이 일치하는 로컬 아티팩트만 별도로 복사했다.
초기 12 GiB에서 16 GiB로 예산을 선언·기록했고, 일부 기준선 자산은 동일 해시를 가진
다른 기존 워크트리에서 가져왔다. 캐시·QA 캡처·원본 로그는 커밋하지 않는다.
