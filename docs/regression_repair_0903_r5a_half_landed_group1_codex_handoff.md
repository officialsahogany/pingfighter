# 지시문 회귀수리 0903 배치 R5-A — [P0] 반쪽-랜딩 1군 착지 검증 (검증 확정 4클러스터, HEAD-RED 50건)

- 발행: 관제탑 2026-09-03. 기준 HEAD `804be130d` 이후 최신 HEAD. HEAD 락스텝 351/351 (배치 L `5ed625132` 가 `stutter_l_live_gate_smoke.gd` 를 추가해 R5 발행 시 표기한 350 은 스테일이다).
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a_<HEAD7>` (브랜치 `codex/r5a-half-landed-group1-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.
- 이 배치는 **수리가 아니라 착지 후보 검증**이다. 최종 커밋은 관제탑이 한다.

## 배경

R2 격리 측정(`docs/regression_baseline_0903_head_measurement_report.md`)이 HEAD 1,623개 중 372개 RED 를
확정했다. 관제탑의 18레인 병렬 진단 결과, 372건 중 **175건이 반쪽-랜딩 슬라이스**(GRT-031)다. 소비자·씰은
커밋됐는데 소유자가 미커밋으로 남아 있다. 주된 유입 경로는 대량 스냅샷 커밋 2건이다.

- `c2cc477a6`(8/17, "퍽 WIP 통합 스냅샷 착지") — 1,076파일, 스크립트 286 + 테스트 168.
- `ee86a6e41`(7/25, 커밋 제목은 볼 가속 파리티 1줄 수정) — 477파일, 스크립트 99 + 테스트 105.

이 배치는 그중 **적대적 검증까지 통과한(verdict=confirmed) 4클러스터, 50건**을 다룬다.

## 클러스터

### A-1. Stage 2 보유상태 소유자 6종 미착지 (26건, confidence=high)

`c2cc477a6` 가 소비자 `stage2_pillar_background.gd` + 코디네이터 15종을 커밋하면서 소유자 6종을 남겼다.
HEAD 의 6종은 static 헬퍼뿐인데, 커밋된 소비자는 `.new()` 로 인스턴스화해 인스턴스 API 를 호출한다.

- 씰 증거: `git show HEAD:godot/scripts/stages/stage2/stage2_pillar_background.gd | grep -n ambient_state`
  → `_init()` 안 560행 `ambient_state.reset(2206)`. 같은 심볼을
  `git log -S"func reset" -- godot/scripts/stages/stage2/stage2_ambient_visual_state.gd` 로 찾으면 **0건**.
- 착지 후보: `godot/scripts/stages/stage2/stage2_{ambient_visual,boss_rage,chaos_rock_absorb,rock_runtime,rustle,water_visual}_state.gd`
  (총 426줄 순수 추가, 삭제 0) + 아래 더티 테스트 16종.
- 테스트 중 10종은 바이트 클린이라 소유자 6종만으로 GREEN 이 되어야 하고, 16종은 자기 워크트리 갱신도 필요하다.
- **경계**: 같은 디렉터리의 더티 렌더러 6종은 이 착지에 포함하지 말 것.

### A-2. `battle_scene_frame_controller.gd` 분해 미착지 (13건, confidence=high)

13개 오너(`battle_{drive_cutin_presenter,grip_selection_frame_coordinator,lingpet_overlay_presenter,
lingpet_ungated_idle_coordinator,physics_gate_coordinator,result_prewarm_frame_coordinator,
skill_cutin_presenter,spawn_overlay_draw_coordinator,stage_transition_frame_coordinator,
terminal_overlay_draw_presenter,terminal_overlay_idle_coordinator,tutorial_draw_coordinator,
tutorial_idle_coordinator}.gd`)는 전부 HEAD 에 있는데, 이들을 조립할 컨트롤러가 1,299줄 모놀리스 그대로다.
13개 씰이 모두 `frame_source.contains("<Owner>.new()")` 한 줄에서 죽는다.

- **★함정: 통짜 checkout 금지.** 분해본(`f86896206`, 또는 `D:/main/bosspong_web_demo` 의 동일 사본, 500줄)을
  그대로 덮으면 9/1~9/2 착지분이 조용히 역행한다: Z2R 디태치드 FX 정리 `8a5408557`, 피드백16 D HUD
  `a67651f1f`, 배치 C 프리웜·`draw.frame.intro_lookup` `22725d90a`, `80bdc7bbc`.
  **반드시 공통조상 기준 3-way 병합**으로 재구성하고, 역행 0줄을 diff 로 증명하라.
- 동반 착지: `godot/scripts/core/battle_modal_pause_runtime_state.gd`(+ `.uid`, 미추적). 분해된 컨트롤러가
  이를 preload 한다.

### A-3. 패배-컨티뉴 화면 + 매치플로 드라이버 분해 미착지 (7건, confidence=high)

오너 7종과 `battle_defeat_flow_resolver.gd` 는 HEAD 에 있으나 소비자 2종이 미커밋이다.
`defeat_chance_gems_continue_screen.gd` 는 HEAD 1,483줄 / 디스크 516줄,
`battle_scene_match_flow_driver.gd` 는 아직 `_show_defeat_continue_screen` 을 인라인한다.

- 착지 후보 3종을 **한 커밋으로**: 위 2종 + `godot/scripts/core/defeat_continue_visual_projection.gd`.
- 마지막 파일은 수용된 스테이지2 4x4 포탈 그리드와 528px 젬 행을 담고 있다. 빼면 씰 2종이 RED 로 남는다.

### A-4. 메인메뉴 앰비언트 베이크 분해 미착지 (4건, confidence=high)

HEAD 는 여전히 런타임에 비네트를 래스터화하고 이미지를 스캔한다. 베이크 리소스 소비·투영 위임·상수 이관이
전부 미커밋이고, 베이크 `.res` 자체가 더티(216,754 → 325,810 바이트)이며 안개 PNG 3장이 미추적이다.

- **원자적 착지 필수**: 스크립트 4종 + 재베이크 `.res` + 안개 PNG 3장(+`.import`) + 베이커 툴 + 씰 2종.
  마스크 데이터 씰이 새 `.res` 의 픽셀 수(letter 153700/49623, orb 171600/30428)를 하드코딩하므로
  스크립트와 자산을 다른 커밋으로 쪼개면 안 된다.

## 요구

1. 격리 워크트리를 만들고, 클러스터마다 **본 트리 워크트리 버전을 HEAD 위에 적용**한다.
   본 트리 파일은 읽기만 하고, 적용은 격리 트리 안에서만 한다.
   미추적 파일은 복사, 추적 더티 파일은 `git diff` 패치 적용 또는 파일 복사 중 안전한 쪽을 쓰고 어느 쪽인지 보고하라.
2. **클러스터별로 따로** 검증한다. A-1~A-4 를 한 덩어리로 섞지 말 것. 각 클러스터마다:
   - 적용 전/후 해당 테스트 전수 실행(`run_smoke_tests.ps1 -Tests <경로들>`) 결과 표
   - 적용된 파일 목록과 `git diff --stat`
   - 그 클러스터가 건드린 오너의 **형제 스모크**(같은 디렉터리·같은 오너를 preload 하는 것)도 실행해 회귀 0 확인
3. A-2 는 3-way 병합 결과에 대해 **역행 감사**를 별도로 보고한다. 위 4개 커밋이 도입한 라인이 결과물에
   전부 살아 있는지 커밋별로 grep 하고 표로 제시하라.
4. 표준 게이트: 변경 파일 워닝 스캔(`-Paths`), `run_headless_load_check.ps1`, `git diff --check`.
5. **커밋하지 말 것.** 격리 트리에 파일만 놓고, 관제탑이 착지할 수 있도록 클러스터별 파일 목록을 보고한다.
   격리 브랜치에 커밋해도 되지만 클러스터당 1커밋으로 분리하라.

## 수용 기준

- 클러스터별 전/후 표에서 대상 테스트가 GREEN 으로 바뀌었음이 실행 출력으로 증명될 것.
- 형제 스모크 회귀 0. GREEN 이 되지 않은 잔여는 원인과 함께 명시(추정 금지, 관측된 첫 오류 인용).
- A-2 역행 감사 표에서 4개 커밋 도입분 손실 0.
- 표준 게이트 GREEN, 락스텝 351 불변.

## 보고 형식

클러스터 4개 각각: 적용 파일 목록 / 전·후 스모크 표 / 형제 스모크 결과 / 잔여 RED 와 원인.
말미에 관제탑 착지용 파일 목록을 클러스터별 코드블록으로 동봉하라.
