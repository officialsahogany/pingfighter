# PW-3 HUD 범퍼 페이로드 A/B 구현 보고서 — 2026-09-15

## 인계 상태

- **review_pending**. 착지는 관제탑.
- 브랜치: `codex/stage1-hud-bumper-payload-20260915`
- 기준 HEAD: `59f74585639a943c3bd98c90bdb30864d543ed78`
- 구현·테스트 tip: **`81560f517167deb60c81af2b79e20c8afae44151`**
- 이 보고서는 위 구현 tip의 후속 문서 커밋이다. 최종 인계 SHA는 해당 문서 커밋을 포함한다.
- 격리 트리: `C:/codex_gate_trees/frame_cost_p1_20260911`
- 기존 깨끗한 게이트 트리를 새 브랜치로 전환했다. 전량 시딩·캐시 복사를 하지 않았다.
- 본 트리 `D:/main/bosspong` 파일 편집·스테이징·통합·푸시는 수행하지 않았다. 완료 전 조회한 본 트리 HEAD도 기준 SHA와 같다.

## 검증 판정

| 구분 | 결과 / 실제 종료 |
| --- | --- |
| 기능 GREEN | PW-1 / PW-2 A·B / rev1 / 인접 공 경로 / PW-3 합계 **29/29**, wrapper exit 0 |
| 반증 RED | 상대 조건 제거, 상한 제거, 직접 owner 기력 쓰기, 165° 복귀 **4/4 exit 1**. 각 원복 후 29개 GREEN |
| 로드 GREEN | `run_headless_load_check.ps1` exit 0, `Godot headless load check passed.` |
| 변경 파일 경고 GREEN | `run_warning_scan.ps1 -Paths … -ChunkSize 1`, **39/39**, GDScript 경고 0, wrapper exit 0 |
| 실창 GREEN | 1920×1080, Vulkan 1.4.325 / Forward Mobile / RTX 5070, 실제 엔진 PID 34376 BelowNormal, exit 0, `tree_quit` |
| 목록 GREEN | immutable staged tree `9a51272464410d305471a344f35cc6e4c0f4ea70`, CI/pre-push 561개, missing 5 / allowed 5 / new 0 / stale 0 / errors 0 |
| diff GREEN | 정확한 44개 구현 경로만 stage, staged `git diff --check` exit 0 |
| 도구 종료 RED 분리 | 39개를 한 프로세스에서 스캔한 첫 실행은 검사 종료 후 RID/resource 누수와 access violation(-1073741819). 파일별 독립 프로세스 재검증은 모두 정상 종료 |
| 기존 종료 경고 | Vulkan wrapper exit 0 뒤 ObjectDB 누수 경고는 남음. PW-2에서도 기록된 경고이며 이번 작업에서 수정했다고 주장하지 않음 |
| 미실행 | 전체 nightly / 전체 프로젝트 경고 스캔 / 온라인 실플레이 / 배치 C 이미지 생성 |

기능 로그는 `godot/.godot/pw3/final29.log`, 경고는 `warnings_isolated.log`, 로드는 `load.log`, 목록은 `inventory.log`에 보존했다.
전체 프로젝트 GREEN으로 확대 해석하지 않는다.

## 생산 경로와 소유권

`battle_scene_ball_update_driver.update_ball`
→ `ball_update_context` (wide Stage 1 범퍼·기력 최대치·표시 중인 변신 종류)
→ `ball_update_controller._build_frame_context`
→ `ball_motion_event_processor.step_motion / _process_hud_obstacle`
→ `hud_obstacle_payload_resolver.resolve`
→ scene snapshot
→ `battle_scene_ball_snapshot_applier`.

- 최종 타자는 `ball_intensity.get_last_hit_by()`에서 frame context의 `last_hit_by`로 들어온다. 서브 주체로 보정하지 않는다.
- driver의 owner/registry 전달은 의존성 dict를 복제한 임시 묶음에만 넣는다. 캐시 안에 scene/registry 참조를 남기지 않는다.
- 기력은 `result.snapshot.special_gauge`로 반환해 프레임 마지막 적용을 통과한다.
- 아이템은 실제 `active_item_runtime.use_slot(i, owner, registry)` → facade → slot controller → effect router를 호출한다.
  동기 호출 동안 실제 owner에 현재 ball snapshot 값을 제공하고, 아이템이 바꾼 값을 결과 snapshot에 합친다.
  보간·속도 제한용 프레임 내부 키처럼 owner에 없는 값은 건드리지 않는다.
  아이템 소모·전역 쿨타임·투척 예약은 기존 소유자에 그대로 남는다.
- hitstop의 실측 소유자는 지시문 예시의 feedback 객체가 아닌
  `round_flow_state.get_hitstop_state()` / `short_hitstop_state`이다.
  기존 `battle_frame_flow_controller._process_hitstop` 채널에 2 reference frames를 요청한다.
- ownership ledger와 architecture에 이 경계를 기록했다. `scenes/main.gd`는 수정하지 않았다.

## 페이로드 6종

| 충돌 ID | 타자·슬롯 조건 | 적용 |
| --- | --- | --- |
| player_gauge | boss | 기력 max, 전체 캐릭터 쿨타임 초기화, 표시 중인 Horn/Odin 쿨타임도 초기화 |
| player_dash | boss | 공통 플레이어 dash owner의 `refill_tokens()` |
| boss_orb | player | `boss_ai_state.refill_dash_tokens()`, 현재 max만큼 충전, charge timer 0 |
| skill_orb_i | boss + 실제 초식 + 봉인 아님 | 해당 초식의 `reset_slot_cooldown(name)` |
| item_slot_i | player 또는 boss + 아이템 있음 | 기존 실제 `use_slot`; false는 미적용, 소모도 없음 |
| boss_card_i | player + 실제 보스 스킬 ID | 해당 cooldown owner의 해당 스킬만 ready |
| 상하 캡·빈 슬롯·봉인 슬롯 | 모두 | 반사만 |

- 마지막 타자가 빈 문자열이면 아이템을 포함해 페이로드 없음.
- 큰 구슬 세 종류는 타자와 페이로드 성공 여부에 관계없이 반사 후 1.3배, 현재 frame `max_ball_speed` 이내로 제한하고 hitstop 2f를 요청한다.
- 작은 초식·아이템·카드·캡에는 가속·hitstop이 없다.
- 성공한 페이로드의 장애물별 시각을 저장한다. 499ms는 차단, 500ms는 허용, 다른 장애물은 독립적이다.
  실패한 아이템 사용은 debounce를 소비하지 않는다. 반사·기본 펄스는 매 접촉마다 유지된다.
- 실제 페이로드 성공 hit pulse는 1.0, 나머지는 0.58.
  충전에는 기존 `play_gauge_full`을 재사용한다. 아이템은 원래 사용 사운드 경로를 유지한다.
- overdrive 반사 알림과 기존 벽 금/chargebag 비적용 조건은 유지된다.

### 캐릭터별 공개 API 감사

| 캐릭터 / 표시 상태 | 쿨타임 소유자 | dash |
| --- | --- | --- |
| smasher | smasher_skill_state | smasher_dash_state |
| viper | viper_skill_state (Smasher 상속) | 동일 |
| soldier / commando | commando_skill_state (Smasher 상속) | 동일 |
| blacksmith | blacksmith_skill_state (Smasher 상속) | 동일 |
| optimus | 현 HEAD의 `get_skill_state_key`는 빈 문자열. 공통 쿨타임 state 없음 | 동일 |
| Horn Strawberry | horn charge / field / eat / bomb의 실제 state, cooldown-only 공개 reset 추가 | 기존 공통 owner |
| Odin | odins_eye_dark_swamp_state의 remaining frames만 reset | 기존 공통 owner |
| Baekrin mount | 두 소켓 모두 봉인 표시. 숨겨진 일반 초식으로 라우팅하지 않음 | 기존 공통 owner |

Smasher에 추가한 개별 erase API를 상속 캐릭터에서 검증했다. 사용 횟수 환급 listener는 호출하지 않는다.
Nimbus의 실제 `is_sealing_skill` 판정을 사용한다. 변신 쿨타임 reset은 진행 중인 기술/발사체를 취소하지 않는다.

보스 달지·각시탈·포도대장의 timer는 **경과 시간**이므로 `timer = duration`, ready=true이다.
산적은 **남은 시간**이므로 remaining=0이다. 알 수 없는 ID와 별도 동료 카드 ID는 거절한다.

## 충돌 영역·카드 순서·궤도

- 아이템 트레이를 실제 42×42 슬롯 rect와 노출된 상하 캡으로 나눴다.
  슬롯 옆 장식이 슬롯 면을 감싸는 별도 충돌체가 되어 페이로드를 가로채지 않게 했다.
- 보스 카드 목록은 선언 순서와 달리 **다음 발동 순으로 정렬**되고 이동 애니메이션을 가진다.
  renderer가 실제 그린 rect를 게시하고 HUD adapter가 해당 entry ID와 함께 field 좌표로 변환한다.
  움직이지 않는 동안에는 동일 immutable obstacle 배열을 재사용한다.
  물리 경로에서 카드 애니메이션을 진행시키지 않는다.
- 카드 테스트는 whip을 선언 순서와 반대로 맨 위에 놓고, 실제 detector/processor 충돌 후 whip만 ready가 되는 것을 확인한다.
  표시 중인 이동 rect, 반대 타자 거절, 캡 반사도 확인한다.
- `get_skill_orb_slot_layout(character, wide)`가 와이드 각도 표를 소유한다.
  5슬롯 스매셔 **205/238/271/304/337**, 세린 **195/227/259/291/323**.
  기존 다섯 번째 슬롯의 +5° 보정은 wide에서 제거했다.
  6슬롯은 기존 시작각 132°에 +40°를 적용한다. 760 경로의 시작각/보정은 유지한다.
- hover / tooltip / combo / card avoid / cluster bounds는 기존 공유 orbit/field-anchor 경로를 사용한다.
  Horn·Odin·Baekrin의 별도 슬롯 배열은 기존 배치를 유지한다.

### HUD 각도 리터럴 감사

`rg -n "165\.0|155\.0|198\.0" godot/scripts/hud` 결과 분류:

| 경로 | 분류 / 처리 |
| --- | --- |
| stage1_pillar_ui_layout | 165/155는 760 분기의 기존 값. wide 값은 205/195. MOBILE_LEFT_HUD_LIFT_BASE=155는 이동량 |
| smasher_skill_orb_layout | 165 기본값은 legacy fallback. wide context는 표/공유 anchor를 전달 |
| horn_strawberry_skill_pillar_renderer | 별도 4슬롯 변신 궤도의 155, 유지 |
| character_info_overlay_state / stats_presenter, scoreboard_overlay_renderer | 155는 패들 폭, 각도 아님 |
| runtime_perk_traditional_chrome / overlay_renderer, tooltip_effect_preview_renderer, stats_presenter | RGB 색상 채널 155/165/198, 각도 아님 |
| scoreboard_state | 165/60은 승리 유지 시간, 각도 아님 |

## A1–A8 판정

| 가정 | 판정 |
| --- | --- |
| A1 +40° | 위 5슬롯 각도·anchor equality GREEN. 760 별도 보존 |
| A2 상한 안에서 +30% | 20→26, max30에서 28→30 GREEN |
| A3 가속/hitstop은 타자 무관 | 빈 타자에도 큰 구슬 세 종류 모두 가속/2f, 페이로드는 없음 |
| A4 기존 채널 2f | 실제 frame flow 결과 true / true / false |
| A5 0.5초/장애물 | 499ms 거절 / 500ms 허용 / 독립 ID / reset cleanup GREEN |
| A6 빈 last_hit_by | 여섯 페이로드 없음. 서브 원점 fallback 없음 |
| A7 빈/봉인 슬롯 | 실제 config의 equipped_skills, 빈 아이템, Nimbus 봉인, Baekrin 봉인 검증 |
| A8 새 bitmap 없으면 null | 205_33_5 / 195_32_5 optional specs; 파일 부재 시 null, 경고 0. PSO도 cached nullable 경로 |

배치 C bitmap은 생성·반입하지 않았다. 찡그러짐 FX는 지시문에 명시된 별도 Claude 범위다.
기존 760 프레임 키와 경로를 보존하고 wide용 optional 키를 추가했다.

## 반증 기록

모두 최소 hunk 변경 → 지정 smoke → hunk 원복 순서로 실행했으며 후보 커밋에는 원복된 코드만 포함한다.

| 변형 | 테스트 / exit | 관측 실패 |
| --- | --- | --- |
| player_gauge 상대 조건 제거 | payload_resolver / 1 | own-player 적용, gauge result, all cooldown reset 3개 검출 |
| 큰 구슬 min cap 제거 | speed_cap / 1 | 큰 구슬 3종의 상한 초과 |
| result 기력 대신 owner.set | gauge_refund / 1 | frame end / next frame 최대 기력 모두 실패 |
| wide smasher base 165 복귀 | orbit_rotation / 1 | 표·5개 각도·전장 쪽 반구 검출 |

로그: `red_a_opponent.log`, `red_b_cap.log`, `red_c_refund.log`, `red_d_angle.log`.
각 wrapper terminal은 `Smoke summary: PASS=0 FAIL=1 TOTAL=1`.

## 실창 owner 전후와 픽셀

최종 로그:
[1920×1080 Vulkan 로그](../godot/.godot/pw3/run_31184_20260915102306456/stage1_1920x1080.log).

| 시점 | 기력 | 쿨타임 entries | 보스 토큰 | 아이템 수 | last_hit_by | 충돌 후 공속 |
| --- | --- | --- | --- | --- | --- | --- |
| gauge 전 → 후 | 40/500 → 500/500 | 5 → 0 | 1/1 | 0 | boss | 26 |
| boss orb 전 → 후 | 500/500 | 0 | 0/2 → 2/2 | 0 | player | 26 |
| item slot 전 → 후 | 500/500 | 0 | 2/2 | 1 → 0 | player | 20 |

- 기력 범위 변화 픽셀 **24,937**, 준비 상태 변화 슬롯 **5/5**, 보스 범위 변화 픽셀 **27,508**.
  숫자만으로 승인하지 않고 실제 전체 프레임을 열어 확인했다.
- 실제 grenade pending throw=1 → projectile=1. 투척 시작·투사체 캡처를 모두 보존했다.
- hitstop `[true, true, false]`, 고정 위치 `(216.3, 650)`.
- 첫 실창 실행도 GREEN. 최종 실행은 임시 deps 참조 정리와 공유 각도 표 정리까지 포함한다.

| 캡처 | SHA-256 |
| --- | --- |
| [기력 충돌 후](<../godot/.godot/pw3/captures/pw3_final_(1920, 1080)_gauge_after.png>) | EB608E58E5E603A8535E7BD55E30D2098EAA74547600828FF29760FED7B86A91 |
| [보스 충돌 후](<../godot/.godot/pw3/captures/pw3_final_(1920, 1080)_boss_after.png>) | 3573CB5EC6B1AEA174C7B70578FF356A9185C2A4164F8EFA1CB55D04944168D9 |
| [실제 수류탄](../godot/.godot/pw3/captures/pw3_final_dalji_stage1_1920x1080_item_projectile.png) | BBE7438B625876A727A0C68A23E7AB09F9649B1F7B7BE898AE3FA6B2EE715449 |

기력·보스·아이템 before, item_windup, rally, wall_flash, victory_loot, route 전후도 같은 디렉터리에 있다.
캡처·로그는 보존한 격리 트리의 ignored 증거이며 커밋에는 코드·테스트·문서만 포함한다.

## PW-2 씰 개정과 재실행

| 기존 씰 | 필요한 개정 |
| --- | --- |
| hud_obstacle_ball_bounce | 큰 구슬 기대 속도 20→26. 중앙 item_tray 타격 ID를 item_slot_1로 변경. 20접촉 탈출 시험도 실제 슬롯 면 사용 |
| battle_hud_obstacle_layout | 고정 트레이 2개 대신 슬롯+캡 수, 공유 트레이 안의 각 face/cap 검증 |
| stage1_hud_obstacle_vulkan_qa | 단일 boss_card_tray 대신 개별 카드의 실제 표시 rect 비교 |
| 나머지 | 기대 계약 수정 없이 재실행 GREEN |

760 context key와 36-step 결과 byte SHA는 그대로
`3afce33d2fc2fd9b31527065c6e9b14a088c212f52fb6fb68a0fd86731980677`.
실제 20접촉 탈출은 `contacts=20 corrections=1 velocity=(20,-1.5)`.

29개 목록은 `final29.log`에 테스트별 terminal/exit와 함께 있다:
PW-1 9개, PW-2 A 4개, rev1 3개, 공 의존성/driver 3개,
PW-2 B 3개, Horn/Odin HUD 2개, PW-3 신규 5개.

## 재현 명령

격리 트리 `godot/`에서:

```powershell
./tools/run_smoke_tests.ps1 -PerTestTimeoutSec 90 -Tests @(
  'res://tests/hud_bumper_payload_resolver_smoke.gd',
  'res://tests/hud_bumper_speed_cap_smoke.gd',
  'res://tests/hud_bumper_gauge_refund_smoke.gd',
  'res://tests/skill_orb_orbit_rotation_smoke.gd',
  'res://tests/boss_card_per_slot_bumper_smoke.gd'
)
./tools/run_headless_load_check.ps1
$pw3Paths = git -C .. diff --name-only 59f745856..81560f517 -- '*.gd' |
  ForEach-Object { 'res://' + $_.Substring(6) }
./tools/run_warning_scan.ps1 -ChunkSize 1 -Paths $pw3Paths
./tools/stage1_hud_bumper_payload_vulkan_qa.ps1 -Tag review
./tools/verify_focused_smoke_inventory.ps1 -Treeish 81560f517
```

wrapper는 `-AllowDuringPlay`, BelowNormal, PID/시각 고유 로그, finally 우선순위 복원을 사용한다.
사용자 게임/에디터를 종료하지 않았고 headless import도 실행하지 않았다.
