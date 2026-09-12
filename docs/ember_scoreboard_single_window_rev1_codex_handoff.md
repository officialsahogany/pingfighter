# 지시문 7-A rev1 — 가운데 창 1개는 **최종 승리 무혼 변환 연출 중에만**, 평소 라운드 종료는 좌우 창 2개 (Codex)

발행: 관제탑(Claude, 상단 띠 담당) 2026-09-12. 대상 = 7-A `docs/ember_scoreboard_single_window_codex_handoff.md` 후보(브랜치 `codex/ember-scroll-single-window-20260912`,
보고 `docs/ember_scoreboard_single_window_report.md`). **착지 전 rev.** 7-A 소유 세션이 이어서 수행한다. 이 문서는 사용자 결정을 전달하는 것이며 7-A 의 다른 계약은 바꾸지 않는다.

## 사용자 결정 (2026-09-12, 실플레이 확인)

> 점수판 박스 1개로 변경되는 게 **승리 후 적의 불씨가 무혼으로 변환하는 연출일 때만** 박스 1개로 바뀌어야 하고, **평소에는 이전처럼 박스 2개**로 나뉜 점수판을 써야 한다.

즉 7-A 원 요청("두루마리 판을 가운데 1개로")은 **변환 연출 전용 크롬**이었다. 평소 라운드 종료 두루마리(제 N합 종료, 불씨 나열, 7점제 붓숫자, 감산 연출, 득/승 인장)는 **v1 좌우 2창 그대로**.

## 현재 상태 (관제탑 실측)

- 7-A 결과물이 **본 트리 워킹에 미커밋으로 얹혀 있다**: `scoreboard_overlay_frame_renderer.gd`(`SCROLL_TEXTURE_PATH` → `_v2.png`, `get_score_window_rect`),
  `scoreboard_overlay_score_panel_renderer.gd`, `scoreboard_overlay_ember_panel_renderer.gd` 가 ` M`, `round_result_hwangyeokjeon_scroll_imagegen_v2.png` 가 `??`.
  HEAD 의 프레임 렌더러는 v1 이다. 실행 중인 게임이 워킹을 읽어 사용자가 평소 라운드에서도 1창을 봤다.
- 변환 연출 게이트는 이미 있다: `scoreboard_overlay_renderer.gd:127` `hud_state.is_ember_victory_transform_active()` — 이 동안 판 드로어를 건너뛰고 `EmberVictoryFxHost` 가 화면 공간에 그린다.

## 개정 규칙

1. **텍스처 선택을 모드로 가른다.** `is_ember_victory_transform_active()` 가 true 인 프레임만 v2(가운데 1창) 두루마리, 그 외 전부 v1(좌우 2창).
   두 텍스처 모두 부트 워밍 플랜에 프리웜(v2 추가로 스텝 +1 은 허용 — 7-A 보고의 "스텝 수 무변경" 조건은 이 rev 로 해제, 대신 스텝 수 씰을 갱신).
2. **판 rect 도 모드로 가른다.** 평소 = v1 좌우 반쪽 rect(`_get_score_field_rect` 원 비율: 좌 x 0.165 / 우 x 0.532, 폭 0.303, y 0.305, 높이 0.420). 변환 중 = `get_score_window_rect`(1창).
   불씨 나열·붓숫자·감산 연출·인장·중앙 구분선·판 분위기(`_draw_panel_atmosphere` ×2, `_draw_center_divider`)는 **평소 경로에서 v1 과 픽셀 동일**해야 한다.
3. 변환 연출 중 1창 크롬 위에 그리는 것은 7-B(`ember_victory_fx_host`) 소유 — 이 rev 는 크롬·판 rect 선택만.
4. 전환 프레임: 변환이 시작되는 프레임에 텍스처가 v1→v2 로 바뀐다. 컷이 튀면 7-B 의 시작 포락(페이드)에 맞춰 v1 알파 아웃 → v2 알파 인을 **같은 창 크기 안에서** 0.15초. 튀지 않으면 컷 그대로.

## 씰

- 평소 라운드 종료 캡처가 **v1 기준(7-A 이전 HEAD) 과 픽셀 동일** — 두루마리 영역 전체 비교(불씨 나열 5:2·7:3, 7점제 붓숫자, 감산 연출 3단계, 득 인장).
- 변환 연출 중 캡처에 1창 크롬(`x 0.25~0.75, y 0.30~0.68`) 이 보이고 좌우 2창 먹선이 없다.
- 프리웜: 두 텍스처 모두 부트에서 로드, 드로우 경로 동기 로드 0(GRT-003). 스텝 수 씰 갱신.
- 역방향: 모드 분기를 상수 true 로 고정하면 평소 캡처가 v1 과 달라져 RED.
- 기존 `ember_scoreboard_flame_panel_smoke` 의 반쪽 rect containment 는 평소 경로에서 그대로 통과해야 한다.

## 워킹 정리

7-A 세션은 착지 전에 **본 트리 워킹에 얹힌 미커밋 3파일 + v2 PNG** 를 자기 격리 트리 결과로 되돌리거나(관제탑 착지 절차), 최소한 rev1 반영본으로 갈아 둔다.
사용자 게임이 워킹을 읽으므로 **평소 1창 상태가 워킹에 남아 있으면 안 된다.** 본 트리 워킹 편집 권한은 7-A 소유 세션(착지 담당)에 있다 — 이 문서 발행 세션은 그 파일을 건드리지 않았다.

## 보고

변경 파일별 이유, 평소/변환 캡처 각 2해상도, 픽셀 동일 씰 라인, 프리웜 스텝 전/후, 브랜치 tip SHA.
