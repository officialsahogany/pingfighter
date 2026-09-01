# 지시문 끊김조사 0902 배치 C — 전투 시작 직후 일회성 정지 (13.4초 첫 draw, 4.1초 첫 물리틱, 0.5~1.0초 연출 시작)

발행: 2026-09-02 관제탑. 기준 HEAD `f1a28ebe5`. 증거 정본:
`D:\tmp\stutter_audit_0902\live_godot_2026-09-02_0521_editor_run.log`(에디터 F5, 1층
스매셔). 이 배치는 로딩 화면이 끝난 뒤 첫 서브까지의 정지들을 다룬다. 로딩 자체는 배치 B.

격리 워크트리 `D:\codex_tmp\bosspong_stutter_c_f1a28ebe5`, 브랜치
`codex/stutter-c-battle-start-20260902`. **본 트리 편집·통합·푸시 금지.** 착수 전
`.claude/rules/godot-runtime-traps.md` GRT-003·GRT-042·GRT-060, `docs/godot_perf_optimization_playbook.md`
#1(계측 먼저)·#3 을 읽어라. 원칙: **라벨 먼저, 수정은 라벨이 범인을 가리킨 뒤.**

## 실측 (라이브, 행 번호는 로그 기준)

| 정지 | 값 | 위치 |
|---|---|---|
| main.tscn 첫 draw 프레임 | 13,833ms (`draw.frame.intro_or_boot` 13,412ms n=1) | 행 5~9, 로딩 화면이 뜨기 전 |
| 등정 시작 카드 begin | `process.intro.begin_stage_landing` 528ms | 행 514 창 (카드 창 fps 46 → 64, draw avg 6.5ms max 16ms, 521 draw calls) |
| 한미량 서막 begin | `begin_stage_landing` 668ms, `stage1_han_miryang_prologue_update` max 24ms | 행 526 창 |
| 공 소환 begin + 첫 전투 draw | 탐색 보고 951ms + 539ms | 행 548 창 |
| 첫 라이브 물리 틱 | `physics.update_driver.flow_update` max 4,138ms n=8, 하위 콜백 최대 5ms | 행 562 창, **라벨 없는 구간** |
| 캐릭터 정보창 닫힘 직후 | 물리 캐치업 1프레임 (nP 188 vs nD 130) | 행 15370 창, 낮음 |

INFERRED: 13.4초 첫 draw 는 로딩 화면 렌더러 첫 draw 의 콜드 모듈 체인(펜귄 인트로 스킵 후
`battle_scene_intro_frame_controller.draw_intro_or_boot` :126-)이 유력하나 하위 라벨이 없다.
4.1초 틱은 서브 대기 경로의 비계측 호출이며 탐색 보고는 스매셔 판에서 `viper_skill_runtime`
콜드 생성을 의심한다(미검증).

## C-1 (필수) — 계측 보강

1. `draw_intro_or_boot` 내부(로딩 화면 렌더러 `battle_loading_screen_renderer.gd`, 스테인드
   글라스·카메오·먹연 호스트, 폰트 로드 :438)에 gap-free 하위 라벨.
2. `battle_frame_flow_controller.update` 서브 대기 경로의 `_call(callbacks, ...)` 마다 라벨
   (행 562 창에서 4,138ms 가 어느 호출인지 잡히게).
3. `begin_stage_landing`(등정 카드 `tower_start_card_state.begin` 의 오퍼 빌드 `_cold_build_msec`
   가 기록만 되고 로그에 안 남는다 → 라벨로), 서막 begin, 공 소환 begin 각각.
4. 등정 카드 draw(`draw_tower_start_card`)에 하위 라벨.

라이브 1판(에디터 아님, 독립 exe)으로 라벨 분포를 회신하라. 계측 자체는 비용 중립이어야
한다(playbook 규율 1).

## C-2 (필수) — 라벨이 가리킨 콜드 생성을 이산 시점으로 이동

원칙 GRT-003/042: 첫 draw·첫 틱·연출 begin 에서 `get_instance`/`load`/노드 생성/셰이더
컴파일이 일어나면 부트 프리웜(스텝 11~17) 또는 로딩 화면 마지막 단계로 옮기고, 소비자는
`get_cached_instance`(peek)로만 읽는다. 예상 후보: 로딩 화면 첫 draw 의 렌더러 모듈 체인,
`viper_skill_runtime` 류 캐릭터 무관 모듈, 등정 카드 오퍼 빌더, 서막 프리웜
`prewarm_assets_step`/`prewarm_runtime_nodes_step` 를 begin 한 프레임에 전부 도는 구조(슬라이스
필요), 공 소환 포털 호스트.

수용 기준(라이브 로그): 로딩 화면 끝 → 첫 서브 사이 단일 프레임 ≤ 100ms, 로딩 화면 첫
draw ≤ 200ms, 등정 카드 창 fps ≥ 70.

씰: 프리웜 완료 후 첫 draw/첫 틱/각 begin 에서 fake registry `get_instance` 콜드 생성 0회,
반증 레그는 프리웜 키 제거 시 RED. 결과 화면·등정 카드처럼 이미 봉인된 소비자 계약
(`stage1_pillar_prewarm_gold_no_result_screen_smoke` 등)을 깨지 말 것.

## C-3 (권장) — 결과 시트 프리웜의 첫 득점 정지

`godot/scripts/resources/battle_result_texture_prewarm_controller.gd`(:18-160,
`battle_resources.gd` :470-490 경유, 득점 이벤트가 큐잉). 라이브 행 578: 175ms max n=9,
행 10329: 142ms max n=11, 이후 득점은 0ms(캐시). 무손실 1120²/1536×1024 시트의
`load_threaded_get` 마무리가 메인 프레임에 얹힌다. 방향: 부트 스텝 18 이 이미 결과 자산을
프리웜하니 첫 득점 전(서브 대기)에 같은 스펙을 미리 스트리밍하거나 마무리를 프레임당
1건·예산으로 나눈다. 수용: `process.frame.result_texture_prewarm max` ≤ 20ms.

## 보고 형식·완료 기준

표준 게이트 전체 + C-1 라벨 분포(독립 exe 라이브 1판) + 수정 후 같은 판의 표. 격리 후보
커밋 tip 을 회신하라. 착지는 관제탑이 한다.
