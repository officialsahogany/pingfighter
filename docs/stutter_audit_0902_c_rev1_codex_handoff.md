# 지시문 끊김조사 0902 배치 C 수정 1차 — 첫 전투 draw 잔여 스톨(비계측 ~4초)·ready 시점 1.1초·공 소환 시네마틱 호스트 1.26초

발행: 2026-09-02 관제탑. 배치 C 후보 `ae4312603`(브랜치 `codex/stutter-c-battle-start-head-20260902`)
검토·착지 완료: `22725d90a`(본 트리 WIP 와 3-way, 충돌 10곳 해소, 게이트 전부 GREEN). 이 문서는
착지 후 관제탑이 **실제 LFS 자산이 있는 본 트리에서** 실창 프로브로 잰 잔여 항목이다. 기준 HEAD
`22725d90a` 이후 최신. 격리 워크트리는 기존 `C:\Users\woduq\.codex\tmp\bosspong_stutter_c_7537c6e97`
를 최신 HEAD 로 갱신해 재사용하거나 새로 만들어라. **본 트리 편집·통합·푸시 금지.**

## 관제탑 실측 (본 트리 HEAD `22725d90a`, 실창, BelowNormal, 동시 Godot 4프로세스 + 라이브 게임 = 강한 경합)

로그: `D:\tmp\stutter_audit_0902\probe_results\stutter_c_live_probe_20260902_095124.log`
(스매셔 1층 직행, 부트 워밍업 → 전투 초기화 → 900프레임).

통과한 것:
- 로딩 화면 첫 draw: `draw.frame.intro_or_boot` max **142ms** (라이브 13.4초 → 해소).
- 서브 대기 경로 라벨 공백 없음. `physics.frame_flow.*` 최대 10ms, `physics.callback.viper_wall_leap_observe`
  0ms(스매셔 판 콜드 생성 소멸).
- `draw.loading.*` 프레임당 ≤ 25ms.

남은 것(경합 상태 값이므로 절대치는 과대, 구조는 유효):

| 항목 | 값 | 라벨/근거 |
|---|---|---|
| 전투 초기화 직후 단일 프레임 | 6,918ms | post_warm 프레임 델타 max. 같은 구간 `draw.frame.total` max 5,080ms, 하위 라벨 최대는 `draw.pillar_overlay.total` 552 · `draw.scene.total` 421 · `draw.pillar_hud_overlay.total` 358 · `context.deps` 335ms → **약 4초가 draw 하위 라벨 밖**(INFERRED: 첫 전투 프레임의 파이프라인/셰이더 컴파일로 렌더 스레드가 막혀 메인의 RS 호출이 대기) |
| 공 소환 begin | 1,264ms | `process.intro.begin_ball_spawn.acquisition_cinematic` (획득 시네마틱 호스트 콜드 생성, GRT-042 클래스) |
| ready 시점 첫 draw 프리웜 | 1,124ms | `startup.prewarm_first_draw_loading`. 씬 전환 프레임에 얹혀 "확정 → 로딩 화면 등장" 사이 정지로 남는다(첫 process 프레임 2,424ms) |
| 필러 HUD 콜드 생성 경고 | 155ms·195ms | `[PrewarmColdInstantiate] smasher_combo_renderer`, `stage1_dalji_boss_skill_hud_renderer` (draw 경로 첫 fetch) |

## C-rev1 요구

1. **첫 전투 draw 의 비계측 4초를 귀속시켜라.** (a) `draw.frame.total` 아래 shell/frame-controller
   레벨에 남은 공백을 라벨로 닫고, (b) 첫 전투 프레임 직전에 `BattlePsoPrewarmer` 가 실제로 어떤
   파이프라인을 데웠는지와 첫 프레임에서 새로 컴파일된 셰이더(오늘 착지된 무공 HUD 발동 오오라
   `runtime_perk_hud_activation_aura.gdshader`, 포웅귀 절차 FX, 거미줄 등 신규 셰이더 포함)를 대조하라.
   Godot 는 렌더 스레드 컴파일 중 메인 스레드 RS 명령 큐가 차면 블로킹되므로 스크립트 라벨에는
   "draw 총합만 크고 하위는 작음"으로 나타난다. 누락 셰이더는 PSO 프리웜 목록에 추가하고, 프리웜
   소유자 커버리지를 씰로 잠가라(신규 셰이더 파일이 목록에 없으면 RED).
2. **획득 시네마틱 호스트를 이산 시점으로**: `begin_ball_spawn` 에서 콜드 생성되는 호스트(11노드 +
   GPUParticles + ShaderMaterial, 6월 기록 52ms → 지금 1.26초)를 부트 스텝 16/17 로 옮기고 소비자는
   peek 만 쓴다. 씰: begin 시 fake registry 생성 호출 0.
3. **ready 시점 1.1초 분할**: `_prewarm_first_draw_loading` 이 만드는 인트로 컨트롤러·로고·로딩
   렌더러·로딩 호스트 중 무엇이 1.1초인지 하위 라벨로 나누고, 씬 전환 전(캐릭터 선택 확정 인트로
   구간)으로 옮길 수 있는 것은 옮겨라. 목표: 확정 플래시 종료 → 로딩 화면 첫 표시 ≤ 500ms.
4. 필러 HUD `PrewarmColdInstantiate` 2건을 BASE_PREWARM_MODULE_KEYS 에 추가(경고 0).
5. **C-3 라이브 검증**: 실제 LFS 자산이 있는 트리에서 득점 2회를 포함한 라이브 1판을 돌려
   `process.frame.result_texture_prewarm max ≤ 20ms` 를 로그로 회신하라. 격리 트리에 LFS 포인터만 있으면
   `git lfs pull` 로 채우거나 관제탑에 실측을 요청하라(관제탑 실측 가능).

수용 기준(경합 없는 독립 실행): 전투 초기화 이후 첫 10프레임 단일 프레임 ≤ 200ms, 이후 ≤ 33ms.
`begin_ball_spawn` ≤ 100ms. 확정 → 로딩 화면 첫 표시 ≤ 500ms.

## 보고 형식·완료 기준

표준 게이트 전체 + 실창 프로브 표(경합 유무 명시) + PSO 커버리지 대조표. 격리 후보 커밋 tip 을
회신하라. 착지는 관제탑이 한다.
