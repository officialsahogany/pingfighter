# 지시문 끊김조사 0902 배치 B — 스테이지 진입 부트 워밍업 회귀 (9초 → 41초/5분)

발행: 2026-09-02 관제탑. 기준 HEAD `f1a28ebe5`. 증거 정본:
`D:\tmp\stutter_audit_0902\live_godot_2026-09-02_0521_editor_run.log`(라이브, 에디터 F5
`--remote-debug`, 144Hz, 72캡, 시스템 부하 65%; 행 5~509 가 main.tscn 부트 워밍업 94창),
`D:\tmp\stutter_audit_0902\probe_results\boot_warmup_headless_20260902_061057.log`(관제탑
헤드리스 재현, 에디터 없음, 더티 워크트리 기준).

격리 워크트리 `D:\codex_tmp\bosspong_stutter_b_f1a28ebe5`, 브랜치
`codex/stutter-b-boot-warmup-20260902`. **본 트리 편집·통합·푸시 금지.** 착수 전
`docs/frame_budget_optimization_session_handoff.md`, `docs/godot_perf_optimization_playbook.md`
#3(peek vs 이산 시점 프리웜)·#5b(로딩 배칭), `.claude/rules/godot-runtime-traps.md`
GRT-003·GRT-042 를 읽어라. 6월 기준선: 진입 로딩 9초, 워밍업 205프레임
(`stage1-entry-loading-optimization` 메모리, 커밋 `f3627a17e`).

## 실측

| 항목 | 라이브(에디터 F5) | 헤드리스 재현 |
|---|---|---|
| 워밍업 벽시계 | 물리틱 합 318초 이상 | 41.3초 / 1,718프레임 |
| 메인스레드 busy | process 215.8초 + draw 15.9초 / 4,088프레임 | process 22.7초 |
| 로딩 화면 fps | 94창 중 <10fps 28창, 10~30fps 33창 | 프레임 평균 24ms, >100ms 28프레임 |
| 단일 프레임 정지 | 7.1s, 6.1s, 4.1s, 3.7s, 3.6s, 3.1s, 3.0s, 2.8s | 2.0s, 1.9s, 1.7s, 1.1s, 0.9s |
| 첫 draw 프레임 | 13.4초 (행 5~9, `draw.frame.intro_or_boot` n=1) | 측정 불가 |

스텝별 busy(라이브 → 헤드리스): 13_modules_update_runtime 57.2s → 1.4s,
15_modules_draw_runtime 38.4s → 1.5s, 12_modules_item_runtime 36.9s → 3.1s,
17_stage_runtime_resources 32.6s → 7.2s, 14_modules_ball_runtime 18.2s → 0.1s,
08_audio_setup 14.1s → 2.4s, 02_texture_resources 5.9s → 3.0s.

**주의: 헤드리스 41초는 더티 본 트리에서 잰 값이다.** 격리 트리(HEAD)에서는 아래 B-1 의
게이트가 잠자므로 더 빠를 수 있다. 착수 첫 작업은 HEAD 기준선 재측정이다(B-0).

## B-0 (필수, 첫 작업) — HEAD 헤드리스 기준선 재측정

프로브: `extends SceneTree`, `_init` → `call_deferred("_run")`; `_run` 에서 `Engine.max_fps = 72`,
`GameSelectionState` 에 `set_character({"id":"ufo_player","runtime_id":"smasher","name":"스매셔"})`,
`set_stage(1)`, `set_league_mode("champion")`, `request_skip_battle_logo_once()` 후
`change_scene_to_file("res://scenes/main.tscn")`; 매 `process_frame` 마다 `Time.get_ticks_usec()`
델타를 기록하고 `current_scene._is_boot_warmup_finished()` 가 true 되면 벽시계·프레임수·
델타 분포(p50/p90/p99/max, >100ms/>500ms/>1s 개수)를 print 하고 quit. 실행은
`--headless --log-file <고유경로>`, `tools/assert_no_interactive_godot_game.ps1` dot-source 후
`-AllowDuringPlay` 로 감싼다. 프로젝트에 `battle_perf_log.flag` 가 있어 `[BattlePerf-Samples]`
가 로그에 남는다. `process.intro.boot_warmup_step.*` 라벨의 avg×n 을 스텝별로 합산해 기준선
표를 회신하라(관제탑 집계 방식과 동일).

## B-1 (필수) — 스레드 스크립트 in-flight 게이트가 "프레임당 1스텝" 으로 퇴화하지 않게

소유자 `godot/scripts/core/battle_boot_warmup_controller.gd`: 예산 `BOOT_WARMUP_FRAME_BUDGET_USEC`
:25 (24000 → 8000, 커밋 `cda444a33` 2026-08-25), `MODULE_SCRIPT_REQUEST_AHEAD` :27 (12),
`run_boot_warmup_steps_budgeted` :211-231, `_is_waiting_on_frame_gated_work` :233-241,
`_is_threaded_module_script_in_flight` :243-252, `_prewarm_module_group_step` :332-366.
스크립트 캐시 `godot/scripts/resources/script_instance_cache.gd` :21-76
(`load_threaded_request(path, "Script", true)` :29, use_sub_threads=true).

메커니즘(라이브 MEASURED + 코드): 12개 선요청 중 하나라도 컴파일 중이면 배칭 루프가 스텝
1개 후 프레임을 양보한다. 그래서 모듈 그룹 단계(11~15)와 13 의 update 프리웜, 17 의
character_info 동안 모든 프레임이 폴링 1회다. 라이브에서는 그 폴링 1회가 20~170ms,
최대 초 단위였다(`26_runtime_perk_state` 747프레임 연속, `00_active_item_runtime`
390프레임, `14_paddle_bounce_controller` 123프레임). 헤드리스에서는 같은 단계가 6초로
끝나므로 라이브 150초의 대부분은 에디터 디버거 증폭이지만, 게이트 구조 자체가 원인이다.

**HEAD 에서 이 게이트는 잠자 있다.** `battle_scene_shell.gd` 와 `gameplay_module_registry.gd`
의 `has_threaded_script_request_in_flight` 노출은 본 트리 미커밋 WIP(HEAD 0건, 워크트리
3/2건)이고, 그 WIP 는 곧 착지된다. 따라서 격리 트리에서 게이트를 **테스트 더블로 켜서**
재현하고, 켜진 상태에서도 아래를 만족하게 고쳐라.

수용 기준:
- 스크립트 대기는 **그 스크립트를 필요로 하는 스텝만** 막는다. 대기 중에도 스크립트가 필요
  없는 값싼 스텝(텍스처 서브스텝, 아이콘 잡, 오디오 폴링 등)은 예산 안에서 계속 묶인다.
- 예산은 6월 값(24ms)으로 복귀하거나, 8ms 를 유지할 근거(48fps 로딩 캐던스)를 실측으로
  회신한다. 둘 중 하나를 고르고 이유를 적어라.
- 헤드리스 기준선 대비 워밍업 프레임 수가 줄고, 프레임당 폴링 1회 구간이 사라진다.
- `use_sub_threads=true` 스크립트 요청이 메인스레드 폴링을 막는지(라이브 EL-4 계열: 오디오
  폴링 1회 0.9~1.3s, 텍스처 sub_00 4.1s 라이브/1.8s 헤드리스) 를 A/B(sub_threads false)로
  측정해 회신. 원인이면 전환한다.

## B-2 (필수) — 성능 라벨 빌더의 콜드 모듈 생성 제거 (검증 GREEN, 6.1초/1.7초)

`battle_boot_warmup_controller.gd` `run_boot_warmup_step` :135-208 은 샘플 시작 **전에**
`_get_boot_warmup_sample_label` :465-528 로 라벨을 만든다. 스텝 18 분기 :525 가
`_get_module(module_getter, "stage_clear_result_screen")`(생성형 getter)를 호출해 결과
화면 스크립트 폐쇄(preload 444개, `stage_clear_result_handler_registry.gd` 21방향)를
메인스레드에서 콜드 컴파일한다. 라이브 행 513: `step_17_to_18 ... 19_pso_prewarmer`
6,121ms n=1 로 **다른 라벨에 오귀속**. 헤드리스 재현 1,731ms 동일 위치.

수정: 라벨 분기(스텝 2·8·10·13·18)는 전부 `_peek_cached_module` :644-663(비생성)만 쓴다.
`stage_clear_result_screen` 스크립트는 스텝 11 에서 다른 모듈 그룹과 같이 스레드
선요청하고, 스텝 18 은 `is_threaded_script_ready` 뒤에만 `_get_module` 한다. GRT-042
선례(`7cb4c905d`, 결과화면 첫 fetch 1,237ms)와 같은 클래스이니 트랩 백필 문안을 회신에
동봉하라.

씰: 라벨 빌더 호출 전후 `registry.get_instance` 호출 수 0 (fake registry 카운트), 반증
레그는 생성형 getter 원복 시 RED. 로그 상 `step_17_to_18` 배치 디테일 ≤ 10ms.

## B-3 (필수) — player_deps.finalize 콜드 인스턴스 (검증 GREEN, 7.1초/0.4초)

`godot/scripts/core/battle_scene_update_prewarm_driver.gd` `_prewarm_player_control_context_step`
:~170-188 은 키 목록을 스텝 단위로 스레드 준비하지만, 마지막 `_prewarm_player_control_context`
:152-163 → `battle_update_context.build_player_control_deps` → 의존성 빌더가 키 목록에 없는
모듈(탐색 보고: `impact_effects`, `dalji/gaksital/cheongringwi/yeonmyo_vision_chosik_state` 등)
을 동기 `load()`+컴파일한다. 라이브 행 230: `26_player_deps.finalize` 7,124ms n=1.

수정: 빌더가 실제로 `get_instance` 하는 키 전부를 `get_player_control_context_keys` 에
포함시켜 슬라이스 단계에서 스레드 준비되게 한다. 키 목록과 빌더 사용 키의 집합 동등성을
씰로 잠근다(빌더를 fake registry 로 돌려 요청 키를 수집 → 목록과 대조, 누락 시 RED).

## B-4 (권장) — 아이콘 프리웸 잡을 시간 예산으로

`godot/scripts/hud/runtime_perk_icon_renderer.gd` `PREWARM_ASSET_BATCH_SIZE := 1` :333,
`prewarm_assets_step` :349, 잡 빌드 :703-712 (PERK 111 + SKILL 38 + MANUAL 24 + SHEET 24
+ covered_ids). 라이브 390프레임/7.8초, 단일 2,981ms; 헤드리스 390샘플, 단일 667ms.
배치 크기 1 을 시간 예산(예: 4ms)으로 바꾸고, 첫 잡의 콜드 비용(융합 쌍 합성 등)을
분리 라벨로 노출하라.

## B-5 (정보) — 환경 증폭과 계측 함정

- 라이브 세션은 에디터 F5 + 65% 부하다. 그래도 헤드리스 41초와 단일 정지 2초는 코드다.
- `[BattlePerf-Gap] gap=mon-shell proc=+2359ms` 류는 모니터 max−창평균 산술값이다(검증
  GREEN). 엔진 측 공백으로 읽지 말 것.
- `process.shell.delta` 는 엔진 클램프(약 111ms)라 정지 길이를 과소 보고한다. 정지는
  `process.frame.total max` 로 읽어라.

## 보고 형식·완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load, CI/pre-push
락스텝 무손실, `git diff --check`) + B-0 기준선 표 + 수정 후 동일 프로브 표(게이트 더블 ON/OFF
둘 다). 격리 후보 커밋 tip 을 회신하라. 착지는 관제탑이 한다.
