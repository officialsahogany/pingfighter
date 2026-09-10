# S7 재개 진입 로고·BGM 수리

기준은 작업 시작 시 본 트리 HEAD `5c1a2dc19611bf685ce0080fb95ebef7aba80e85`.
브랜치 `codex/autosave-s7-resume-entry-polish-20260911`, 작업 트리
`E:/codex_tmp/bosspong_autosave_s7_5c1a2dc19`. S5/S6 후보를 가져오지 않았다.
본 트리 편집·통합·푸시는 없다. 이 보고서는 격리 후보의 결과다.

## 구현과 생산 경로

- `main_menu_scene._on_start_pressed`가 `run_entry.install`을 먼저 호출한다.
  install의 기존 `consume_skip_battle_logo_once`는 유지했다.
  그 뒤 `_start_character_select_entry_transition`에서 재개도 새 요청을 세운다.
  실제 소비자는 `battle_scene_ready_lifecycle.ready`이며 로고 `begin`을 생략한다.
- `tower_ascent_resume_entry.fail`과 `fallback_once`가 미소비 요청을 지운다.
  install/ready 사이 실패와 실패 이후 늦은 요청을 각각 봉인한다.
- `battle_scene_match_flow_driver.try_start_tower_resume`는 활성화 직전에
  `game_audio.begin_resume_menu_bgm_handoff(owner)`를 호출하고, 실제
  `activate_prepared_resume` 결과로 핸드오프를 확정/취소한다.
- `audio/resume_menu_bgm_handoff.gd`가 활성화 성공과 재생 성공을 함께 기다린다.
  `game_audio.play_bgm` 및 `play_stage_bgm`의 기존 반환값을 그대로 전달하며,
  성공 뒤에만 재생 시작을 알린다. `stop_bgm`은 대기 중 재생 상태를 지운다.
  조건이 모이면 기존 `MainMenuAudioController.release_preloaded_bgm_player`가
  실제 상주 플레이어를 정지하고 해제한다. owner는 WeakRef이며 트리 이탈 후
  다른 화면의 플레이어를 해제하지 않는다.

| 목적지 | 실제 음악 시작 경로 | 메뉴 BGM 해제 시점 |
|---|---|---|
| 노드 모달·지도 전환 | `activate_prepared_resume` → `_activate_restored_snapshot` → `_start_tower_node_bgm` → `GameAudio.play_bgm` | 재생 성공 후 활성화가 성공 반환했을 때 |
| 기존 COMBAT 재개 | 저장된 미해결 이벤트의 route callback → `begin_tower_boss_transition` → 스테이지 로더 → `GameAudio.play_stage_bgm` | 활성화 성공 후 로더가 음악을 켤 때 |
| 준비 대기·활성화 거부·실패 폴백 | 실패 또는 재시도 경로 | 해제하지 않음. 활성화 도중 잠시 음악이 시작됐다가 거부된 경우도 취소 |

`try_start_tower_resume`의 bool은 분기 처리 여부이지 음악 시작의 증거가 아니다.
따라서 그 bool이나 `activation_count`만으로 메뉴 BGM을 해제하지 않았다.
핸드오프는 음악을 선택하거나 재생하지 않는다. `_battle_bgm_started`와
`start_battle_bgm`은 수정하지 않았고, 이미 성공한 재개/음악 시작을 반복하지 않는다.

## 검증 결과

**종합 판정: 기준 리소스 누락으로 표준 게이트 RED, 격리 후보 review_pending.**
S7 기능 단언의 통과를 스모크 래퍼 통과나 실창 수용으로 올려 적지 않는다.
실행 원문과 실제 종료 코드는 [evidence.json](qa_evidence/autosave_s7_20260911/evidence.json)에 보존한다.

| 검사 | 실제 terminal / 단언 | 실제 종료 코드와 판정 |
|---|---|---|
| S7 불씨 OFF | `S7_CHECKS assertions=84 failures=[] ember=off reverse=` / `S7_CHILD: ok` | child 0, wrapper 1; `PASS=0 FAIL=1 TOTAL=1` |
| S7 불씨 ON | `S7_CHECKS assertions=84 failures=[] ember=on reverse=` / `S7_CHILD: ok` | child 0, wrapper 1; `PASS=0 FAIL=1 TOTAL=1` |
| 접촉 경고 검사 | `gd_warning_scan: checked 8/8`, `Godot warning scan passed with no GDScript warnings.` | wrapper 0 |
| 헤드리스 로드 | `graceful headless shutdown complete`, `Godot headless load check emitted an error despite exit code 0` | engine 0, wrapper 1 |
| S4 + 노드 BGM + 로딩 예산, OFF/ON | 각각 `PASS=2 FAIL=1 TOTAL=3`; BGM 및 예산 스모크 `ok` | wrapper 1; 실패 항목은 S4 |
| 실제 Vulkan, 2020×1246 | `S4_VULKAN_CHECKS scope=baseline_menu_reveal_unavailable assertions=5 failures=["production menu reveal controller is available"]` | child 1, wrapper 1; 재개 전 메뉴에서 차단 |
| CI / pre-push immutable inventory | `tests=460 missing=6 allowed=6 new=0 stale=0 errors=0`, `Focused smoke inventory: ok` | wrapper 0; 기존 allowance 6개 유지 |
| 변경 공백 검사 | `git diff --check`, `git diff --cached --check` | exit 0 |

S7 양성의 세부 줄은 양쪽에서 같다. `S7_LEG phase=logo assertions=10 failures=[]`,
`NODE_MODAL assertions=11 failures=[]`, `MAP_TRANSITION assertions=11 failures=[]`,
`COMBAT assertions=13 failures=[]`, `failure_and_latch assertions=23 failures=[]`.
나머지 16개는 S4 실제 디스크 스냅샷 작성과 역레그 이름 검증이다.

| 재개 경로 | 기능 판정 | 한계 |
|---|---|---|
| 노드맵 NODE_MODAL / MAP_TRANSITION | 실제 목적지 player.playing, 메뉴 player 정지·삭제 예약 및 이름으로 root 부재, 재시도 미해제·시작 1회 단언 통과 | 실제 복원 화면의 픽셀·청감 수용은 차단 |
| 기존 COMBAT 경계 | 활성화 후 로더 재생 전 메뉴 유지, 실제 production loader BGM 재생 후 메뉴 제거, 중복 시작 없음 통과 | 이벤트 경로의 헤드리스 fixture 증거이며 실제 한 판 청감은 미확인 |
| 실패·폴백 | 미소비/늦은 로고 요청 청소, 활성화 거부 전후 메뉴 유지, 취소된 구독의 후속 음악 미해제 통과 | 실제 폴백 메뉴 연출은 기준 리소스 문제로 미확인 |

S4 회귀는 writer 15 / reader 177, 내부 `failures=[]`이나 메뉴 reveal 메서드 호출이
누락 리소스로 중단되어 supervisor가 `child has no engine errors: read`를 실패시킨다.
따라서 S4 전체 통과로 보지 않는다. 최종 S7 및 Vulkan 로그의 엔진 오류는
해당 마스크 누락과 그 파생 parse 오류뿐이다.

실창은 Vulkan 1.4.325 / Forward Mobile / RTX 5070에서 실행하고
[차단 지점 캡처](qa_evidence/autosave_s7_20260911/baseline_menu_reveal_unavailable.png)를 육안으로 확인했다.
메뉴의 이어하기 버튼은 보이지만 reveal controller가 로드되지 않아 재개 구간에
진입하지 못했다. 이 캡처는 펭귄 로고 생략의 픽셀 증거가 아니다.
재개 로딩 프레임의 실제 로고 활성 샘플 및 목적지 플레이어 검사는 fixture에
추가했으나 이번 실행에서는 도달하지 못했다. **실제 한 판 청감은 미확인**이다.

### 의도적 역레그

최종 역레그 결과는 아래에 기록한다. 임시 패치는 생산 함수를 직접 되돌리고
매 레그 종료 후 복구한다. 전체 wrapper RED만 보지 않고 child exit 1 및
해당 의미 단언의 실패를 요구한다.

| 레그 | 단언 수 OFF / ON | 실제 failures 배열, 양쪽 동일 | child / wrapper, 양쪽 동일 |
|---|---|---|---|
| `logo_guard` | 26 / 26 | `["resume transition requests a fresh logo skip after install","resume never calls penguin_logo_intro.begin"]` | 1 / 1 |
| `fresh_logo` | 26 / 26 | `["fresh menu entry still skips logo"]` | 1 / 1 |
| `online_logo` | 26 / 26 | `["online entry still skips logo"]` | 1 / 1 |
| `stale_flags` | 26 / 26 | `["failure clears an unconsumed resume logo token","fallback also clears a late logo request","next direct entry after fallback retains its ordinary logo"]` | 1 / 1 |
| `no_node_handoff` | 27 / 27 | `["menu stopped at successful BGM handoff NODE_MODAL","named root player removed NODE_MODAL"]` | 1 / 1 |
| `no_combat_handoff` | 29 / 29 | `["menu stopped at successful BGM handoff COMBAT","named root player removed COMBAT"]` | 1 / 1 |
| `early_release` | 52 / 52 | `["combat transition waits for its later BGM start","failed activation retains actual menu even after transient BGM start","failed subscription cannot consume a later unrelated BGM","activation without playback retains menu","departed owner cannot release a later menu"]` | 1 / 1 |
| `battle_latch` | 39 / 39 | `["production battle BGM latch stays one-shot"]` | 1 / 1 |

8종 × OFF/ON = 16건 모두 의도한 RED다. 노드·전투 해제 누락 두 레그는 엔진
오류 없이 실제 플레이어 단언으로 실패한다. 메뉴를 여는 나머지 레그는 양성과
같은 기준 마스크 오류가 추가로 있으므로 그 오류를 역검증 성공 근거로 쓰지 않는다.

초기 임시 패치 복구의 모호한 위치를 발견해 함수 문맥을 포함하도록 고쳤고,
영향받은 역레그는 재실행했다. 최종 재실행의 복구는 소스 정규화 SHA256 전후
일치로 확인했다. 로고 레그는 직전 begin 횟수 대비 증분으로 검사하여 앞선
실패가 새 게임·온라인 결과에 누적되지 않게 했다. 표에는 최종 유효 실행만 넣었다.


## 신규 씰의 생산 전제

1. 메뉴 버튼 진입은 install 이후 전환 메서드를 호출하고, battle ready가
   GameSelectionState의 단발 로고 요청을 소비한다. 새 게임과 온라인 요청도
   같은 소비자를 거친다. 로고 본체 대신 begin 계수 probe를 사용하되 이 호출
   분기 자체는 생산 ready/startup이다. Vulkan은 실제 로고 모듈을 사용한다.
2. S4 `SaveFixture.build`의 실제 안정 경계를 파일로 저장하고, 생산 Entry/Flow/
   match driver로 준비·활성화한다. S4 fixture의 그래프 생성·이벤트 descriptor·
   영구 저장 경로 전제를 그대로 재사용한다. 저장 스키마와 stable 목록은 수정하지 않는다.
3. 이 기준에서 COMBAT은 S4가 허용하는 미해결 scripted event다. 일반 전투
   득점 체크포인트나 S5의 복원 payload를 만들지 않는다. 이벤트 descriptor는
   기존 S4 fixture의 주입을 재사용하며, 새 생산 이벤트를 등록하지 않는다.
4. 전투 목적지 callback까진 생산 match driver와 Flow를 통과한다. 헤드리스
   fixture의 event driver는 요청을 기록하고, 별도로 실제 event driver의 최종
   오디오 work step을 실행한다. step은 `STAGE_TRANSITION_WORK_STEP_DONE - 1`로
   유도하며, 그 단계가 전투 BGM 시작이라는 전제가 바뀌면 재검사해야 한다.
5. 메뉴 플레이어 이름은 `MainMenuAudioController.PRELOADED_BGM_PLAYER_NAME`,
   목적지 곡 목록은 생산 `StageBgmAudio` 및 `TowerNodeBgmAudio.BGM_IDS`에서 유도한다.
   헤드리스 목적지 스트림은 짧은 loop WAV fixture다. 실제 AudioStreamPlayer와
   GameAudio/StageBgmPlaybackController의 재생·정지 경로를 사용한다. 메뉴는
   생산 스트림/승격/해제 경로를 쓴다. 이 단언은 청감 판정이 아니다.
6. 기존 playback controller는 명시적 mute도 성공으로 반환한다. 핸드오프는
   그 기존 음소거 계약을 보존한다. 기본 음소거 해제 상태의 양성 씰은 실제
   목적지 player.playing과 상주 player의 정지·삭제를 모두 단언한다.
7. 실패 fixture만 준비 완료 상태를 주입한 뒤 활성화를 의도적으로 거부한다.
   재시도는 실제 installed 상태에서 시작한다. 활성화 도중 음악을 켰다가
   거부하는 역상황도 메뉴가 유지되어야 한다.
8. 별도 private project와 userdir는 기존 S4 생성기를 재사용한다. 사용자의
   실제 저장 슬롯을 읽거나 쓰지 않는다. Vulkan 해상도는 기존 수용 규격
   2020×1246이며, 샘플 구간은 실제 메인메뉴 → 로딩 → 재개 화면이다.

## 기준 차이와 제외 범위

지시문의 형제 새 런 BGM 해제 코드와 일반 start_battle_bgm 해제 코드는
작업 시작 HEAD에 없고 본 트리 미커밋 WIP에만 있었다. 해당 WIP는 가져오지
않았다. 재개 로더가 사용하는 실제 GameAudio 소유자에서 S7 해제를 연결했다.
본 트리 Ponk 단언은 지시문에서 미커밋 `stage4_map_state.gd` 선재로 지정했다.
그 작업본은 격리 트리에 포함하지 않았다. 후보의 실행 결과와 별도로 취급한다.

추가로 이 기준 HEAD의 `main_menu_reveal_effect.gd:9`는
`res://assets/ui/main_menu/main_menu_ink_cloud_mask.tres`를 preload하지만 해당
파일이 커밋 트리에 없다(`git cat-file -e <base>:<path>` exit 128).
본 트리에서는 미추적 파일이다. 접촉 경로에서 literal preload/load/extends 및
씬·리소스 참조를 따라간 소스 검사 결과는 636파일·1580간선·누락 1건으로,
바로 이 리소스다. 이는 동적 경로 전체나 import/GPU 검증을 대신하지 않는다.
미추적 리소스를 덮어 올리거나 메뉴 연출을 수정하여 우회하지 않았다.

S5 전투 득점 체크포인트, S6 런 종료 폐기, 전시 플래그/F10 배선, 음악·믹스·
덕킹 조정, 로고 연출 변경, export_snapshot/stable_boundary 변경은 하지 않았다.

## 격리·재현·접촉 경로

시작 HEAD는 위의 `5c1a2dc19`로 고정했다. 작업 중 본 트리 HEAD의 후속 이동은
따라가지 않았다. 이 보고서를 포함한 커밋이 후보 tip이며, 확정 SHA는 최종
인계 응답에서 별도로 제공한다. 착지·통합·푸시는 하지 않았다.

표준 스모크는 `godot/tools/run_smoke_tests.ps1`의 `-Tests`에
`res://tests/tower_ascent_resume_entry_polish_smoke.gd`를 전달했다. 경고 검사는
아래 8개 `.gd`를 `res://` 형태로 전달했다. 헤드리스 로드와 Vulkan은 각각 기존
`run_headless_load_check.ps1`, `run_tower_ascent_resume_entry_visual_qa.ps1`를 사용했다.
각 실행의 불씨 환경은 `TOWER_ASCENT_EMBER_RULES=off/on`이다. 역검증은
`S7_REVERSE=<레그 이름>`과 evidence의 임시 패치 정의를 함께 적용해야 한다.
환경 변수만 설정하면 결함을 만들지 않는다.

모든 Godot 실행은 레인 가드가 있는 표준 wrapper를 경유하고 BelowNormal 및
고유 로그를 사용했다. 점유 플래그가 나타난 동안 체크아웃/캐시 준비를 중단했다.
headless import는 실행하지 않았다. 물리적으로 분리한 import 캐시에 소스와
`.import` 해시가 모두 같은 파생 파일만 복사했다. 5,017개 / 12,285,909,654 bytes로
선언한 12 GiB 이내다. 캐시 원본은 본 트리와 기존 S4 트리이며, 코드 기반은
계속 위의 본 트리 HEAD이다. S5/S6 트리의 코드나 캐시는 사용하지 않았다.

영구 코드·문서 접촉 경로 13개:

- `.github/workflows/godot-ci.yml`
- `docs/godot_module_ownership_ledger.md`
- `docs/godot_port_architecture.md`
- `docs/tower_run_autosave_s7_implementation_report.md`
- `godot/scripts/audio/game_audio.gd`
- `godot/scripts/audio/resume_menu_bgm_handoff.gd`
- `godot/scripts/core/battle_scene_match_flow_driver.gd`
- `godot/scripts/tower_ascent/tower_ascent_resume_entry.gd`
- `godot/scripts/ui/main_menu_scene.gd`
- `godot/tests/tower_ascent_resume_entry_polish_smoke.gd`
- `godot/tests/support/tower_ascent_resume_entry_polish_fixture.gd`
- `godot/tests/support/tower_ascent_resume_visual_fixture.gd`
- `godot/tools/run_pre_push_checks.ps1`

추가 근거 파일의 모든 경로·SHA256은 evidence manifest에 있으며, 커밋 대상 전체
경로는 같은 폴더의 `scope_paths.txt`에 기록한다. 역검증에서만 접촉한
`godot/scripts/core/battle_scene_stage_intro_flow_lifecycle.gd`와
`godot/scripts/core/game_selection_state.gd`는 기준 내용으로 복구했다.
검사용 `godot/override.cfg`는 임시 private userdir 설정이며 커밋 전에 제거했다.
실행 도구·캐시 영수증은 격리 트리의 ignored `godot/.godot/s7_*`에 보존한다.
