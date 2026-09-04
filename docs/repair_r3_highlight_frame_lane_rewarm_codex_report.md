# 수리 R3 — 동일 스테이지 frame-lane 재프리웜

검증일: 2026-09-05 KST. 기준 HEAD: `c11ac269792751fb193d282cdc92bc600b9fec51`.
후보 브랜치: `codex/repair-r3-highlight-frame-lane-20260904`.
워크트리: `D:\codex_tmp\bosspong_repair_r3_highlight_frame_lane_c11ac269`.
본 트리 편집·통합·푸시는 하지 않았다.

## 결론과 원인

생산 결함은 **continue reset 뒤 staged frame-lane API를 다시 구동할 idle 호출이
분해 착지에서 유실된 것**이다. stage prewarm 자체가 `false`를 무시하거나
stage-cache 조기 반환 뒤에 frame-lane을 숨긴 결함은 아니었다.

세 RED는 한 원인이 아니었다. 단언을 제거하지 않고 아래처럼 분리하여 수리했다.

| 실패 | 확인한 원인 | 수정 |
|---|---|---|
| frame_lane_revival | `e6c20328f`의 frame controller 3-way 분해에서 기존 revival 호출과 helper 삭제 | intro/warmup gate 뒤에서 기존 staged API를 틱당 한 번 다시 호출. capture가 available이면 중단 |
| frame_product | `483f50ebe` 이후 cached-stage 완료는 mythic detached host도 검증하지만 기존 fixture에는 그 의존성이 없었음 | 실제 API의 host 검증을 보존하고 fixture에 준비 가능한 mythic runtime 추가. 첫 호출 false, 두 번째 true 단언 유지 |
| replay | `512aed0ce` 이후 Tower 기본 ON인데 softlock fixture는 legacy result/reset 경로를 기대 | 해당 fixture만 Tower OFF를 명시하고 종료 시 override 해제. loot 실패 → result 실패 → reset 단언 유지 |

`git show e6c20328f -- godot/scripts/core/battle_scene_frame_controller.gd`에서
`_update_victory_highlight_frame_lane_revival` 호출·정의 삭제를 직접 확인했다.
EH rev1의 capture/playback 생산 파일은 수정하지 않았다.

## 생산 소유자·반환값·reset 감사

1. `BattleSceneMatchFlowDriver.reset_for_continue()` →
   `MatchFlowController.reset_for_stage_transition()` → `MatchResetController` →
   recorder reset → capture `release_all()`. match-scoped viewport/RID와 ready,
   prewarm 플래그는 해제되지만 완료된 boot warmup은 재시작하지 않는다.
2. `BattleBootResourcePrewarmController.prewarm_stage_runtime_resources_step()`은
   **stage cache 검사 이전**에 `prewarm_victory_highlight_frame_lane_step()`을 호출한다.
   미완료 false를 그대로 반환하며, cached-stage여도 mythic host 준비까지 확인한다.
3. frame-lane step은 recorder를 capture에 재연결한다. capture `prewarm_step()`은
   blit draw를 기다리는 동안 false, post-draw/RD texture 준비 후 true를 반환한다.
   startup 실패는 terminal true + unavailable로 끝나 기존 폴백을 허용한다.
4. boot warmup step 17의 `_call_resource_prewarm_bool()`은 bool을 반환하며,
   `should_advance == false`이면 단계 번호를 진행하지 않는다.
   `BattleSceneMatchEventDriver._prewarm_stage_transition_runtime_resources()`도
   staged API bool을 그대로 전달한다.
5. 호환용 동기 `prewarm_stage_runtime_resources()`는 기존 while drain이며, 생산
   event driver는 staged method가 없을 때만 이를 사용한다. 이번 수리에서는
   이 동기 경로를 호출하거나 변경하지 않는다.
6. continue만 boot/transition pump를 재진입하지 못했다. 복원한 idle 호출이
   기존 frame-lane step을 재개하고 available을 확인하여 멈춘다. boot에서 이미
   생성한 모듈과 renderer texture를 재사용한다. 새로운 동기 리소스 로드,
   atlas 처리, 대형 캐시 생성 루프를 draw/process에 추가하지 않았다.

## 변경 파일

- `godot/scripts/core/battle_scene_frame_controller.gd`: 누락된 staged 재구동 연결 복원.
- `godot/tests/victory_highlight_frame_lane_revival_smoke.gd`: 같은 owner/controller로
  재진입 2회. 각각 pending → 다음 틱 ready → ready 이후 no-op 및 실제 frame
  payload 생성 단언. startup 실패 진단/합성 폴백의 별도 negative leg 유지.
- `godot/tests/victory_highlight_frame_product_smoke.gd`: mythic host fixture 보완.
- `godot/tests/victory_highlight_replay_smoke.gd`: legacy route fixture 모드 명시.
- `godot/tools/victory_highlight_fallback_live_qa.gd`: 동일 스테이지 reset/재녹화/
  승리 재생을 2회 반복하고 startup/payload 로그·캡처를 회차별 검증.

## 검증

| 게이트 | 결과 |
|---|---|
| 수정 전 지정 3종 | wrapper exit 1, `PASS=0 FAIL=3 TOTAL=3` |
| 수정 후 지정 3종 | wrapper exit 0, `PASS=3 FAIL=0 TOTAL=3` |
| 역방향 | revival 호출, mythic fixture 의존성, legacy mode 지정만 임시 제거. 강화 단언은 그대로 두고 wrapper exit 1, `PASS=0 FAIL=3 TOTAL=3`. 복원 후 다시 3/3 GREEN |
| 동일 스테이지 상태 검증 | `same_stage_reentries=2 frame_clips=2 frame_lane_not_prewarmed=0` |
| EH 보호 씰 | frame_failure_recovery, recording_guarantee 모두 GREEN. 결승골 선승격·3연속 오류·renderer 고정·startup fallback 유지 |
| 인접 18종 | 17 GREEN, 기존 boot-resource smoke 1 RED(아래 분리) |
| touched warning | 수정한 `.gd` 5/5, wrapper exit 0, no GDScript warnings |
| headless load | wrapper exit 0, graceful headless shutdown terminal 확인 |
| diff check | `git diff --check` exit 0 |
| CI / pre-push | 기존 379개 목록 순서·집합 lockstep. 지정 3종 각각 1회 등록. 새 smoke 파일 없음 |

전체 warning은 아래의 별도 기준 RED로 실패했다. 전체 nightly smoke suite를
완주했다는 의미는 아니다.

### 기존 RED 분리

`battle_boot_resource_prewarm_smoke.gd`의 두 source 단언:

- loading renderer의 `LoadingInkHazeHost.prewarm_assets_threaded_step` 기대 불일치.
- impact flare cache의 `for ray_idx in range(BURST_RAY_COUNT)` 잔존.

이 테스트 및 비교 대상 `battle_boot_warmup_controller.gd`,
`battle_loading_screen_renderer.gd`, `impact_flare_texture_cache.gd`는 각각
`git hash-object`가 기준 HEAD blob과 동일하다. 따라서 이 source 단언 RED는
이번 frame controller 수리로 생긴 회귀가 아니다. 별도 수리 대상으로 남겼다.

## 실창 Vulkan 생산 경로 QA

기존 `run_victory_highlight_fallback_live_qa.ps1` 사용. 1280×900 windowed,
Vulkan 1.4.325 Mobile, RTX 5070. wrapper exit 0.

실제 match-flow reset, frame-controller idle, boot frame-lane prewarm,
GPU capture/recorder, victory presentation, playback/frame renderer를 통과했다.
고정된 QA 필드에서 승리 이벤트를 주입하는 **targeted production-path QA**이며,
사람이 본편 UI를 조작하여 자연 클리어한 전체 게임 2판 검증은 아니다.

| 항목 | 재진입 1 | 재진입 2 |
|---|---:|---:|
| 캡처 생성(결승골 포함) | 161 | 161 |
| 승리 클립 frame 수 | 108 | 108 |
| payload / renderer | frame / frame renderer | frame / frame renderer |
| last_fallback_reason | none | none |
| startup fallback 로그 | 빈 문자열 | 빈 문자열 |
| capture failure | 0 | 0 |
| capture due / dropped | 240 / 80 | 240 / 80 |
| deadline miss / worst work | 1 / 26.278 ms | 1 / 34.738 ms |

terminal:

```text
victory_highlight_fallback_live_qa: ok same_stage_reentries=2 frame_replays=2 frame_lane_not_prewarmed_logs=0 fallback_replays=0
```

두 PNG를 직접 열어 녹화 필드·이동한 공·승리 하이라이트 UI를 확인했다.
관측한 정상 재진입의 startup/payload 로그에는 `frame_lane_not_prewarmed`가 없다.
고장 주입 smoke에서는 해당 로그가 의도대로 발생한다. 로그 코드를 지워서 0으로
만든 것이 아니다. dropped/deadline 수치는 그대로 보고하며, 동시 실행 환경의
이 QA를 무경합 성능 인증으로 해석하지 않는다.

증거 디렉터리:
`D:\codex_tmp\repair_r3_highlight_frame_lane_evidence_20260905_044043`.

- `vulkan_two_reentries.log`
- `same_stage_reentry_1_frame_replay.png`
- `same_stage_reentry_2_frame_replay.png`
- `focused_final.log`, `reverse_final.log`, `restored_final_gates.log`
- `full_warning_scan_final.log`, `missing_cache_seed.log`

## 격리 체크아웃·캐시

완전 체크아웃 17,663 tracked paths, 누락 0. LFS 목록 2,153개에서 pointer 잔존 0.
초기 index/worktree clean. checkout의 366개 LFS pointer 형식 경고는 기준 자산
표현에 관한 것이며 task diff로 만들지 않았다.

기존 `nightly_snapshot_cache.ps1` 호환성 검사로 main의 원본 및 `.import` SHA256이
모두 일치하는 artifact 2,597개를 시딩했다. 후속 검사에서 다른 기존 worktree의
동일 해시 캐시 46개를 추가 복사하고 복사 후 artifact SHA256도 확인했다.
임포터는 실행하지 않았고, 사용자 editor/game과 main `.godot`는 건드리지 않았다.
스모크/스캔 전 격리 트리에 `godot/logs`가 없어
`logs_pre_validation_absent.txt`로 기록했다. 이후 QA 로그·PNG는 위 증거 폴더에 복사했다.

호환 캐시를 찾지 못한 선언 artifact 2개는 억지로 대체하지 않았다:

- `smasher_ghost_smashing_cutin_sheet.png`의 ASTC artifact(데스크톱 BPTC는 있음).
- `viper_chaos_impact_burst_imagegen_v3.png`의 CTEX artifact.

## 최종 전체 스캔 / 인수 제한

전체 warning wrapper exit 1. 0..1800은 오류 없이 완료했고 1800..2250 chunk에서
다음 기존 테스트의 존재하지 않는 멤버 참조를 검출하여 중단했다.

- `active_item_pokhwatan_rebrand_smoke.gd`: `POKHWATAN_PROJECTILE_PATH`,
  `POKHWATAN_IMPACT_STAMP_PATH`, `POKHWATAN_EXPLOSION_STYLE`, `JINROE_TAN_EXPLOSION_STYLE`.
- `active_item_throw_dynamite_renderer_smoke.gd`: `POKRYEOL_HWATONG_*` 상수.

두 테스트와 `active_item_throw_grenade_renderer.gd`, `grenade_explosion_drawer.gd`,
`active_item_throw_dynamite_renderer.gd`의 working blob은 기준 HEAD와 모두 동일하다.
이 baseline parse RED는 수리하지 않았다. 2250 이후 전체 스캔은 미실행이다.
R3 수정 경로 5/5의 warning GREEN과 분리한다.

2026-09-05 마감 시 main HEAD는 `e23b152d3`로 전진해 있었다. 이 후보는 지시대로
착수 기준 `c11ac269`에 유지했으며 rebase/merge/integration은 하지 않았다.
착지 담당자는 최신 통합 트리에서 지정 씰과 기존 baseline RED를 다시 구분해야 한다.
본편 수동 2회 자연 클리어 및 무경합 cold-entry 성능 측정은 미검증이다.
