# FB2-9 층 진입 타이틀 수리 보고

2026-09-05. 기준 HEAD `e23b152d3d782bcd463f774591cc65f223200082`.
브랜치 `codex/fb2-9-floor-entry-title-20260905`.
후보 워크트리 `D:\codex_tmp\bosspong_fb2_9_floor_entry_title_e23b152d3`.
본 트리 편집, 통합, 스테이징, 커밋, 푸시는 하지 않았다.

## 결론과 원인 프레임

이번 재현은 **조기 cancel이 아니라 검은 전환막 아래에서 정상 종료되는 결함**이다.
기존 조건 `map_visible == true`는 지도 페이드인의 시작 경계이며, 이 순간
`blackout_alpha == 1.0`이다. 여기서 타이틀 리빌이 전환 시계를 정지시켜
2초 내내 화면이 검었다. `title_alpha`만 검사하던 기존 씰은 이를 잡지 못했다.

수리 전 MainScene 창/Vulkan 재생 로그:
`godot/.godot/fb2_9_evidence/baseline_live_selection/frames.jsonl` 및
같은 폴더 `godot_29968_20260904200952707.log`.

| 층 | 시작 driver frame | 중간 캡처 frame | 종료 cancel engine frame | title / blackout / 유효 알파 |
| --- | ---: | ---: | ---: | --- |
| 2층 | 723 | 783 | 843 | 중간 `1.0 / 1.0 / 0.0` |
| 3층 | 1534 | 1594 | 1654 | 중간 `1.0 / 1.0 / 0.0` |

종료 스택은 두 층 모두 아래와 같다. driver frame은 테스트 tick 번호,
engine frame은 `Engine.get_process_frames()`이므로 서로 다른 시계다.

```text
cancel(pending=true, visible=true, elapsed=2.000000)
  <- finish
  <- _complete_pending_floor_reveal
  <- _update_map_transition_with_floor_reveal
  <- update_selective
```

수리 전 두 층 모두 `visible_frames=0`, `obscured_frames=119`,
`max_effective_alpha=0.0`. 임시 cancel 스택 계측은 원인 확인 후 제거했다.
초기 실창 실행에는 별도 `nekuring_cutin_art` 미시딩 오류 3건도 있었으므로,
그 실행을 깨끗한 환경 게이트 통과로 주장하지 않는다. 아래 의도적 RED는
시딩 완료 후 같은 원인만 복원하여 재확인한 결과다.

### handoff의 취소 후보 5곳 판정

1. 대기 리빌의 defensive cancel: 정상 60Hz 재현에서는 호출되지 않았다.
   다만 기존 1초 이상 delta fast-forward는 이 경로로 표시를 건너뛸 수 있어
   pending일 때 지도 페이드인 끝에서 멈추도록 함께 봉합했다.
2. `_open_node_modal`: 계측한 호출은 모두 `pending=false`. 실제 새 층 진입
   타이틀보다 먼저 죽이는 원인이 아니었으므로 cancel을 삭제하지 않았다.
3. `_complete_map_transition`: 타이틀 정상 종료 뒤 `pending=false`로 호출됐다.
4. `_finish_vertical_slice` / `_reset_runtime_state`: 재생한 전투·모달 복귀와
   종료 경계에서 `pending=false`. 기존 정리 동작을 유지했다.
5. `ending_progress:523`은 일반 보스 승리 경로가 아니라 `_enter_true_route_transition`
   (9층에서 선계 진입)이다. 일반 선택과 이 전환 모두 `update_selective`의
   `PHASE_MAP_TRANSITION` 분기에서 동일한 overlay runtime을 운전한다.
   이번 실제 생성 경로의 2·3층 gatekeeper 선택에는 pending이 정상 생성됐다.
   9→10층 별도 실창 플레이를 수행했다는 뜻은 아니다.

## 수리와 타이밍 결정

- 생산 소유자는 그대로 `tower_ascent_flow_map_overlay_runtime.gd` →
  `tower_ascent_transition_fade_state.gd` / `tower_ascent_floor_reveal_state.gd`다.
  `main.gd`나 renderer의 그림 순서를 우회하지 않았다.
- 새 층 pending 전환은 `battle_fade_out + map_fade_in` 끝(0.5초)까지 진행한 뒤
  정지한다. `map_visible && blackout_alpha == 0`에서 구름 걷힘/제목을 시작한다.
- **모달 전 표시**를 선택했다. 제목 완료/클릭 스킵 뒤 줌·이동·도착·모달/전투
  경로를 계속한다. 현재 생성기의 optional row는 앞 층 segment에 배치되므로
  2·3층 최초 진입은 gatekeeper 전투이며, 중간에 실제 상점/수련 모달도 통과한다.
- 전체 리빌은 기존 2.0초이며 빠른 페이드인·홀드·페이드아웃 포락선은 유지한다.
  완전 불투명 홀드만 별도로 2초 추가하는 미술/타이밍 개편은 하지 않았다.
  긴 중단 프레임이 표시 시간을 통째로 먹지 않도록 표시 delta를 0.1초로 제한한다.
  60/72Hz 누적 오차로 1 tick 늦게 끝나던 경계는 작은 epsilon으로 처리한다.
- 클릭은 리빌 완료에 소비되어 같은 클릭으로 경로 선택/드래그가 시작되지 않는다.
  종료/리셋 cancel은 보존하며 authoritative RNG를 새로 소비하지 않는다.
- 카탈로그가 현재 `LanguageSettings`의 7개 지원 locale을 사용한다.
  한국어 정본 12개를 보존하고 en/zh/ja/es/pt-BR/ru 이름 및 층 라벨을 추가했다.
  84개 이름의 존재·중복·엠대시 금지·실제 locale 전환을 검사했다.

## 생산 경로 씰과 역방향

새 `tower_floor_entry_title_production_smoke.gd`는 실제 MainScene의 registry가
소유한 flow를 사용한다. 실제 MapGenerator seed 1의 연결 가능한 경로를 검색하고,
합법 선택 콜백 `_resolve_route_target` → `update_selective` 전환 → 실제 노드 도착
→ MainScene ESC 모달 복귀 또는 전투 완료 API 재진입을 수행한다.
노드 floor 변경, 강제 리빌 timer, phase 주입, 전환 완료 함수 직접 호출은 없다.
계측하는 표시 알파는 `title_alpha * (1 - fullscreen_fade_alpha)`다.

```text
floor_01_expansion_route_01_lane_01
floor_01_expansion_route_02_lane_01
floor_02_route_01_lane_01
floor_02_gatekeeper
floor_03_route_01_lane_01
floor_03_route_02_lane_02
floor_03_gatekeeper
```

전투 완료는 실제 완료 API 경계에서 재생하며 전투를 수동으로 끝까지 플레이한
검사는 아니다. 선택 공의 물리 이동/충돌 이전 UI 입력까지 검증한 것도 아니다.
즉 MainScene 기반의 타깃 생산 흐름/렌더 검증이며, 전체 런 수동 QA와 구분한다.

의도적 RED: overlay runtime의 대기 전환 호출에서 hold 인자를 제거하고,
시작 조건을 기존 `map_visible`만 검사하도록 일시 복원했다. 나머지 수정은 유지했다.

```text
floor=2/3: duration=2.0, max_effective_alpha=0.0,
           obscured_frames=119, starts=1, visible_frames=0
visible/full-opacity/unobscured assertions: 각 층 3개, 합계 6개 실패
Smoke summary: PASS=0 FAIL=1 TOTAL=1
wrapper exit=1
```

RED 프레임: `godot/.godot/fb2_9_evidence/run_1649927/frames.jsonl`.
apply_patch로 원인 수정만 복구한 뒤 같은 MainScene 검사 재통과:

```text
floor=2/3: duration=2.0, max_effective_alpha=1.0,
           obscured_frames=0, starts=1, visible_frames=119
[FloorEntryProduction] combat_returns=4 modal_returns=3
[FloorEntryLocalization] locales=7 titles=84
[FloorEntryNegativePaths] skip_count=2 hitch_count=4 rng_unchanged=true
tower_floor_entry_title_production_smoke: ok
```

복구 GREEN 프레임: `godot/.godot/fb2_9_evidence/run_1731030/frames.jsonl`.
스킵 전후 경로 이력과 gameplay RNG가 같으며, 시작 전/진행 중 1.25초 지연
4건도 2·3층 제목을 유실하지 않는다. 기존 cloud 씰의 72Hz 완료 경계도 유지한다.
새 씰은 CI/pre-push 양쪽 같은 위치에 등록했다(380개 목록 일치).

## 검증 게이트와 실창 증거

| 게이트 | 결과 |
| --- | --- |
| 수정 복원 후 production + cloud 재검사 | `PASS=2 FAIL=0 TOTAL=2`, wrapper exit 0 |
| 주변 포함 11개 smoke | `PASS=9 FAIL=2 TOTAL=11`, wrapper exit 1; 아래 기준선 RED 2건 |
| 의도적 원인 복원 RED | `PASS=0 FAIL=1 TOTAL=1`, wrapper exit 1, 가림 검증 6개 실패 |
| touched `.gd` 6개 warning scan | 경고 없음, wrapper exit 0 |
| full warning scan | 재검사도 exit 1; 아래 무관한 기준선 상수 누락, 전체 GREEN 아님 |
| headless load | `graceful headless shutdown complete` / `Godot headless load check passed.`, exit 0 |
| CI/pre-push / harness | 380개 목록 일치 / `agent harness verification: ok`, exit 0 |
| diff check | exit 0, 공백 오류 없음 |
| MainScene Vulkan 2020×1246 | 타이틀 캡처 2장 직접 확인, wrapper exit 0 |

주변 9개 GREEN: production title, floor reveal cloud, walker zoom intro,
map overlay input, flow owner refactor, node modal shell, snapshot recovery,
ending choice, true ending. **11개 전부 GREEN이라고 주장하지 않는다.**

별도 기준선 재현: 수정한 runtime 4파일을 모두 apply_patch로 HEAD와 동일하게
되돌리고 `git diff --exit-code -- <4 paths>` exit 0을 확인한 뒤 실패한 두 씰만
재실행했다. `PASS=0 FAIL=2 TOTAL=2`, wrapper exit 1로 **동일한 실패**가 발생했다.
그 후 4파일을 수정본으로 복구했고, production/cloud 2개 및 touched 경고 스캔을
다시 통과했다(최종 프레임 `run_1056961/frames.jsonl`).

- `tower_ascent_map_overlay_render_smoke`: seed 83521 그래프의 모닥불 종류
  존재 요구가 실패. 수정 전/후 모두 동일한 1개 assertion.
- `tower_noncombat_node_background_retention_smoke`: rest 작업 수락/적용,
  `ROUTE_AIM` 복귀, playfield-flow 복귀 3개 assertion 실패. 수정 전/후 모두
  `phase=NODE_MODAL retained=rest playfield_flow=false`. 이번 범위에서 수정하지 않았다.

전체 warning scan 첫 실행은 3,894개 중 900..1,350 chunk에서 후보 캐시에 없는
`hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png`의 ctex 때문에
`online_match_renderer.gd:7` preload 오류로 wrapper exit 1. 원본/import 해시가
동일한 캐시를 보충한 후 같은 3,894개 전체 스캔을 재실행했다.
0..1,800 구간은 통과했고, 1,800..2,250 chunk에서 아래 기존 상수 누락으로
wrapper exit 1이 발생했다. fail-closed 중단으로 나머지 2,250..3,894는 검사되지
않았으므로 **전체 경고 스캔 GREEN/전체 검사 완료로 표기하지 않는다.**

- `tests/active_item_pokhwatan_rebrand_smoke.gd:51~54`: grenade renderer/drawer의
  `POKHWATAN_PROJECTILE_PATH`, `POKHWATAN_IMPACT_STAMP_PATH`,
  `POKHWATAN_EXPLOSION_STYLE`, `JINROE_TAN_EXPLOSION_STYLE` 누락.
- `tests/active_item_throw_dynamite_renderer_smoke.gd:27~65`: dynamite renderer의
  `POKRYEOL_HWATONG_*` projectile/stamp/flash/style/layer count 상수 누락.
- 이 테스트 2개와 직접 참조하는 renderer/drawer 3개의 내용은
  `git diff --exit-code HEAD -- <5 paths>` exit 0으로 기준선과 동일함을 확인했다.
  이 무관한 마이그레이션 결함은 타이틀 수리 범위 밖으로 남겼다.

실창 최종 증거 폴더: `godot/.godot/fb2_9_evidence/fixed_live_final/`.
로그 `godot_43492_20260904202812609.log`, `frames.jsonl`.
Godot 4.6.2, Vulkan 1.4.325, Forward Mobile, RTX 5070.
`FB2-9 floor entry MainScene Vulkan QA passed: captures=2`.

| 파일 | frame / title / blackout | SHA-256 |
| --- | --- | --- |
| `floor_02_title.png` | `798 / 1.0 / 0.0`, 2층 봉인된 용소 | `3DF35D64C1105B0D7FAAFB455F8A98063854173BC593CBE139434BBE4053CE80` |
| `floor_03_title.png` | `1608 / 1.0 / 0.0`, 3층 환몽인형각 | `68D539786203DF6020F968EC56EC21830975CC18A269A91D15ED5BBEFCEC8451` |

기존 전체화면 MainScene drawer의 지도 위에서 실제 텍스트를 캡처했다. 실제 게임
전체 해상도 2020×1246이며 별도 테스트가 제목만 직접 그린 스크린샷이 아니다.
실창 로그의 `WritheEmberMaterial: unknown preset 'smasher_void_phantom_writhe'`
경고와 새 MainScene 테스트 종료의 ObjectDB leak 경고는 별도 미해결로 남긴다.
wrapper는 이를 치명 오류로 분류하지 않으며 zero-leak 인증은 하지 않았다.

## 체크아웃·캐시·남은 범위

- 17,668개 tracked 파일의 완전 체크아웃 완료 후 tracked 삭제 0건 확인.
  baseline의 LFS 속성/비포인터 경고 366개는 별도이며 파일을 고치지 않았다.
- task-local 캐시는 donor source SHA-256 및 정규화한 `.import`가 일치하는 것만
  씨딩했다. 2,357개 import 검사, 2,591개 파생 파일, 12,139,886,020 bytes 복사,
  46개 불일치/미존재 건너뜀. 매니페스트는
  `godot/.godot/fb2_9_evidence/cache_seed_manifest.csv`.
- `nekuring_cutin_art` 한 건은 같은 source/import 해시를 가진
  `D:\codex_tmp\bosspong_stutter_l_rev2_eb5f443e2`의 ctex로 보충했다.
  전체 스캔 중 누락된 `hanmiryang_rear_cloud_idle`도 같은 donor와 해시 검증 후 보충.
  추가 missing-only 씨딩으로 44개 출력을 더 복사했고
  `cache_seed_supplement.csv`에 source/import SHA-256 및 donor를 기록했다.
  호환 donor를 못 찾은 viper chaos impact ctex와 smasher cutin ASTC 2개는
  임의로 생성/대체하지 않았다(해당 cutin의 데스크톱 BPTC는 존재).
  main의 편집 중 자산을 잘못 섞지 않았다. 클래스 캐시는 후보에 실제 존재하는
  4개 class/base/path만 등록했으며 다른 트리 WIP 전용 클래스는 제외했다.
- editor/game을 종료하거나 headless import를 실행하지 않았다. 캐시·로그·캡처는
  모두 task-local `.godot` 산출물이며 커밋 대상이 아니다.
- 제목 미술 개편은 범위 밖이다. 7개 언어의 12층 전체 실창 조판, 전 층 수동
  플레이, full-nightly 전체 smoke suite는 이번 타깃 검증으로 대체하지 않는다.
