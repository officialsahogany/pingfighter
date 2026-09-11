# 배치 6 불씨 전광판 후보 — 2026-09-11

기능 합산 **`Smoke summary: PASS=9 FAIL=0 TOTAL=9`**, 래퍼 실제 **exit 0**.
본 트리 편집·통합·푸시 없음. 착지는 관제탑 소유.

- 재사용 트리: `D:/claude_tmp/bosspong_v2_gate_45e53995`
- 후보 브랜치: `claude/ember-scoreboard-flames-20260911`
- 시작 시 본 트리 최신 HEAD / 후보 기준선: `6625b3ada45dbb4c1fa2490a4f38df67f0f88d2d`
- 마감 읽기 확인 때 본 트리는 별도 작업으로 `04bbb3439ec8745f3c11e1de5789f579d9602545`까지 진행됨. 후보는 검증한 시작 기준선을 유지함.
- 기존 트리의 추적·미추적 변경 0 확인 후 지정 브랜치를 생성함. 모든 편집은 이 트리 안에서 수행함.

## 구현 소유 및 표시

실제 연결은 `match_score_event_controller.handle_score_event` →
`ember.accept_score` → `scoreboard_state.start/sync_score_rules` →
기존 overlay → 기존 score panel → 새 `scoreboard_overlay_ember_panel_renderer`.

상태는 득점 경계에서 이벤트를 복사한다. round 종류와 득점 반대편을 검사하고
start/reset에서 비운다. 별도 projection 유효성 조회로 불씨 모드에 projection이
없는 경우도 숫자 폴백을 유지한다. overlay가 재사용 Dictionary를
`draw_context.ember_panel`로 전달하며 score panel의 기존 12인자 API는 유지한다.

한 줄 최대 6개, 7개는 4+3, 12개는 6+6이다. 마지막 잃는 자리는 창이 끝날 때까지
비워 두며 재정렬하지 않는다. 0.50–0.70초 흔들림, 0.70–1.00초 발을 고정한
상향 신장/축소/소멸, 1.45초까지 연기 3장, 1.50초까지 불티 4점을 사용한다.
1.50초 이후 FX는 0이고 보통 창에 최소 0.25초 정착 시간이 남는다.
최종 0개는 숫자 없이 빈 판이다. 기존 조각/편색/감광/LOD를 재사용하며 신규
비트맵·음원·게임플레이 규칙·상단 줄·승리 무혼 변환 변경은 없다.

## 정방향·역방향 게이트

| 검사 | 실제 결과 | 종료 |
|---|---|---|
| `ember_scoreboard_flame_panel_smoke` | `ok checks=315 failures=0` | 0 |
| `ember_scoreboard_currency_smoke` | `ok checks=160` | 0 |
| `scoreboard_overlay_renderer_budget_smoke` | `ok` | 0 |
| `feedback14_j1_scoreboard_deduction_presentation_smoke` | `PASS=105 FAIL=0 TOTAL=105`, `ok` | 0 |
| `feedback24_e_ember_victory_smoke` | `PASS=44 FAIL=0`, `ok` | 0 |
| `scoreboard_result_focus_side_smoke` | `ok` | 0 |
| `scoreboard_state_timing_smoke` | `ok` | 0 |
| `ember_round_presentation_smoke` | `173 checks`, `ok` | 0 |
| `ember_top_mini_row_smoke` | `ok checks=930` | 0 |
| 위 9종 최종 단일 실행 | `PASS=9 FAIL=0 TOTAL=9`, `All Godot smoke tests passed.` | 0 |
| 시계를 0.85초로 고정한 임시 역패치 | `FAILED checks=373 failures=10`; a 조기 FX / b 정착 개수·FX 단언 RED | **1 (의도된 RED)** |
| 불씨 분기를 차단한 임시 역패치 | `FAILED checks=200 failures=23`; a 숫자 억제/불씨 개수 단언 RED | **1 (의도된 RED)** |
| 접촉 `.gd` 8개 warning scan | `checked 8/8`, `Godot warning scan passed with no GDScript warnings.` | 0 |
| headless load | `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.` | 0 |
| `git diff --check` | 진단 없음 | 0 |
| 하네스 | `agent harness verification: ok` | 0 |

두 역패치는 apply_patch로 원복하고 최종 9종 실행에서 재확인했다.
신규 `.gd` 4개는 `.uid`를 동반한다. 엔진의 `ResourceUID.create_id/id_to_text`로
발급했고 headless `--import`는 실행하지 않았다. 에디터/사용자 게임은 종료하지 않았다.
CI/pre-push는 새 씰을 같은 위치에 추가한 **477/477 순서 일치**이다. nightly 전체는 미실행.
하네스 최초 실패는 재사용 트리에 없는 무시 대상 skill mirror였고 공식 생성기로
64파일을 재생성한 뒤 GREEN이다. canonical skill 변경은 없다.

## 선재 실패와 씰 보수

- `scoreboard_hwangyeokjeon_scroll_smoke`는 구현 전 기준선에서 **exit 1**,
  `PASS=0 FAIL=1 TOTAL=1`. 이름 3건, 고해상도 붓글씨 프리웜 1건, 캐릭터 초상
  프리웜 5건의 **9단언** 실패다. 지시문에 적힌 8건과 달라 현재 관측을 기록한다.
  이 배치에서는 해당 런타임/씰을 변경하지 않았다.
- J1은 후보 최초 실행과 원본 runtime 3파일을 복원한 기준선 대조에서 동일하게
  **`PASS=99 FAIL=6 TOTAL=105`, exit 1** 및 `FooterRendererProxy Expected 7 argument(s)`.
  테스트 자체의 6:4 미승리 픽스처를 같은 마진의 7:5 승리로 바꾸고 푸터 프록시에
  이미 존재하던 8번째 `ember_mode`를 전달했다. 테스트 단언은 삭제하지 않았다.
- focused inventory의 기준선 검사에는 `serin_click_runtime_smoke.gd [restored_smoke]`
  stale allowlist 1건이 있어 exit 1이다. 새 씰의 파일/목록 누락과 별개이며,
  무관 allowlist 변경 없이 관제탑에 남긴다.

## draw 수 및 네 가지 픽셀 판정

| 경우 | 정지 | 증발 최고 | 정착 | 예산 |
|---|---:|---:|---:|---:|
| 보스 실점 7:3→7:2 | 10 | 18 | 9 | 정지 ≤19, 연출 ≤31 |
| 플레이어 실점 7:3→6:3 | 10 | 18 | 9 | 동일 |
| 최대 12:7→12:6 | 19 | 27 | 18 | 동일 |

위 값은 불씨 본체/FX 쿼드의 실제 레코더 호출 수이며, 기존 종이·산수·인장 draw는 제외한다.

| 판정 | 760×750 | 2020×1246 |
|---|---:|---:|
| 판 밖 불꽃/FX 픽셀 (alpha >4/255) | 0 | 0 |
| 증발 본체 높이 t=.35→.85 | **58→74px (1.276×)** | **95→124px (1.305×)** |
| 본체 윗끝 y 이동 | 352→335px | 585→556px |
| 최대 배치와 득 인장 겹침 (3 게임단위 여유 포함) | 0px | 0px |
| 7점제 기준선↔후보 RGBA 차이 | **0px** | **0px** |

쿼드 신장은 같은 시점에 정확히 1.30배다. 본체 픽셀은 연기/헤일로 없는 투명
Vulkan 렌더를 별도로 받아 각 본체 peak alpha의 4% 등고선을 비교했다.
판/인장 판정은 실제 투명 렌더, 필드 좌표는 생산 `BattleViewLayout` 변환을 사용했다.
native framebuffer 크기 및 `Window.CONTENT_SCALE_MODE_DISABLED`를 검사했다.
축소 프리뷰를 픽셀 게이트로 쓰지 않았다.

## 캡처 8종 (각 해상도) 및 GIF

원본 렌더와 모든 perf leg는 무시 대상 `.godot/ember_batch6`에 보존한다.
아래는 본체 측정을 추가한 최종 캡처군이며 각 실행 44 PNG다.

| 장면 | 760×750 | 2020×1246 |
|---|---|---|
| 보스 실점 t=.35 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/boss_loss_0.35.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/boss_loss_0.35.png) |
| 보스 실점 t=.60 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/boss_loss_0.60.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/boss_loss_0.60.png) |
| 보스 실점 t=.85 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/boss_loss_0.85.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/boss_loss_0.85.png) |
| 정착 t=1.60 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/boss_loss_1.60.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/boss_loss_1.60.png) |
| 플레이어 실점 t=.85 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/player_loss_0.85.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/player_loss_0.85.png) |
| 최대 12:7 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/maximum_12_7.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/maximum_12_7.png) |
| 최종 보스 빈 판 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/final_empty_boss.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/final_empty_boss.png) |
| 7점제 대조 | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/legacy_candidate.png) | [PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/legacy_candidate.png) |

[760×750 30프레임 GIF](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133606613/evaporation_30_frames.gif),
[2020×1246 GIF](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_48808_20260911133638098/evaporation_30_frames.gif).
전체 전광판 캡처는 실제 overlay를 호출하는 고정 입력 캔버스다. 전체 전투/판정 경로는 다음 프로브로 별도 관측했다.

## 실제 MainScene 실점 프로브

`battle_scene_match_event_driver`로 보스 실점 1회를 주입하고 이후 상태/타이머는
실제 MainScene의 process/physics 소유자에게 맡겼다. 초기 서브는 실제 round owner의
`begin_serve`를 사용했고 사용자 save 대신 래퍼의 고유 APPDATA를 썼다.

`EMBER_PANEL_LIVE_PROBE_OK active_frames=131 waiting_overlap_frames=0`,
`stutter_f_battle_perf_probe: ok`, 래퍼 **exit 0**.
2.397초 관측 동안 `active=true && waiting=true`는 **0프레임**이다.
다만 이 재사용 진입 픽스처는 durable combat base를 구성하지 않으며 scoreboard timer가
1.75초에서 체크포인트 홀드에 걸렸다. **서브 재개 완료 증거가 아니며**, 이 저장
픽스처의 한계와 기존 종료 ObjectDB 누수 경고를 보존한다. 상단 줄/저장 런타임은 고치지 않았다.

[전투 실창 PNG](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_57460_20260911133206101/live_boss_loss.png),
[프레임별 JSON](../godot/.godot/ember_batch6/stutter_f_probe_ember_panel_57460_20260911133206101/battle.json).

## 프레임 비용 및 실행 환경

`scoreboard.overlay.score_panel`을 실제 Vulkan overlay에서 계측했다. 한 프로세스에서
기준선(A)→후보(B)→후보(B)→기준선(A), 각 leg 121 draw 중 첫 1개 제외한 120개를
모두 보존한다. 최초 41장 캡처군과 본체 측정 추가 44장 캡처군을 모두 포함했고
수치가 좋은 leg를 선택하지 않았다. 해상도별 A 480표본/B 480표본이다.

| framebuffer | 숫자 기준선 평균 | 불씨 후보 평균 | 증가 |
|---|---:|---:|---:|
| 760×750 | 0.291704ms | 0.334598ms | +0.042894ms |
| 2020×1246 | 0.293094ms | 0.341621ms | +0.048527ms |

모든 leg 평균·콜드 제외값·픽셀 측정은 [metrics JSON](qa_evidence/ember_scoreboard_flame_panel_20260911/pixel_metrics.json),
개별 draw 표본은 각 캡처 폴더의 `receipt.json`에 있다. GPU는 RTX 5070, Vulkan
Forward Mobile, 검증 창은 BelowNormal이었다. 별도 성능 작업의 플래그를 기다린 뒤
빈 레인을 CreateNew로 확보했고 자기 토큰을 사용해 순차 실행했다. 작업 소유 Godot
종료 확인 뒤 자기 플래그만 해제했다. 본 트리 에디터는 열려 있었다. 이 수치는
전광판 CPU draw 구간의 설명용 비교이며 전체 프레임/GPU/무경합 성능 인증은 아니다.

## 재현 및 착지 참고

1. 위 기준선과 이 후보를 사용한다. `.godot` 캐시는 커밋하지 않는다.
2. `py -3 godot/tools/prepare_ember_scoreboard_flame_panel_qa.py`는 기준선 스크립트와
   바뀐 383경로의 `.import` 중 190개를 조사해 source 및 import 내용이 맞는 파생 파일만
   본 트리에서 robocopy한다. 최초 94파일 시딩, 후속 sidecar 점검 1파일 추가.
   최종 조회는 copied=1/reused=405/skipped=1이며, 제외 1개는 본 트리와 달라진
   `character_select_plum_petal.svg.import`다. 모든 실제 Godot 게이트는 통과했다.
3. `godot/tools/run_ember_scoreboard_flame_panel_qa.ps1 -Resolution 760x750`와
   `-Resolution 2020x1246`, `-LiveProbe`로 실창 실행한다. 래퍼는 레인·고유 로그·
   독립 APPDATA·BelowNormal·finally 복원을 사용한다.
4. `py -3 godot/tools/analyze_ember_scoreboard_flame_panel_qa.py`로 네 축 픽셀 검사와 GIF를 재생성한다.
5. 아키텍처/소유권/설계 문서는 이 트리 원문에만 수정했다. 본 트리 WIP와의 착지는 관제탑이 처리한다.

접촉 범위: HUD runtime 4파일, 신규 씰·기존 J1 씰, 신규 QA/분석/시딩 도구,
새 GDScript UID 4개, CI/pre-push 목록, 소유 문서 3개 및 이 보고서/측정 JSON.
