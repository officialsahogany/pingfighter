# 지시문 EB : 에너지 공 오오라 파티클 잔존 (최종 승리·경로 서브 뒤 마지막 공 위치에 청록 광점 잔상)

발행: 2026-09-02 관제탑. 기준 HEAD `9afa91285`. 증거 정본:
`D:\tmp\ponk_realpath_0902\run6\` (02_reward_pick.png·04_npc_node_question.png, 파티클 덤프는
같은 폴더 `ponk_realpath_probe_*.log`). 재현 프로브: `D:\tmp\ponk_realpath_0902\probe\`
(`stage4_ponk_realpath_probe.gd` + `run_ponk_realpath_probe.ps1`).

격리 워크트리 `D:\codex_tmp\bosspong_energy_ball_aura_9afa91285`, 브랜치
`codex/energy-ball-aura-residue-20260902`. **본 트리 편집·통합·푸시 금지.** 착수 전
`.claude/rules/godot-runtime-traps.md` GRT-062(증보: 코어 detached 호스트 전수)·GRT-016·GRT-034 를
읽어라. 이 건은 스테이지 4 퐁크 승리 잔상 패치(별건, 본 트리 미착지)와 **섞지 않는다**.

## 실측 (실경로 프로브 run6, 실제 main 씬·생산 승리 래더)

| 체크포인트 | 가시 파티클 | 위치(canvas) |
|---|---|---|
| 01 전투 중 | `EnergyBallFxHost/EnergyBallGpuAuraParticles` emitting=true (정상) + 퐁크 3종 | (1146, 623) |
| 02 보상 선택 화면 (공 비활성) | `EnergyBallGpuAuraParticles` **emitting=true, visible** | (1146, 623) 마지막 공 위치 |
| 03 노드 지도 | 경로 서브 공이 다시 활성이라 호스트가 공을 따라감 | 하단 |
| 04 NPC 노드 (모닥불) | `EnergyBallGpuAuraParticles` **emitting=true, visible** | (1349, 408) 표적 명중 지점 |

퐁크 호스트는 02·03·04 에서 모두 비가시(별건 패치 효과). 남은 것은 에너지 공 오오라 하나다.
화면상 청록 광점 무리 + 희미한 동심원 링으로 보인다.

## 기전

1. `godot/scripts/core/battle_playfield_ball_drawer.gd:44` `draw_ball` 은 `should_draw=false`
   (`ball_active=false` 이고 서브 대기 아님, `battle_draw_ball_context.gd:43`)면 `{}` 를 바로
   돌려 `ball_renderer.draw_current`/`clear` 어느 쪽도 타지 않는다. 그래서
   `energy_ball_renderer.hide_node_fx()` 가 호출되지 않는다.
2. 최종 득점은 `match_score_event_controller._start_scoreboard_or_reset_ball`(:200-) 이 점수판만
   시작하고 `reset_ball` 을 부르지 않는다. 비최종 득점만 `ball_round_effect_cleanup.clear_ball_renderer`
   (:20) 경유로 숨는다.
3. 경로 서브 명중/미스는 `tower_ascent_route_serve_runtime._hide_owned_ball`(:501) 이
   `ball_active=false`·`ball_vel=0` 만 쓴다.
4. `EnergyBallFxHost` 는 `energy_ball_renderer._get_or_create_fx_host`(:504) 가 배틀 캔버스에
   deferred 부착만 하고 `BattleDetachedFxHostRegistry.register_target` 을 하지 않으며 이름도
   `DEFAULT_DIRECT_HOST_FALLBACK_NAMES` 에 없다. 따라서 Z2R 지도 진입 정리
   (`_try_start_tower_ascent_vertical_slice`, `8a5408557`)와 승리 경계 정리가 모두 지나친다.
   GRT-062 증보("코어 detached 호스트 전수") 위반이다.

## EB-1 (필수) 방어선 1 : 공 비활성 경로에서 즉시 숨김

- `battle_playfield_ball_drawer.draw_ball` 의 `should_draw=false` 반환 전에 `ball_renderer.clear()`
  (최소 `energy_renderer.hide_node_fx()`)를 호출한다. 매 프레임 지나는 경로이므로 이미 숨겨진
  상태에서는 no-op 비용이어야 한다(반복 `set_active(false)` 의 대입 비용·`queue_redraw` 유무 확인,
  필요하면 renderer 쪽에 "이미 비활성" 가드).
- `EnergyBallFxHost.set_active(false)`(:136) 가 `visible=false`·`_aura_particles.emitting=false`·
  burst emitting=false 를 모두 보장하는지, `_update_particles`(:345-364) 가 비활성 상태에서 다시
  emitting 을 켤 수 없는지 확인한다.
- ROUTE_AIM 동안 배틀 draw 가 `draw_ball` 을 지나는지 확인한다. 지나지 않으면
  `_hide_owned_ball` 에서 `ball_renderer.clear()` 를 직접 호출한다.
- 에너지 공 시각(색·양·LOD·펄스)은 바꾸지 않는다. 숨김 타이밍만 고친다.

## EB-2 (필수) 방어선 2 : 분리 호스트 레지스트리 등록

- `energy_ball_renderer._get_or_create_fx_host`/`_ensure_fx_host` 의 생성·재사용 양쪽에서
  `BattleDetachedFxHostRegistry.register_target(fx_host, parent, GROUP_CORE_BATTLE_PRESENTATION)`.
  deferred add 이후 owner 약참조가 유효한지 확인.
- `DEFAULT_DIRECT_HOST_FALLBACK_NAMES` 에 `"EnergyBallFxHost"` 추가(직접 자식 폴백).
- `tear_down(false)`(:147) 계약: 활성/파티클/트윈 0, warmed 자식 노드 보존. `free_self=true`
  (씬 teardown) 뒤 renderer 의 `fx_host` 참조가 `_is_valid_fx_host` 로 안전하게 재생성되는지 확인.
- 반증 픽스처: 기존 `FEEDBACK17_Z2_DISABLE_REGISTERED_HOST_CLEANUP_FIXTURE` 는 stage4 그룹 전용이다.
  EB-1 가드를 끄는 env 1개(예: `ENERGY_BALL_DISABLE_FX_HOST_HIDE_FIXTURE`)를 같은 형식으로 둔다.

## EB-3 (필수) 집중 씰

새 스모크 `godot/tests/energy_ball_fx_host_lifecycle_smoke.gd`. CI·pre-push 목록 락스텝 등록.

1. 공 비활성 레그: 실제 `EnergyBallFxHost` 를 fake 캔버스에 부착, `sync_state(active=true)` 로
   emitting 확인 → owner `ball_active=false` 로 `battle_playfield_ball_drawer.draw_ball` 생산 경로
   1회 → `visible=false`·`EnergyBallGpuAuraParticles.emitting=false`. 반증: EB-1 env 설정 시 RED.
2. 최종 승리 레그: `match_score_event_controller.handle_score_event` 생산 경로로 7점째 득점
   (점수판 start, `reset_ball` 미호출) 뒤 draw 1회 → 숨김.
3. 지도 진입 레그: `BattleSceneMatchFlowDriver._try_start_tower_ascent_vertical_slice` 픽스처
   (`stage4_ponk_fx_host_lifecycle_smoke` 의 FakeTowerFlowOwner 패턴)로 등록된
   `EnergyBallFxHost.tear_down(false)` 가 정확히 1회, warmed 파티클 노드 보존. 반증: 등록 경로
   제거 시 RED. 직접 자식 폴백 레그도 별도로.
4. 경로 서브 명중 레그: owner 가 Node 인 실제 `_hide_owned_ball`(fixture_mode=false) 뒤 draw 1회 → 숨김.

기존 `energy_ball_air_strike_lod_budget_smoke`·`stage4_ponk_fx_host_lifecycle_smoke` 등 에너지 공·
분리 호스트 씰은 GREEN 유지.

## EB-4 (필수) 실캡처

- 재현 프로브를 격리 워크트리 경로로(`-ProjectPath`) 돌려 보상 선택·지도·NPC 노드 3장을 다시
  찍는다. `_dump_visible_fx` 에 `EnergyBallFxHost` 가 02·04 에서 나오지 않아야 하고 GPU 파티클 가시 0.
- 반대 방향: 01 전투 중에는 오오라가 정상 표시(과잉 숨김 반증).
- 프로브는 퐁크 강제 발동을 포함하지만 격리 워크트리(HEAD)에는 퐁크 승리 정리 패치가 없다.
  퐁크 호스트 잔존은 이 건의 기대값에서 제외하고 에너지 공 항목만 판정하라.

## 경계·금지

- 퐁크 패치 파일 수정 금지: `battle_scene_match_flow_driver.gd`,
  `stage4_ponk_fx_host_lifecycle_smoke.gd`, `stage4_ponk_fx_host_lifecycle_visual_qa.gd`.
- 에디터가 열려 있다. headless `--import` 금지, 표준 래퍼(`-AllowDuringPlay`)만 사용.
- 작업 시작 전 `git status --short -- godot/scripts/lingpet/lingpet_enhancement_buff_store.gd` 가
  clean 인지 확인(9/2 `vaklr`→`var` 복원, HEAD 동일). 더티면 관제탑에 회신하고 손대지 마라.

## 보고 형식·완료 기준

표준 게이트(집중 스모크 4레그 + 반증, 헤드리스 로드, 경고 스캔 `-Paths`, `git diff --check`) +
EB-4 캡처 3장 + 덤프 로그 + 격리 후보 커밋 tip. 착지는 관제탑이 한다.
