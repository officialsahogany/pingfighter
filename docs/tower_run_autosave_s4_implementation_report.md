# 자동저장 S4 — 재개 진입 구현 보고서

2026-09-10. 구현 후보이며 본 트리 착지 보고서가 아니다.

- 기준: `0cb849ab27ef1da8a949c4aa8000b3d12ba112e7` (`b83da3442`와 S3 착지 `21cdf29d2` 이후).
- 브랜치: `codex/autosave-s4-resume-entry-20260910`.
- 격리 워크트리: `E:/codex_tmp/bosspong_autosave_s4_0cb849ab2`.
- 최종 후보 tip은 이 보고서를 포함하는 브랜치 HEAD이며, 제출 응답과 워크트리 lifecycle record에 전체 SHA를 남긴다. 검증 자료는 [S4 증거](qa_evidence/autosave_s4_20260910/evidence.json)에 고정한다.
- 본 트리 편집·통합·푸시 없음. 본 트리의 미커밋 파일은 후보로 옮기지 않았다.
- 읽기 전용 드리프트 확인 시 본 트리 HEAD는 `03d23dc9d5c1e8c77f8b8ec7539ffe2d73af6d28`였고, 후보가 접촉한 35개 코드·문서·설정 경로의 base 대비 committed drift는 0개였다. 두 선행 커밋의 ancestry 검사 exit는 모두 0이다. 착지 시점 재측정은 별도다.

**비전투 안정 경계까지 재개 완료, 전투 진행 재개는 미구현**.

전투 체크포인트가 없으므로 지금 전투 도중 종료하면 그 전투 이전 저장 경계로 돌아간다. 아래 문장은 향후 확정된 득점 경계 정책의 한계이며 S4에서 그 정책까지 구현했다는 뜻이 아니다.

**진행 중이던 한 랠리의 재시도는 남는다. 이 정책은 이미 확정된 여러 실점과 불씨가 되살아나는 것을 막는 것이지, 강제종료 악용을 완전히 없애는 것이 아니다.**

## 실제 진입 순서와 R6 차이

1. 메뉴의 `tower_ascent_resume_entry.inspect_slot`이 S1 store/codec으로 디스크를 읽고 검증한다. 유효한 저장만 이어하기와 새 여정을 노출한다. 잘못된 파일은 기존 S1 격리 정책을 따르고 메뉴에 실패 안내를 표시한다.
2. 이어하기 확정 시 codec whitelist의 session을 재검증한다. 이전 session을 보관하고, `tower_resume_entry` 표식을 먼저 설치한 뒤 저장 session을 배포한다. `request_tower_start_card_entry`와 character-select `_store_selection`은 호출하지 않는다.
3. 메뉴의 기존 출입문 전환이 로딩 가림막을 유지한다. character-select background prewarm은 신규 제출을 멈추고 매 프레임 terminal 상태만 확인한 뒤 `load_threaded_get`으로 회수한다. IN_PROGRESS 작업에 동기 join하지 않는다.
4. 정상 캐릭터 확정과 재개 모두 `battle_scene_entry_transition`을 사용한다. 기존 `BattleTransitionPrewarm`의 serial root 예약 후 `BattleEntryScriptPrewarm`을 시작하고, 같은 host의 준비 완료를 기다린 뒤 같은 scene commit을 사용한다. resume 전용 loader는 없다. 기존 reverse 환경 변수의 동기 fallback만 유지한다.
5. bootstrap 이전 표식으로 stage 1 plaza reset과 boss roulette를 억제한다. 기존 warmup step 17에서는 새 지도를 만들지 않는다. step 19의 실제 battle/runtime 초기화가 끝난 **step 20**에서 S0a projection 설치와 saved graph/NPC/currency/dialogue/card 준비를 한다. 이 순서는 full bootstrap에서 복원한 perk가 다시 지워지는 일을 막는다.
6. stage-intro와 match-flow 모두 `has_pending_new_run_map` 및 start-card/prologue보다 resume을 우선한다. entry는 콜백 실행 **전** activation을 claim하여 중첩 event 진입도 1회로 제한한다. 준비 중에는 모달과 카드가 보이지 않는다.
7. route는 기존 boss-route 진입, RUN_SETTLEMENT는 실제 메뉴 복귀, GAUNTLET_TRANSITION은 저장된 다음 opponent plan을 기존 event-driver transition에 전달한다. 연전 plan의 `tower_node_match` reset은 `reset_for_continue`를 이용해 층 클리어 회복·mythic stage advance를 재실행하지 않는다.
8. 이벤트 `victory_pending`은 실제 reward-pick을 먼저 연다. 카드 종료 후 기존 event completion으로 간다. 실제 event identity를 offer seed에 사용하되 비어 있는 roster slot을 가짜 boss로 채우지 않는다. 점수·마진 보상·boss Vision을 꾸며내지 않는다. W1 저널은 추가하지 않았다.
9. S0a restore/rollback 소유자를 재사용하고 S3 복원 중 저장 억제를 유지한다. 모달 진입은 기존 GRT-058 pause 및 GRT-034 loop cleanup과 node BGM을 사용한다. 실패는 prepared card teardown, S0a 보상 복원, 이전 whitelist session 복원 후 1회 폴백한다.

R6 대비 명시적인 차이: 실패 목적지를 캐릭터 선택 대신 **메뉴**로 두었다. 조용히 새로운 전투로 들어가지 않고 오류 안내와 새 여정의 명시적 폐기를 제공하기 위해서다. 실패 표식은 deferred scene change 사이의 새 게임 진입을 막은 뒤 메뉴에서 해제한다. R6의 선택적 `skip_battle_logo_once` 재발급은 사용하지 않는다. 기존 로고 게이트가 끝난 뒤 resume 전용 stage-intro 우선 분기가 작동한다.

첫 새 런 MAP_TRANSITION은 `selected_target_id == current_node_id`일 때 기존 지도 overlay와 floor reveal을 다시 연다. 기존 production 경계에서 도출한 규칙이며 저장 schema나 stable-boundary 목록을 바꾸지 않았다. overlay 종료 후 원래대로 첫 encounter로 이어진다.

## Session과 소비형 명령

저장·복원하는 10개 필드는 codec의 `SESSION_TYPES`를 순회한다. 새 문자열 whitelist를 복제하지 않는다.

| 필드 | 사용 |
|---|---|
| `character_id`, `runtime_character_id`, `character_name` | 선택 표시와 실제 캐릭터/프리웜 키 |
| `league_mode`, `stage_id` | 기존 bootstrap 리그·스테이지 |
| `stage1_boss_variant`, `stage1_boss_variant_explicit`, `stage_boss_variant` | 검증된 보스 변형 |
| `tower_map_seed`, `tower_map_seed_available` | 저장 graph와 일치하는 기존 시드 |

소비형 명령은 디스크에서 복원하지 않는다. 확정된 resume install에서 기존 `cancel_online_match_request`, `consume_tower_start_card_entry_request`, `consume_character_prologue_entry_request`, `consume_skip_battle_logo_once`로 같은 프로세스의 오래된 명령도 비운다. 새 start-card·prologue·online·skip-logo 명령을 발행하지 않는다. 새 여정 확인 취소는 install 자체를 부르지 않는다. 실패 보상은 이전 저장 대상 10필드만 되돌리고, 이미 취소한 진입 명령을 재생하지 않는다.

## Durable 관측과 새 여정 삭제

`request_snapshot`과 `request_delete`는 `accepted`, `request_id`, `completion` receipt를 반환한다. 접수 응답의 `durable`은 항상 false다. `completion.get_status()` 또는 `get_request_status(id)`를 process-frame마다 확인한다. receipt의 `is_durable()`은 S1 작업이 실제 완료되고 main thread가 terminal 작업을 회수한 뒤에만 true다. 접수·worker 실행·실패·coalescing은 완료가 아니다.

신호 대신 polling을 택했다. S2의 기존 terminal 회수 소유자를 유지하고, 호출 직후 완료되는 경우의 signal 등록 경합 없이 특정 요청을 관측할 수 있다. UI 루프는 `await process_frame`으로 양보한다. 저장·검증·rename·delete는 기존 단일 worker에서 실행한다. 느린 worker 동안 프레임이 진행하는 씰을 포함한다. 기존 종료 시 제한 drain은 변경하지 않았다.

| 상태 | durable | 호출자 의미 |
|---|---|---|
| queued / writing | false | 대기 |
| retrying | false | 실패 이유 표시 및 같은 receipt로 재시도 |
| superseded / cancelled | false | 해당 요청의 성공으로 처리하면 안 됨 |
| durable | true | 해당 요청의 S1 완료 generation 확인 가능 |
| unknown ID | false | 이력 만료/잘못된 ID; 성공 추정 금지 |

코디네이터는 최대 256개 이력과 아직 완료되지 않은 요청을 유지한다. 장기 관측자는 접수 때 받은 RefCounted receipt를 보관한다. 실패한 요청의 retry는 같은 ID를 사용한다. 더 최신 요청으로 대체된 요청은 superseded다. 전투 서브/라운드 소비자는 이번 후보에 없다.

새 여정은 확인 후 같은 serial writer로 **현재 run ID만** S1 delete한다. 이미 실행 중인 write 뒤에 tombstone generation barrier를 수행하고, 대기 중이던 snapshot은 대체한다. barrier 중 신규 저장·중복 삭제를 거절한다. durable 이후에만 기존 캐릭터 선택 진입을 시작하므로 primary/backup/늦은 write가 폐기한 런을 되살리지 않는다. 해금·도감·언어 설정은 삭제 소비자가 아니다.

확인 전 취소는 저장 bytes/session/pending marker를 유지한다. 삭제 접수 이후 실패하면 retry 안내를 표시하며 취소/이어하기를 잠근다. 이미 접수된 barrier가 나중에 완료될 수 있기 때문이다. 중복 확정·시작 입력은 1회 진입 latch로 막는다. 한국어 포함 기존 7개 언어 카탈로그에 동일한 여섯 키를 추가했다.

## 검증과 증거의 한계

| 최종 결과 | 판정 |
|---|---|
| S4 양성 OFF / ON | 각각 writer 15, reader 190, supervisor 9; 모든 실패 배열 `[]`, wrapper exit 0 |
| 요구한 역검증 | 9종 × OFF/ON = 18건 모두 의도한 semantic RED, wrapper exit 1; 중간 버전의 증거와 최종 추가 검증을 JSON에서 구분 |
| 인접 회귀 OFF | 11종 중 10종 GREEN; transition 1종은 아래의 동일 baseline engine error RED. 최초 M3 BLOCKED 4건은 이후 개별 재실행 |
| S2 / S3 ON | assertions 214 / 1678, failures `[]`, wrapper exit 0 (OFF는 214 / 1665) |
| 접촉 warning | `res://` 28경로, checked 28/28, GDScript warnings 없음, wrapper exit 0 |
| headless load | graceful headless shutdown terminal 및 wrapper exit 0 |
| CI/pre-push 불변 트리 inventory | tests 459, missing 7, allowed 7, new 0, stale 0, errors 0; 기존 allowlist 부채는 성공으로 포장하지 않음 |
| diff check | index/작업본 모두 exit 0 |
| 메뉴 Vulkan | 2020×1246, assertions 8 / failures `[]` / child·wrapper exit 0 |
| 전체 재개 Vulkan | assertions 14 / failures `[]` / child exit 0, **wrapper exit 1: baseline Stage 7 의존성 누락** |

최종 수치·실제 exit·terminal·실패 배열·로그 SHA256·접촉 경로는 연결된 `evidence.json`에 기록한다. Godot 4.6.2, 불씨 OFF/ON을 별도 fresh supervisor에서 실행한다. 각 supervisor는 별도 writer와 reader 프로세스를 만들며 reader는 디스크를 다시 열고 writer PID 차이를 검사한다. 부모/자식 모두 private user directory가 **autoload 이전** 설정되었는지 확인한다. 실사용 `user://`에 쓰지 않는다.

| 검증 | 실제 production 경로 / 역방향 |
|---|---|
| 네 경계 | NODE_MODAL 탈출, MAP_TRANSITION 도착, 미해결 event COMBAT dispatch, RUN_SETTLEMENT 실제 입력 후 메뉴 복귀 목적지 확인 |
| 추가 경계 | 초기 fullscreen map, 실제 floor 11 gauntlet의 다음 opponent 및 match-only reset |
| disk RED | reader disk inspection 제거 |
| seed RED | 금지된 실제 start-card request 호출 |
| plaza RED | bootstrap 전에 resume marker 제거 |
| prewarm RED | saved character와 다른 실제 canonical prewarm key 비교 |
| victory RED | prepared event-victory dispatch callback 제거 |
| fallback RED | 1회 fallback 호출 제거 |
| permanent RED | private fixture의 실제 unlock 파일 변조 |
| cancel RED | 실제 cancel 신호에 session 변경 주입 |
| durable RED | 접수 직후 receipt를 조기 완료로 바꿈 |

의도적 RED는 wrapper exit 1과 비어 있지 않은 **의미 단언 배열**을 함께 요구한다. 레인 거부나 engine error는 역검증 성공으로 세지 않는다. GPU 없는 경계 씰은 기존 owner ports, 실제 pause driver, 실제 reward offer와 runtime owners를 사용하며, audio/render 및 최종 battle endpoint만 fixture adapter로 둔다. 실창 full resume은 실제 menu/boot/registry/render를 사용하여 그 경계를 보완한다. 단위 씰을 모든 경계의 GPU 증명으로 주장하지 않는다.

Vulkan 2020×1246 캡처: [메뉴](qa_evidence/autosave_s4_20260910/continue_new_journey.png), [새 여정 확인](qa_evidence/autosave_s4_20260910/new_journey_confirmation.png), [재개한 샘터](qa_evidence/autosave_s4_20260910/resumed_node_modal.png). 이미지 직접 확인: 작은 새 여정, 큰 이어하기, 한국어 한 줄 확인 문구, 취소 기본 포커스가 보인다.

메뉴 전용 Vulkan은 assertions=8, failures=[], child exit=0, wrapper exit=0이다. Full resume은 S4 assertions=14, failures=[], child exit=0이나 **wrapper exit=1**이다. 기준 커밋의 `stage7_akamu_afterimage_fx_host.gd`가 존재하지 않는 `scripts/core/battle_field_fx_host.gd`를 extends한다. 후보와 무관한 동일 dependency의 focused warning으로도 재현된다. 그 부모 파일은 본 트리에 untracked로만 존재했다. 복사·import·오류 필터 우회하지 않았다. 따라서 full Vulkan GREEN/전체 착지 가능으로 선언하지 않는다.

최종 코드의 불씨 ON full Vulkan에서도 14건/빈 실패 배열/child exit 0과 같은 baseline wrapper RED를 재확인했다. `stutter_h_rev2_transition_smoke` 역시 자체 terminal은 failures=0, engine exit 0이지만 동일한 `battle_pso_prewarmer` 의존성 오류로 wrapper exit 1이다. 이 두 전체 경로를 GREEN 목록에 넣지 않는다.

본 트리 Ponk 단언과 `stage4_map_state.gd` WIP는 손대지 않았다. 위 Stage 7 누락 파일은 별도 baseline RED다. headless 메뉴 load의 성공이 전체 battle script graph의 성공을 뜻하지 않는다. loading budget 상한도 바꾸지 않았다.

후보의 `loading_i_budget_tripwire_smoke`는 wrapper exit 0, `scripts=349 audio=220 textures=59 synthetic_frames=4`, failures=0으로 통과했다. 이 기준 커밋에는 관제탑의 기존 상한 재측정이 이미 포함되어 있다. S4가 상한을 올린 결과가 아니다.

M3 창이 잡히면 다음 Godot 실행을 중지한다. 표준 wrapper뿐 아니라 S4 supervisor의 **각 fresh child 직전**에도 같은 measurement guard를 호출한다. 중간 점유는 BLOCKED exit 75이며 기능 RED와 구분한다. 이미 실행 중인 프로세스만 마치고 남은 case를 빈 창에서 재개한다. 성능 수치/경합 없는 프레임 측정은 이 후보의 증거가 아니다.

## 고정한 생산 전제와 착지 시 재확인 대상

| 전제 | 근거/고정값/드리프트 검사 |
|---|---|
| 저장 wire/schema | 기존 S1 codec/RunState 상수를 참조; 버전·stable phase allowlist 변경 없음 |
| session 10필드 | `Codec.SESSION_TYPES` 동적 순회; codec의 graph/session 교차 검증 재사용 |
| bootstrap 시점 | warmup step 19 initialize 이후 step 20; full resume에서 저장 perk `common_bulk_up=2` 보존 단언 |
| normal loader | 기존 transition/root 예약, EntryScripts와 같은 character/stage 인수; engine fallback은 기존 reverse fixture에만 허용 |
| 신규 명령 vs 저장 상태 | transient resume marker는 wire에 없음; stale online/start-card/prologue/skip 명령은 install에서 소비 |
| 초기 지도 | MAP_TRANSITION의 current==selected가 새 런 첫 지도라는 기존 생산 의미; 별도 wire 필드 없이 overlay 재개 |
| gauntlet | 기존 `build_resume_plan`의 `reset_scope=tower_node_match` 및 boss-slot resolver; stage/floor/recovery 의미 분리 |
| event victory | 기존 `victory_pending`을 먼저 분기; event ID는 결정적 카드 seed 용도만, boss slot은 그대로 |
| 세대와 삭제 | process 내 단일 S2 writer와 S1 run-ID tombstone/barrier 계약; 다중 게임 프로세스의 동시 파일 소유는 추가 지원하지 않음 |
| pause/audio | GRT-058 owner enter/leave, 실제 tooltip gate와 perk/item pause, GRT-034 stop 및 warmed node BGM |
| UI | 기존 quit dialog 구조 경로 재사용; 확인 panel 800×280, 보조 font 22; 기본 한국어/7 catalog |
| receipt 수명 | history limit 256, unknown은 nondurable; retained receipt는 history 만료와 독립 |
| 검증 데이터 | private project config/autoload 선행; resource junction과 imported-only cache 공유, userdata/log/shader cache는 private |
| imported artifacts | source/config hash 일치하는 S3 cache 2385건, artifacts 2668건을 전용 cache로 복사; 전체 `.godot` 공유 없음 |
| baseline 의존성 | Stage 7 parent script의 Git tree 존재 여부를 착지 HEAD에서 재확인; main untracked 파일로 보완 금지 |

전투 득점 체크포인트, 전시 플래그/F10 삭제 배선, W1 보상 저널, W2 ROUTE_AIM 승격, S0b perk capture 대칭, `export_snapshot().stable_boundary` 목록은 수정하지 않았다. 이 후보의 receipt API는 다음 배치의 저장 완료 gate를 위한 수단만 제공한다.
