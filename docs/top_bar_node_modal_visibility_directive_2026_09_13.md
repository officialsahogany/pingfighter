# F1 — 상단 띠(불씨판 + 금화·무혼)가 탑 NPC 노드(NODE_MODAL)에서 제품 조건에 실제로 보이게 (Codex 지시문, 2026-09-13)

기준선: 본 트리 `63845dfd3` 이후 최신 HEAD. **격리 워크트리·격리 브랜치에서 작업하고
커밋해 SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**

## 사용자 요구 (2026-09-13)

> 전투 노드 상단에 정보 hud가 일관성있게 다른 npc 노드에서도 계속 유지가 되는지 조사해줘 → (조사 결과 미유지) → f1지시문발행

즉 전투 노드에서 보이는 상단 띠(c07 크롬 + 불씨 판 + 금화·무혼 명판 + 지도 M·정보창 TAB 힌트)가
모닥불·상점·수호의 샘터·수련장·타락승 등 **NPC 노드 모달에서도 제품 기본 조건에서 실제 픽셀로 남아야 한다.**
이 지시문의 산출물은 "가시성"이다. 프레임 비용 봉인(F2~F5)은
`docs/top_bar_frame_cost_seal_codex_handoff.md` 에 그대로 남는다(같은 세션이 이어서 해도 된다).

## ★현행 구조 (관제탑 실측 2026-09-13 — 재조사 금지)

### 증상

1080p Vulkan, 생산 flow·모달·필러 드로우를 그대로 태운 프로브(모닥불/상점/샘터):

| 조건 | 모달 위 띠 픽셀(band 64px, HUD on−off) | 모달을 뺀 같은 프레임 |
| --- | ---: | ---: |
| `PILLAR_HUD_RETAINED_ENABLE` 미설정 (= 제품 기본) | **0 / 0 / 0** | 115,317 / 120,787 / 122,880 |
| `=1` **그리고 필러 호스트 없음**(현 비주얼 QA 픽스처와 같은 조건) | 58,500 / 56,485 / 58,316 | 동일 |

띠는 그려지지만(즉시 드로우 6콜) 풀스크린 모달이 뒤에서 덮는다.

### 순서 (원인)

| 단계 | 파일:라인 | 내용 |
| --- | --- | --- |
| 1 | `godot/scripts/core/battle_scene_drawer.gd:85` `_draw_pillar_scene` | 필러 단계. `stage1_pillar_hud_scene_drawer.gd:191-193` `prepare_top_bar_currency` → `top_mini_scoreboard_drawer.draw` → `scoreboard_renderer.draw_top_mini` |
| 2 | `godot/scripts/hud/scoreboard_renderer.gd:106-108` | `if not RetainedHud.is_enabled(): top_mini_renderer.draw(...)` **즉시 드로우** (제품 기본) |
| 3 | `godot/scripts/core/battle_scene_drawer.gd:118` `_draw_tower_ascent_fullscreen_map` | `TowerAscentScreenSpaceSurfacePolicy.FLOW_PHASES` = MAP_OVERLAY·MAP_TRANSITION·NODE_MODAL 이면 `flow_owner.draw_fullscreen_surface` → `tower_ascent_flow_renderer.gd:736-760 draw_fullscreen_node_modal` 이 **뷰포트 전체**(`resolve_fullscreen_rect`)에 배경 비트맵(`tower_node_backdrop_renderer.gd:41-77`, cover fit)을 그린다 |
| 4 | `battle_scene_drawer.gd:103` `_draw_top_bar_currency_tooltip` | 툴팁 판도 3 보다 먼저라 NODE_MODAL 에선 같이 덮인다 |

`stage1_pillar_hud_scene_drawer.gd:607-611` 주석("The parent draws the modal after the pillar. Its retained child …
remains above the modal")은 리테인드 자식 노드가 부모 `_draw` 뒤에 렌더되는 z-순서에 기댄 설계다.
그 전제는 두 번 깨졌다:

- `dae7703ee`(D1 rev5, 9/12 11:39) 가 리테인드를 옵트인(기본 OFF)으로 돌렸다. NODE_MODAL 상시 표시
  `5e1c5399b`(9/12 07:11, 기준 `f1b8c9a65` = 리테인드 상시)는 그보다 먼저다.
- **`=1` 이어도 실장면에선 안 남는다.** `pillar_hud_retained_host.gd:105 set_frame_immediate(policy.needs_inline)` →
  `pillar_hud_retained_policy.gd:27 _modal.should_block_mobile_controls` → `battle_scene_modal_gate_controller.gd:224
  is_tower_ascent_flow_active`(탑 flow 활성이면 true) → `frame_immediate` → `scoreboard_renderer.gd:115-117` 즉시 경로.
  현 비주얼 QA(`tools/ember_top_bar_node_modal_visual_qa.gd`)와 관제탑 `=1` 프로브는 캔버스에 필러 호스트를
  붙이지 않아(`begin_scene_frame` 없음) 이 인라인 게이트를 타지 않은 **공허 GREEN** 이다.

씰 `tests/ember_top_bar_node_modal_smoke.gd:81-82` 는 `OS.set_environment("PILLAR_HUD_RETAINED_ENABLE","1")` 로
켜고 돌며 호스트 `visible` 만 본다 — 모달 위 픽셀은 한 번도 재지 않았다.

### 이미 맞는 것 (건드리지 말 것)

- 런 투영 `ember_run_hud_projection.gd`(NODE_MODAL 에서 런 불씨 current/max, 보스 창 공백 -1), 정화 4→6 재발행,
  760×750·명판 충돌 시 inside 통화 경로, 보상/퍽 선택 숨김(`_should_show_top_mini_scoreboard`).
- 힌트·툴팁 히트 사각은 "마지막 draw_top_mini 가 발행"한다(`ember_top_bar_currency_tooltip.gd:6`,
  `scoreboard_top_mini_renderer.gd:78-86`). 지금도 NODE_MODAL 에서 (덮인 채) 발행되고 있으므로 입력 라우터
  동작은 이 작업으로 바뀌지 않는다.

## 작업

### F1-1. NODE_MODAL 전용 **후행 띠 패스** (순서로 보장, z-순서 우연에 기대지 않는다)

- 소유자: `battle_scene_drawer.draw`. `_draw_tower_ascent_fullscreen_map`(118) **뒤**, `_draw_tower_ascent_fullscreen_fade`(122)
  **앞**에 `_draw_top_bar_over_screen_space_surface(canvas, registry, view_size, layout)` 를 추가한다.
  조건 = 탑 flow 활성 **and** `get_phase_name() == "NODE_MODAL"`. 모달 페이드 진행도와 무관하게 항상 그린다
  (전환 페이드는 122 가 그 위에 덮으므로 자연스럽다). MAP_OVERLAY·MAP_TRANSITION 은 **그리지 않는다**
  (지도 위 띠 여부는 사용자 결정 대기 — 이 지시문 범위 밖).
- 내용: 필러 단계와 **같은 프로듀서**를 한 번 더 부른다 — `stage1_pillar_hud_scene_drawer.prepare_top_bar_currency` →
  `top_mini_scoreboard_drawer.draw` → (inside 통화면) `_draw_gold_hud` 와 동일 컨텍스트. 지오메트리 복제 금지,
  `pillar_scene_drawer` 를 `_get_stage_instance(registry, current_stage, "pillar_scene_drawer", ...)` 로 얻어
  기존 `draw_post_playfield_hud` 와 같은 방식으로 컨텍스트를 만든다(`_draw_post_playfield_pillar_hud` 919-940 참조).
  이 패스는 **항상 즉시 드로우**(리테인드 호스트 경유 금지: 호스트가 켜져 있어도 `frame_immediate` 라 어차피 즉시이고,
  꺼져 있으면 자식 노드가 모달 위로 떠서 페이드(122)·후속 오버레이 순서를 깨뜨린다). 필요하면 `stakes["_force_immediate"]`
  같은 새 키가 아니라 `scoreboard_renderer` 에 `draw_top_mini_immediate(...)` 공개 진입점을 추가해 `_draw_top_mini_body` 의
  즉시 분기(115-117)를 재사용하라.
- **이중 드로우 금지**: NODE_MODAL 프레임에서 필러 단계(85)의 띠 드로우는 덮이는 낭비다. `stage1_pillar_hud_scene_drawer.draw`
  (191-193)에서 NODE_MODAL 이면 `top_mini_scoreboard_drawer.draw` 와 `prepare_top_bar_currency` 를 건너뛰고, 후행 패스에서만
  1회 그린다. 프레임당 `stage1.pillar.top_mini_scoreboard` 샘플이 NODE_MODAL 에서 정확히 1개여야 한다(라벨은 후행 패스에서
  같은 이름으로 찍거나 `draw.scene.top_bar_over_surface` 로 분리하되 perf 분석기 계약을 깨지 말 것).
- 툴팁 판: `_draw_top_bar_currency_tooltip`(103) 도 NODE_MODAL 에선 덮인다. 후행 패스 직후에 한 번 더 부르되
  103 의 호출은 NODE_MODAL 프레임에서 건너뛴다(영수증 `_top_bar_tooltip_receipt` 는 후행 패스의 draw_top_mini 가
  새로 남기므로 순서상 자연스럽다). `last_top_bar_tooltip_draw_count` 로 1회를 씰.
- 힌트 호버/프레스·툴팁 종류 판정은 후행 패스의 draw_top_mini 가 같은 프레임에 다시 하므로 추가 코드 없음.
  단 `pillar_hud_retained_policy.needs_inline` 의 툴팁 인라인 조항(37-39)은 그대로 둔다.

### F1-2. 씰 (제품 조건 = 환경변수 미설정이 **기본 레그**)

새 스모크 `tests/ember_top_bar_node_modal_over_surface_smoke.gd` (+ CI/pre-push focused 목록 락스텝):

- 픽스처: `tests/support/ember_scoreboard_currency_fixture.gd` + 생산 `tower_ascent_flow_owner`(NODE_MODAL, `_open_node_modal`,
  페이드 1.0) + **실제 `battle_scene_drawer.draw` 호출**(ScreenCanvas 가 `draw` 전체를 부르거나, 최소한 85→118→후행 패스 순서를
  드로우 카운트로 증명). 캔버스에는 `pillar_hud_retained_host` 를 실제로 붙이고 `begin_scene_frame` 을 불러 인라인 게이트가
  살아 있게 한다.
- 정방향(헤드리스, 픽셀 없이): (a) 후행 패스의 `last_top_bar_draw_count > 0`, (b) 프레임당 띠 드로우 1회(필러 단계 0회),
  (c) 툴팁 영수증 1회, (d) 세 레그 — env 미설정 / `=1` + `frame_immediate` / `=1` + 호스트 없음 — 모두 (a)(b) 동일.
- 역방향: 후행 패스 호출을 픽스처 토글로 빼면 (a) 가 0 → RED 라인 출력. 필러 단계 스킵을 되돌리면 (b) 가 2 → RED.
- 픽셀(윈도우 Vulkan): `tools/ember_top_bar_node_modal_visual_qa.gd` 를 고쳐 `TopMiniScoreboardRetainedHost` 를 전제하지 말고
  **`battle_scene_drawer.draw` 그대로** 태운다. 4해상도 × 5노드에서 (HUD on − off) band 픽셀 > 1,500(기존 분석기
  `analyze_ember_top_bar_node_modal_qa.py` 임계 유지) 을 env 미설정으로 통과. 관제탑 프로브 값(58k±)과 같은 자리·같은 수준이어야 한다.
  증거는 `docs/qa_evidence/ember_top_bar_node_modal_20260913/` 에 새로 남기고 9/12 폴더는 손대지 않는다.
- 기존 `tests/ember_top_bar_node_modal_smoke.gd`: `set_environment("PILLAR_HUD_RETAINED_ENABLE","1")` 강제는 **리테인드 호스트
  계약(정화 1회 재발행 등)을 재는 레그로만** 남기고, "NODE_MODAL 에서 보인다"는 주장은 새 스모크로 옮긴다. 파일 상단 주석에 그 분업을 적을 것.
- 표준 게이트: `./tools/run_headless_load_check.ps1`, `./tools/run_warning_scan.ps1 -Paths <touched>`, `git diff --check`,
  실창 캡처. 모두 `-AllowDuringPlay` 래퍼로.

### F1-3. 문서

- `docs/godot_module_ownership_ledger.md`: `battle_scene_drawer` 에 "NODE_MODAL 후행 띠 패스" 소유 추가, `stage1_pillar_hud_scene_drawer`
  607-611 주석을 순서 기반 설명으로 교체.
- `docs/top_bar_frame_cost_seal_codex_handoff.md` 상단에 이 지시문 링크 한 줄(F1 가시성은 여기서, F2~F5 는 그대로).
- GRT 신규 등재는 하지 않는다(관제탑이 착지 후 판단).

## 범위 밖 (하지 말 것 — 사용자 결정 대기)

- ROUTE_AIM: 매치 종료 reset 으로 `ember_mode=false`·투영 없음 → 레거시 "0|0" 미니판 + 금화 HUD 폴백 위치가 뜬다(실측).
  비전투 탑 페이즈 전반에 런 투영을 줄지는 별건.
- 띠와 모달 제목/상점 헤더 겹침(gap −2~−11px, 제목 가림 최대 291px, 상점 재화 중복 표기 —
  `docs/qa_evidence/ember_top_bar_node_modal_20260912/pixel_metrics.json`): 레이아웃 결정 별건.
- MAP_OVERLAY·MAP_TRANSITION 위 띠 표시 여부.
- 상단 미니판 리테인드를 D1 옵트인에서 분리하는 성능 작업(비용 핸드오프 F1)과 F2~F5.

## 보고

후행 패스 위치(라인)·이중 드로우 0 증명(NODE_MODAL 프레임 샘플 수)·세 레그 GREEN 라인·역방향 RED 라인 2개·
4해상도 캡처 band 픽셀 표·툴팁 1회 라인·브랜치 tip SHA.
