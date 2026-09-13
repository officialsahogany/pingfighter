# NR-1 근두운비행 구현 후보

후속: [NR-1 rev1 보고서](smasher_nimbus_ride_rev1_report_2026_09_14.md). 이 문서는 최초 후보의 기록이며, 승인 오브·잔상 재생성·공중 천선무·외부 락 낙하는 rev1 계약이 우선합니다.

상태: `review_pending`, 관제탑 착지 보류. 신규 기능 씰은 GREEN이며 전체 프로젝트 GREEN은 아닙니다. 온라인 실행 연결과 아래 기준선 게이트가 남아 있습니다. 본 트리 편집·통합·푸시는 하지 않았습니다.

## 기준과 격리

- 지시문/시작 HEAD: `ad6aa40a552f87c1c869e302b43fe05c6ce20357` (`5f2543583` 이후).
- 브랜치: `codex/smasher-nimbus-ride-20260914`.
- 기존 게이트 트리: `C:/codex_gate_trees/mi_e_bf763d0_20260910`. 시작 시 unlocked, `git status --porcelain` 0인 detached `bf763d0` 트리를 재사용했습니다. 새 완전시딩 트리는 만들지 않았습니다.
- 본 트리 시작 상태: dirty/untracked 3743개. 관련 미커밋 작업을 덮어쓰거나 통합하지 않았습니다.
- 종료 전 재스냅샷에서 본 트리 HEAD는 `7d5ec380a4f24e925c241272d3ec3329124e0b80`, status 3747개로 전진했습니다. 다른 작업의 staged index를 보존했으며 후보 기준 `ad6aa40a5`와 섞지 않았습니다.
- 후보 커밋 SHA와 종료 HEAD 재스냅샷은 최종 응답에 기록합니다. 이 보고서는 후보 커밋에 포함됩니다.
- 캐시는 본 트리 및 기존 게이트의 동일 source SHA/import 설정을 확인한 산출물만 별도 복사했습니다. 미물질화 LFS 소스는 로컬 object SHA를 확인했습니다. 캐시는 커밋하지 않으며 에디터를 닫거나 headless import를 실행하지 않았습니다.

## 구현과 소유권

`smasher_nimbus_ride_state.gd`가 IDLE/LAUNCH/FLY/LAND, offset, 드레인, 더블탭 버퍼 및 잔상 소비를 소유합니다. 컨트롤러 결과와 기존 actor result applier가 물리 `player_pos`/기력을 적용합니다. 렌더와 공 충돌이 같은 위치를 읽습니다. 도움닫기 락 중에도 상태와 드레인, 기존 cooldown tick이 돌아갑니다. FLY/LAND 수평 이동 보정, 비행 중 활주 차단, 청심결과 W 상승 동시 처리 및 상태이상/아이템 락 착지를 연결했습니다.

공유 `smasher_warp_gate_afterimage_state.gd`의 기본값을 유지하고 근두운만 600/600ms, 4샘플, 120ms, 폭 0.6, 높이 0.5 프로파일을 설정합니다. 이동 후 수평 위치에서 샘플링하며, 같은 비행에서 반사 1회 후 재생성하지 않습니다. `warp_gate_afterimage_rects`와 source를 충돌, 일반 반사, 기력 획득, 소비, 하이라이트에 전달합니다. 반사 연기는 기존 환문잔영 표현에 흰색 tint만 전달합니다.

구름 호스트는 부팅 중 승인된 `pungun_cloud_puff.png`를 가진 Sprite2D 3장을 준비하고 비행 컨텍스트를 표시합니다. `force_land`에서 즉시 숨깁니다. 신규 컷인/비행 루프/절차 FX는 추가하지 않았습니다. 도약음은 기존 dash one-shot을 고정 pitch로 재사용합니다. 오디오 등록 예산은 실측 `225`로 변하지 않았습니다.

## 관제탑 가정과 현행 표면 차이

§0의 네 가정은 모두 유지했습니다: 최소 기력 80·별도 비용 0, 잔상 전체 1회 반사·기력 50, 착지부터 쿨타임 6초, 지정 EN/ZH/JA/ES/PT/RU 이름.

지시문 실측 표면과 차이가 있었던 부분은 다음과 같습니다.

1. config builder의 y 정렬은 라운드 리셋이 아니라 Optimus 패들 크기 정렬이고 API 정렬은 캐릭터 설정 경로입니다. 두 정렬 경로에 force-land를 연결하고 실제 `ball_round_cleanup`/`match_reset_controller`에도 리셋을 연결했습니다.
2. 기준 커밋에는 `warp_gate_afterimage_smoke`, `smasher_wheel_direction_lock_smoke`, `smasher_warp_gate_presentation_smoke`가 없습니다. 본 트리의 같은 이름 미커밋 테스트를 그대로 복사해 지정 검사를 실행하고 재현 가능하도록 후보에 포함했습니다. 환문잔영/천선무 방향 씰은 통과합니다. presentation 씰은 기준선에서도 실패합니다.
3. 커밋된 Stage 1 actor renderer에는 환문잔영 draw 두 메서드가 없습니다. 본 트리의 해당 두 메서드만 재사용해 호출을 연결했고 근두운 source에 프로파일 크기와 흰 tint를 적용했습니다.
4. 오브의 기존 cooldown 표현은 회색 셰이더가 아니라 어두운 modulation 경로입니다. 같은 activation-condition 경로로 봉인 오브를 어둡게 표시합니다. 툴팁은 객체가 아닌 실제 `skill_config_snapshot`의 predicate 결과를 읽습니다.
5. 0.3초 재이륙 금지와 6초 쿨타임은 독립적으로 적용합니다. 씰의 “0.3초 뒤 발동” 레그에서는 6초 cooldown을 명시적으로 제거해 rearm만 격리했습니다. 정상 플레이에서는 두 조건을 모두 만족해야 합니다.
6. 오브 생성 원본은 1254×1254입니다. 후보만 저장했으며 512×512/최종 마스크 정규화와 아트 승격은 남아 있습니다.

## 온라인 연결 보류

기준 커밋의 `scripts/network/online_match_input_collector.gd`는 skill/item/guardian edge를 false로 예약한 미러 MVP입니다. `online_paddle_state.gd`는 x/dash를 갱신하며 host/client y를 바닥에 고정합니다. `battle_snapshot`이나 세린 제트팩 직렬화 표면은 없습니다. 그 표면이 있다는 전제로 패킷에 y를 넣었다고 보고하지 않습니다.

상태의 `get_snapshot`/`apply_snapshot`은 state·offset_y·launch_t를 노출하지만 실제 온라인 패킷과 입력/장착 동기화에는 연결하지 않았습니다. 오프라인/연습/F5의 공통 컨트롤러에는 모드 게이트를 추가하지 않았습니다. 온라인 입력·장착·권위 물리·상대 렌더 범위에 대한 확인을 요청했고, 온라인 동작은 미완료로 분리합니다.

## 값으로 관측한 15개 씰

최종 원본 로그: `D:/tmp/nr1_20260914/nimbus_final.log`, wrapper exit 0, `smasher_nimbus_ride_smoke: ok failures=0`, `Smoke summary: PASS=1 FAIL=0 TOTAL=1`.

| 씰 | 관측값 |
|---|---|
| 1 | 200ms 두 탭 LAUNCH, 48프레임 기력 468; 300ms는 IDLE·500 |
| 2 | 좌클릭 점유 시 IDLE·500; 실제 허공환영 `is_contact_claimed` 유지 |
| 3 | 79는 IDLE, 80은 LAUNCH |
| 4 | 48프레임 x=300 고정, y 단조 감소 후 540, 락 해제; y=540 실제 패들 충돌 |
| 5 | W 300프레임 offset=350/y=350; S 홀드 offset=0/FLY 유지 |
| 6 | 속도 배수 1.1, 역방향 accel=0.5/1.3·turn=1/1.3, 정방향 accel·decel 및 IDLE config 불변 |
| 7 | 120프레임 drain=80.00000000, 기력 3의 5프레임 뒤 0/LAND |
| 8 | LAND 수평 x=300→489.5001, 35프레임 내 y=700/IDLE, 쿨 6.0; 100ms 재입력 차단 |
| 9 | 장착 시 W 1초 charge_frames=0·gauge=500, S 0.6초 warp=false, 슬롯 5개 유지; 해제 시 charge_frames=60·440, warp=true; 두 실제 snapshot 툴팁 첫 행 잠금 |
| 10 | 60px 이동 후 4샘플, 폭 93px, 700ms 뒤 0; 정지/LAUNCH/LAND 새 샘플 0; 실제 detector/processor 반사 source=nimbus_ride, vy<0, gauge=100→150, 전체 샘플 0·연기 5; warp 기본 2000/12/0.92 |
| 11 | 실제 round cleanup 후 IDLE/y=700/offset=0/샘플 0, 쿨 미등록 |
| 12 | 비행 활주 미발동, 토큰 1→1 |
| 13 | 실제 slow 상태 정화와 offset 156→160 동시 처리 |
| 14 | 300px 패널 본문 랩 6줄, 예산 7줄 |
| 15 | seed 20260914 비행·잔상·착지 후 RNG=3983134854, 대조와 동일 |

## 실제 RED 반증

아래 로그는 각각 production 코드에 변이를 적용해 wrapper exit 1과 실패 terminal을 확인한 결과입니다. 변이는 모두 원복했습니다. 실패 축에 영향을 주지 않는 이후 QA/테스트 보강 때문에 같은 변이를 반복하지 않았습니다.

| 변이 | 원본 로그 | RED 인용 |
|---|---|---|
| 창 0ms | `D:/tmp/nr1_20260914/red_window.log` | `NR-01 RED phase=0 gauge=500.000000` |
| 좌클릭 양보 제거 | `D:/tmp/nr1_20260914/red_claim.log` | `NR-02 RED claimed phase=1 gauge=499.333333333333` |
| LAUNCH 물리 y 상승 제거 | `D:/tmp/nr1_20260914/red_physical_y.log` | `NR-04 RED final_y=700.0 phase=2`; `collision_y=700.0 contact=none` |
| 클램프 제거 | `D:/tmp/nr1_20260914/red_clamp.log` | `NR-05 RED offset=1360.0 y=-660.0` |
| int 드레인 | `D:/tmp/nr1_20260914/red_drain.log` | `NR-07 RED 120_frames drain=0.00000000`; `depletion gauge=3.00000000 phase=2` |
| 봉인 predicate=false | `D:/tmp/nr1_20260914/red_seal.log` | `NR-09 RED held1s plasma_frames=60.0 warp=true gauge=340.0` |
| warp 기본 프로파일 | `D:/tmp/nr1_20260914/red_trail.log` | `NR-10 RED samples=5 width=142.600006103516`; `700ms samples=5` |

## 게이트 분류

- 신규 기능 GREEN: 15개 씰, 반증 7개 RED, 오디오/몰로토프 기존 RNG 차분 GREEN.
- 지정 집중 회귀: `focused_v2.log`, `PASS=5 FAIL=2 TOTAL=7`, wrapper exit 1. nimbus/환문잔영/plasma/천선무 방향/천선무 port 통과. warp presentation/void phantom 실패는 관련 표면 HEAD 복원 실행에서도 재현했습니다.
- 프리웜 전수: `prewarm_all_v2.log`에서 35개 전부 실행, `PASS=23 FAIL=12 TOTAL=35`. 캐시 보충 후 실패 항목 재실행 `prewarm_retry_final.log`은 추가 RNG/NR 씰을 포함해 `PASS=8 FAIL=6 TOTAL=14`. 마지막 결과를 합하면 프리웜 28/35 GREEN, 7개 RED입니다.
- 기준선 비교: `baseline_failures.log`, 11개 관련 표면만 HEAD로 임시 패치한 뒤 `PASS=4 FAIL=9 TOTAL=13`, 전부 원복. 여기에 집중 회귀 두 실패가 포함됩니다. `baseline_source_facts.json`에 비교 파일 SHA/인자 수/누락 상수 증거가 있습니다.
- Headless load GREEN: `load_final.log`, wrapper exit 0, graceful shutdown terminal 및 `Godot headless load check passed.`.
- 오디오 등록 실측 225. 추가 loading budget 검사는 scripts=357/textures=61로 RED이며, 관련 표면 HEAD 복원도 scripts=356/textures=60으로 기존 한도 351/59를 초과했습니다. 음원 개수는 두 실행 모두 225. `budget.log`, `budget_baseline.log`. 한도를 임의로 올리지 않았습니다.
- CI/pre-push: nimbus 신규 씰을 같은 후보에서 등록. 정렬한 두 목록은 각각 528개, `comm -3` 출력 없음. 하네스 검증 GREEN(누락된 ignored skill mirror를 정식 생성 후 검사).
- 최종 warning scan, staged diff check, 실창 wrapper 결과는 아래 최종 확인 절에 기록합니다.

남은 프리웜 RED: `battle_boot_resource_prewarm_smoke`, `battle_pso_prewarmer_smoke`, `battle_transition_texture_prewarm_controller_owner_smoke`, `character_info_overlay_prewarm_smoke`, `plaza_r3c_lifecycle_prewarm_smoke`, `stage1_boss_card_reencounter_prewarm_smoke`, `stage1_pillar_scene_prewarm_smoke`.

`smasher_void_phantom_smoke`는 변경하지 않은 BossAI의 `VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 누락을 참조합니다. 복사한 presentation 씰은 인자 1개로 2개 인자 메서드를 호출하며 owner <560줄을 요구하지만 HEAD owner는 599줄입니다. pillar 프리웜은 변경하지 않은 FakeModule에 없는 `prewarm_assets_step`을 호출하며 반복 오류/timeout입니다. 이런 실패를 씰 완화나 다른 미커밋 작업 전체 복사로 숨기지 않았습니다.

## 실창과 아트

`tests/smasher_nimbus_ride_windowed_qa.gd`는 전체 `main.tscn`의 부팅을 기다리고 registry·실제 컨트롤러·result applier·actor renderer·공 detector/processor·tooltip renderer를 사용합니다. QA가 소유한 씬의 자동 진행만 멈추며 `request_battle_redraw`와 production flush를 호출합니다. 760×750 root, content_scale_mode DISABLED, Vulkan/Forward Mobile/RTX 5070에서 캡처합니다. 주 전투 프로세스와 에디터는 종료하지 않았습니다.

1. [도움닫기 0.4초](qa/smasher_nimbus_ride_20260914/01_launch_0400ms.png): x=270, y=560, offset=140, gauge=484.
2. [최고 높이](qa/smasher_nimbus_ride_20260914/02_fly_350.png): y=350, offset=350.
3. [횡이동 잔상](qa/smasher_nimbus_ride_20260914/03_moving_trail.png): 4샘플.
4. [잔상 반사](qa/smasher_nimbus_ride_20260914/04_trail_reflection.png): source=nimbus_ride, 기력 100→150, 샘플 0/연기 5.
5. [낙하](qa/smasher_nimbus_ride_20260914/05_landing.png): y=464, offset=236, LAND.
6. [두 봉인 툴팁](qa/smasher_nimbus_ride_20260914/06_both_sealed_tooltips.png): 실제 snapshot에서 잠금 첫 행.

[imagegen 오브 원본 후보](art_candidates/smasher_nimbus_ride/smasher_nimbus_ride_skill_orb_candidate_v1.png). 런타임 파일은 만들지 않았으며 도약 절차 FX는 Claude 후속입니다.

## 파일별 변경 범위

- `characters/smasher_nimbus_ride_state.gd`: 신규 물리 비행 상태/드레인/착지/잔상/스냅샷 표면.
- `characters/smasher_nimbus_cloud_host.gd`: 기존 텍스처 Sprite2D 3장과 clip/숨김.
- `characters/smasher_player_controller.gd`: 입력 순서, 도움닫기 락 tick, 수평 보정, 활주 차단, 아이템 자동조작 착지.
- `characters/smasher_skill_config.gd`: 데이터/색/비용/쿨/봉인 predicate와 snapshot/EN.
- `characters/smasher_plasma_state.gd`, `smasher_warp_gate_state.gd`: 봉인 guard와 hold 버퍼 정리.
- `characters/smasher_warp_gate_afterimage_state.gd`: 프로파일과 이동 샘플링, source.
- `characters/smasher_warp_gate_presentation.gd`: 기존 smoke의 선택적 tint.
- `characters/runtime_perk_catalog.gd`: unlock_nimbus_ride 비급.
- `audio/game_audio.gd`: 기존 one-shot cue 재사용 함수.
- `ball/ball_motion_collision_detector.gd`, `ball_motion_event_processor.gd`: source 전파/소비/하이라이트.
- `ball/ball_update_controller.gd`, `ball_dependency_context.gd`, `ball_round_cleanup.gd`: 컨텍스트/deps/reset.
- `core/battle_update_player_control_deps_builder.gd`, `battle_update_match_player_skill_deps_builder.gd`: 실제 controller/skill deps.
- `core/battle_draw_scene_context.gd`, `battle_draw_actor_context.gd`: actor 구름/잔상 컨텍스트.
- `core/battle_scene_api.gd`, `battle_scene_player_control_config_builder.gd`, `match_reset_controller.gd`: force-land/리셋.
- `core/battle_boot_warmup_plan.gd`, `battle_boot_resource_prewarm_controller.gd`, `battle_scene_update_prewarm_key_sets.gd`, `battle_scene_update_prewarm_plan.gd`: prewarm 등록.
- `core/language_settings_data.gd`: 허공환영 대응 18곳.
- `resources/gameplay_actor_module_catalog.gd`: 상태 registry.
- `resources/battle_skill_icon_paths.gd`, `battle_resources.gd`: 경로 등록과 미승인 아이콘 로드 생략.
- `hud/runtime_perk_icon_renderer.gd`: 경로/alias, 미승인 아트 로드 생략.
- `hud/smasher_skill_orb_slot_renderer.gd`, `smasher_skill_orb_symbol_renderer.gd`, `smasher_skill_orb_tooltip_renderer.gd`: 봉인 표시, placeholder 생략, 컨트롤 행.
- `stages/stage1/stage1_player_actor_renderer.gd`: 기존 환문잔영 렌더 재사용과 구름 host 동기화.
- `tests/smasher_nimbus_ride_smoke.gd`, `smasher_nimbus_ride_windowed_qa.gd`, `tools/run_nimbus_ride_windowed_qa.ps1`: 기능/실창 증거와 명시적 AllowDuringPlay·우선순위·고유 로그·finally 복원.
- 지정 기존 테스트 3개: 원본 그대로 복사. 신규 nimbus 씰만 `.github/workflows/godot-ci.yml`/`tools/run_pre_push_checks.ps1`에 동시에 등록.
- 아키텍처/소유권 ledger/이 보고서/아트 후보/6장 QA 캡처.

## 최종 확인

- `functional_rng_final.log`: wrapper exit 0, `Smoke summary: PASS=3 FAIL=0 TOTAL=3` (nimbus, game_audio_throw_rng, active_item_throw_molotov_draw_rng).
- `warnings_final.log`: 40개 접촉 GDScript, wrapper exit 0, `Godot warning scan passed with no GDScript warnings.`.
- `windowed_complete_wrapper.log`: wrapper exit 0, `NR-QA wrapper passed: exit=0 captures=6 Vulkan 760x750`. 6장 모두 직접 열어 상승 위치, 횡이동 잔상, 반사 연기, 낙하, 두 툴팁 잠금을 확인했습니다. 반사 후 콤보 세로 바도 공중 패들 옆에 표시됩니다.
- 실창 종료에는 `ObjectDB instances leaked`와 reference-count 0의 RefCounted 경고가 남습니다. 이미지/기능 GREEN과 구분하며 종료 수명 문제의 원인은 미확인입니다. windowed wrapper가 이 경고를 오류로 분류하지 않는다는 한계를 명시합니다. Headless load의 종료 검사는 별도로 GREEN입니다.
- staged diff는 정확한 55개 경로로 한정했습니다. 런타임 asset/voice 경로와 `.godot` 캐시는 staged 목록에 없습니다. `git diff --cached --check`의 EOF 공백 1건을 고친 뒤 다시 검사했습니다. 종료 시점 SHA는 최종 응답에서 보고합니다.
- 검증용 LFS 물질화 때문에 raw status에는 asset stat 항목이 남을 수 있습니다. 후보의 코드/문서 변경과 분리했으며 이 바이너리들을 일괄 stage하거나 복원하지 않았습니다.
- [원본 로그 SHA와 발췌](qa/smasher_nimbus_ride_20260914/evidence.md)를 후보에 포함했습니다.

착지 보류: 온라인 실제 입력/패킷/장착 동기화 미연결, 집중 회귀 2건과 프리웜 7건 및 loading budget의 기준선 RED, 실창 종료 경고 원인 미확인, 오브 아트 승인/512 규격 정규화. 신규 비행의 15개 씰이 통과했다는 결과와 전체 요청의 완료를 혼동하지 않습니다.
