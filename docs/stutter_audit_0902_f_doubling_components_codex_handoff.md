# 지시문 끊김조사 0902 배치 F — 실플레이 더블링 61.2%를 만드는 컴포넌트 6종을 제거하라

발행 2026-09-05 (관제탑 Claude). 대상 Codex. 배치 E 수정1(`bd89c816c`)·L 수정3 과 **별건**이며 그 둘을 건드리지 않는다.
정본 판정 문서: `docs/stutter_audit_0902_live_play_report_20260905.md`. 이 지시문은 그 보고서의 "필요한 증거 2·3" 을
실제 수정으로 옮긴다.

## 0. 실판 증거 (원본 로그: `D:\tmp\stutter_audit_0902\live_play_20260905_0126\godot.log`, 21.7MB, 읽기 전용)

세션: 에디터 F5, 캡 72·VSync off·Vulkan·144Hz, smasher, 스테이지 1→7 약 36분, companion Godot 0.
정본 지표(`docs/frame_budget_72fps_optimization_design.md` §측정 방법): 더블링 = `[BattlePerf-Samples]` 창의
`process.shell.delta max ≥ 27.776ms`, 전투 창 필터 `00.playfield_frame_total n ≥ 100`.

| 스테이지 | 유효 창 | 더블링 | 게이트(<15%) |
|---|---|---|---|
| 1 | 96 | 18.8% | FAIL |
| 2 | 75 | 28.0% | FAIL |
| 3 | 151 | 61.6% | FAIL |
| 4 | 72 | 93.1% | FAIL |
| 5 | 75 | 74.7% | 확장 적용 시 FAIL |
| 6 | 82 | 85.4% | 확장 적용 시 FAIL |
| 7 | 37 | 94.6% | 확장 적용 시 FAIL |
| 전체 | 588 | 61.2% | — |

**관찰자 효과가 아니다.** 더블링 창 284개 전부에서 process/draw/physics 셸 중 하나 이상의 max 가 8.3ms 를 넘었다.
정본 문서가 남긴 "스크립트 전부 ≤8.3ms + 양자화 스킵" 서명은 0건.

더블링 창에서 8ms 를 넘긴 컴포넌트(창 수 = max ≥ 8ms 인 2초 창 수):

| 샘플 키 | 창 수 | 최악 | 발생 위치 | 소유 파일 |
|---|---|---|---|---|
| `physics.items.active_runtime` | 3 | **6,833ms** (w110 s1) | 액티브 아이템 첫 사용 1회 | `scripts/core/battle_scene_item_update_driver.gd` |
| `physics.scoreboard_result.victory_presentation` | 8 | **1,189ms** (s1), 374(s3), 256(s6), 162(s7), 92(s5) | 스테이지 클리어마다 | `scripts/core/battle_scene_match_flow_driver.gd` `_try_start_victory_presentation` |
| `draw.scene.tower_reward_pick` | **89** | 123ms (s7), 96·89·79(s4), 54(s2) | 보상 선택 화면이 열려 있는 **모든 프레임** | `scripts/core/battle_scene_drawer.gd` `_draw_tower_reward_pick` → `scripts/hud/runtime_perk_overlay_renderer.gd` |
| `physics.lingpet.prewarm_step` (flow_update 안) | 2 | 595·306ms (w582-583, 4 진입 직후) | 전투 틱 안에서 프리웜 | lingpet update 콜백 → prewarm_step |
| `process.frame.stage_transition_loading.step.6` / `draw.pillar_overlay.hud` | 1 | 386ms / 320ms (w580, 4 진입) | 전환 로딩 마지막 스텝 | 전환 로딩 오너 / 필러 HUD |
| `draw.scene.playfield` | 43 | 68ms (s1), 31, 15, 11(s3), 10(s7) | 상시 | `battle_scene_drawer.gd` `_draw_playfield_scene` |
| `draw.scene.pillar_scene` / `draw.scene.post_pillar_hud` | 3 / 6 | 53ms (s7) / 11ms ×5 연속(s6) | 상시 | `_draw_pillar_scene` / `_draw_pillar_hud_scene` |
| `physics.update_driver.flow_update` | **210** | 6,837(=아이템), 601·313(=lingpet), 202, 90 | 상시 8~45ms 스파이크 | `scripts/core/battle_scene_update_driver.gd` |

상시 배경: `draw.frame.battle_scene` 프레임당 avg p50 **6.4ms**, p95 **14.3ms**, max p95 36.7ms. 72fps 예산 13.9ms 를
물리 틱과 나눠 써야 하는데 그리기만으로 예산을 넘는 창이 5% 다. 틱 10ms + 그리기 10ms = 20ms 프레임 → 다음 프레임에
틱 2개 → 캐치업 연쇄가 더블링의 상시 기저다(이 인과는 F6 에서 틱 수로 증명할 것, 지금은 가설).

## 1. 요구

### F1 — 액티브 아이템 첫 사용 6.8초 정지 (차단급)

w110(스테이지 1)에서 `physics.items.active_runtime` 단일 틱 6,833ms. 어떤 아이템인지 로그에 없다.
1. `battle_scene_item_update_driver.gd` 의 액티브 런타임 샘플을 **아이템 키별**로 쪼개라
   (`physics.items.active_runtime.<item_key>`). 계측이 먼저다.
2. smasher 로드아웃에서 얻을 수 있는 액티브 아이템 전부를 새 전투에서 1회씩 첫 사용해 6.8초의 주인을 지목하라.
3. 콜드 작업(스크립트 인스턴스·텍스처·시트·셰이더·파티클 머티리얼)을 부트 프리웜 오너로 옮겨라.
   GRT-042(경량 값 위해 무거운 모듈 콜드 생성 금지)·GRT-063(호출자 없음 ≠ 누수 없음, 부트 소유자 부재) 규칙 준수.
   `_draw`/`_process`/`_physics_process` 에서 할당·로드·슬라이스 금지(AGENTS 런타임 안전 규칙).
4. 씰: 새 전투에서 **모든** 액티브 아이템의 첫 사용 틱 비용 ≤ 4ms. 역검증: 프리웜 등록을 제거한 픽스처에서 RED.

### F2 — 승리 연출 시작이 물리 틱을 92~1,189ms 붙잡는다 (HIGH)

`_try_start_victory_presentation` 이 하이라이트 포즈 커버리지·재생 페이로드·프레임 렌더러를 **동기**로 만든다
(로그에서 `victory_highlight_pose_coverage/playback_payloads/playback_renderer` 가 그 틱에 함께 찍힘). 스테이지 1 은 1.19초.
1. 무엇이 1,189ms 인지 하위 샘플로 분해하라(포즈 커버리지 계산·페이로드 빌드·렌더러 인스턴스·텍스처).
2. 매치 포인트(다음 득점으로 클리어 가능) 진입 시점에 미리 준비하거나, 시작 프레임을 예산 슬라이스(≤4ms/틱)로 나눠라.
   연출의 첫 프레임 타이밍·모양은 픽셀 동일해야 한다.
3. 씰: 스테이지 클리어 틱 비용 ≤ 8ms(7 스테이지 전부). 역검증: 선준비를 끄면 RED.

### F3 — 보상 선택 화면이 열려 있는 동안 프레임당 54~123ms (HIGH)

`draw.scene.tower_reward_pick` 이 89개 창에서 8ms 초과, 즉 화면이 떠 있는 내내 10fps 대다. 콜드가 아니라 **매 프레임** 비용.
1. `_draw_tower_reward_pick` → `runtime_perk_overlay_renderer.gd` 경로에서 프레임마다 반복되는 것(문자열 조립·로컬라이즈
   조회·레이아웃 계산·TextLine/Paragraph 생성·폰트 셰이핑)을 찍어라.
2. 선택지 집합이 바뀔 때만 다시 만드는 캐시로 옮겨라(GRT-032 카탈로그 룩업·딥카피 금지 참고). 호버/포커스는 캐시 위에
   가벼운 오버레이만.
3. 씰: 보상 화면 표시 중 `draw.scene.tower_reward_pick` ≤ 4ms/프레임(p95). 픽셀 캡처 전후 동일(760x750, 선택지 3종 이상).

### F4 — 스테이지 진입 프리웜이 전투 틱 안에서 돈다 (HIGH)

4 진입 직후 `physics.lingpet.prewarm_step` 이 flow_update 안에서 595·306ms, 같은 구간 전환 로딩 step.6 386ms,
`draw.pillar_overlay.hud` 320ms.
1. lingpet prewarm_step 을 전환 로딩 단계로 옮기거나 ≤4ms 슬라이스로 쪼개라. 전투 틱 안에서 4ms 를 넘는 프리웜 금지.
2. 전환 로딩 step.6 과 필러 HUD 첫 그리기 320ms 의 내용을 분해하고 같은 규칙으로 옮겨라.
3. 씰: 스테이지 진입 후 첫 5초 동안 `physics.shell.total` max ≤ 8ms, `draw.shell.total` max ≤ 12ms(스테이지 2~7 전부).
   4 진입은 정본 보고서의 근사 30초 정지 구간이므로 진입 전체 벽시계도 전·후로 보고.

### F5 — 상시 그리기 예산 (HIGH)

`draw.frame.battle_scene` avg p50 6.4 / p95 14.3ms. playfield 68ms(43창), pillar_scene 53ms, post_pillar_hud 11ms 연속.
`draw.playfield.*` 하위 샘플 키가 Samples 에 **없다**(계측 공백).
1. `_draw_playfield_scene`·`_draw_pillar_scene`·`_draw_pillar_hud_scene` 하위를 샘플링해 무엇이 p95 를 만드는지 찍어라.
2. 상위 3개를 고쳐라. 기법은 `docs/godot_perf_optimization_playbook.md` 6기법(캐시·프리베이크·draw_primitive·
   정적 레이어 분리 등). GRT-066(draw_colored_polygon 호출당 삼각분할)·GRT-006(애니 폴리곤 삼각분할) 확인.
3. 씰: 전투 중 `draw.frame.battle_scene` p95 ≤ 8ms, 단일 하위 컴포넌트 max ≤ 8ms(스테이지 1~4 각 2분). 픽셀 동일.

### F6 — flow_update 8~45ms 스파이크의 주인을 찍어라 (MEDIUM, 진단 선행)

flow_update 가 210/284 더블링 창에서 8ms 를 넘지만, 샘플된 콜백(ball 18.5ms 14창, active_items 2창) 은 대부분 작다.
1. update driver 의 콜백 전부와 드라이버 자체 오버헤드(build_callbacks/build_deps/lookup)를 빠짐없이 샘플링하라.
2. 프레임 링(`battle_perf_frame_ring.gd`)으로 더블링 창의 `process.shell.delta` 를 단조시각·frame ID·**physics tick count**
   와 연결해 "틱 2개 이상이 한 프레임에 물린 비율"을 보고하라. 이것이 캐치업 가설의 증명/기각이다.
3. 지목된 상위 2개를 고쳐라. 고치기 전 진단 결과를 먼저 회신해도 된다.

### F7 — 에디터 쪽 관찰자 효과를 먼저 분리하라 (HIGH, 진단 선행 — 9/5 추가)

실판 세션 동안 **에디터**(F5 호스트) Output 에 `ERROR: QueuePresentKHR failed with error: VK_ERROR_SURFACE_LOST_KHR` 가
프레임마다 찍혔다(게임 로그에는 0건 → 에디터 프로세스의 스왑체인). 환경: 게임 창이 fullscreen 으로 에디터 창을 완전히
가림 + 모니터 2대(LG UltraGear 144Hz, Realtek DR1602 USB 포터블) + GPU 2개(RTX 5070, AMD iGPU). 에디터는 매 프레임
스왑체인 재생성을 시도하며 실패하고, 동시에 게임의 `[BattlePerf-Samples]`(671키, 창당 약 40KB/2초)가 디버거 파이프로
Output 독에 쌓인다. 더블링%가 세션 진행과 함께 18.8 → 28 → 61.6 → 93.1 로 오른 것은 "후반 스테이지가 무겁다"로도,
"에디터 Output 독이 커져 에디터 CPU 가 늘었다"로도 설명된다. 둘을 갈라야 F1~F6 의 전·후 비교가 성립한다.

1. **같은 로드아웃으로 두 레인**: (a) 에디터 F5, (b) 에디터 없이 단독 실행(`Godot_*.exe --path godot` 또는 익스포트).
   각 스테이지 1~4 2분, 정본 더블링 표를 나란히. (b) 가 (a) 보다 유의하게 낮으면 에디터 관찰자 효과가 실재한다.
2. (a) 안에서 추가 분리: 에디터 창을 **최소화**한 채 플레이(최소화 창은 present 를 건너뛰어 SURFACE_LOST 스팸이 멈춤) vs
   가려진 채 플레이. 차이가 있으면 스왑체인 재생성 스핀이 원인.
3. 보고: 레인별 더블링 표 + 에디터 프로세스 CPU%(5초 샘플 3회) + Output 독 라인 수.
4. **F1~F6 의 합격 판정은 (b) 단독 실행 레인**으로 한다. F5 레인은 LiveGate 전용으로 남긴다. §3 의 2 항을 이렇게 읽어라.

### F8 — 정지(freeze)는 더블링 지표가 못 본다. 따로 재라 (HIGH, 9/5 Codex 재검산으로 추가)

Codex 재검산이 맞다. 정본 재집계 = **유효 588 / 더블링 360(61.2%)**. §0 컴포넌트 표의 "창 수"는 전투 창 1,086개
전체에서 센 값이라 정본 더블링 창 360개와 **모집단이 다르다**(관제탑 1차 파스 284/406 은 `00.playfield_frame_total n` 을
SpikeWindow 줄에서만 읽은 오류. 정본 n 은 `[BattlePerf-Samples]` 줄에서 읽는다).

더 중요한 것: 정본 더블링 지표는 **큰 정지를 구조적으로 못 본다.**
- 필터: 6.8초 정지 창 w110 은 n=64, 승리연출 1.19초 창 w138 은 n=60, lingpet 595ms 창 w583 은 n=93 → 전부 n<100 으로
  모집단에서 제외된다. 정지가 클수록 창의 프레임 수가 줄어 필터에서 빠진다.
- 포화: `process.shell.delta max` 가 w111 111.6 / w445 113.7 / w583 109.3ms 로 ≈111ms 에서 멈춘다. 엔진 process delta 는
  `max_physics_steps_per_frame`(기본 8, project.godot 미지정) × 틱 13.89ms = **111.1ms** 로 클램프된다. w110 의 6,833ms
  액티브 틱에도 delta max=23ms.

요구:
1. F1/F2/F4 의 합격은 §1 의 **컴포넌트 max 씰**로 판정한다(더블링%로 대체 금지). 더블링% 개선은 F3/F5/F6 의 지표다.
2. 정지 지표를 회신 표에 추가하라: 전투 중 `[BattlePerf-Samples]` 창에서 (a) `00.playfield_frame_total n < 100` 인 창 수와
   그 창의 `[BattlePerf-Boundary] proc=` 최댓값, (b) 임의 컴포넌트 `max ≥ 250ms` 건수와 라벨. 전·후로.
3. 정본 문서(`frame_budget_72fps_optimization_design.md`)의 측정 방법 절에 "더블링 지표의 정지 블라인드 스팟" 주석을
   한 단락으로 추가하라(지표 정의는 바꾸지 않는다. 보완 지표 추가만).

**frame-ring 반쪽 랜딩**: 테스트만 있고 로거 연결부가 빠져 있었다는 확인은 GRT-031(표시가 없는 브리지) 사례다. 복구 시
"연결부 부재 → 덤프 0건" 을 RED 로 잡는 씰을 같이 넣어라.

## 2. 하지 말 것

- 시각 변경 금지. 하이라이트·연출·HUD 를 끄거나 줄이는 것은 수정이 아니다.
- 정본 지표·필터·게이트 정의를 바꾸지 마라. 더블링 임계 27.776ms, n ≥ 100, S1~4 <15% 그대로.
- 배치 E 수정1 코드(`battle_loading_frame_pacing_controller`, 일괄 수확, 선요청)와 L 게이트 코드를 건드리지 마라. 로딩 132초는
  별건 역검증(제거→유지 교차 반복)으로 간다.
- 프레젠테이션 난수는 게임플레이 RNG 를 전진시키지 않는다. `queue_redraw` 직접 호출 금지, `request_battle_redraw()`.
- 분리된 FX/오디오 호스트는 점수·서브·리셋·취소 정리 필수. 루프 오디오는 `gameplay_loop_audio_cleanup.gd` 등록.
- 사용자 게임·에디터 종료 금지. 헤드리스 `--import` 금지(에디터 열림). 표준 래퍼는 `-AllowDuringPlay`·BelowNormal·고유 로그.

## 3. 게이트와 회신

1. 항목별 오너 스모크(정·역 레그) + `run_warning_scan.ps1 -Paths` + `run_headless_load_check.ps1` + `git diff --check`.
   F3·F5 는 760x750 실창 픽셀 캡처 전후 동일.
2. **실플레이 판정**: 새 프로세스, smasher, 같은 로드아웃, `battle_perf_log.flag`+`battle_perf_samples.flag` 만 켜고
   (`live_gate.flag`·`victory_highlight_*` 트레이스 플래그는 **끈다** — 프레임당 로깅이 관찰 대상에 얹힌다), companion Godot 0,
   스테이지 1~4 각 2분. 회신에 정본 더블링 표(스테이지별 유효 창·더블링%)를 전·후로 나란히 싣는다.
   합격 = 스테이지 1~4 각 <15%. 5~7 은 확장 적용 수치로 보고만.
3. 컴포넌트 표(§0 형식)를 전·후로 다시 채워라. 사라진 항목은 0 으로, 남은 항목은 최악값으로.
4. 확정/유예/차단/미검증을 구분해 쓴다. 게이트 최종 라인은 래퍼 exit 와 함께 인용.

## 4. 트리 위생

- 격리 워크트리는 **sparse** 로 만들고(`git worktree add --no-checkout` → `sparse-checkout set` 필요 경로), `GIT_LFS_SKIP_SMUDGE=1`.
  풀 체크아웃 1개 = 10GB 이상이라 금지(9/4~5 디스크 소진 사고).
- `.godot` 캐시를 형제 트리에서 복사하지 마라. `git worktree lock` 금지. 후보는 반송이어도 브랜치에 **커밋**한다.
- 착지는 관제탑이 블롭 단위로 한다. 후보 브랜치에서 본 트리로 직접 병합·푸시 금지.
- **게이트용 풀 트리 1개 허용(9/5 추가)**: sparse 후보에서는 경고 스캔·헤드리스 로드·스모크가 미포함 의존 파일과 LFS 포인터
  때문에 RED 가 난다. 편집은 sparse 후보에서 하고, 게이트는 **풀 체크아웃 워크트리 1개**(`D:\codex_tmp\bosspong_f_gate_<tip>`,
  LFS smudge 허용, 해당 후보 커밋을 체크아웃)에서 돈다. 9/4 정리로 D: 165GB 가 비어 있다. 이 트리는 착지 후 즉시 삭제하고
  회신에 트리 경로·크기를 적는다. 형제 트리의 `.godot` 캐시 복사는 여전히 금지(임포트는 그 트리에서 새로).
