# 지시문 피드백18 BB 수정판 — 상점 즉시판매 후보 결함 수리 (후보 1dcb4e09b 반송)

발행: 2026-09-01 관제탑. 대상 후보: `codex/fb18-shop-ux-bb-20260901` tip `1dcb4e09b`
(기준선 be4480204). **본 트리 착지는 보류**했다 — 아래 3건을 후보 브랜치에서
수리해 새 tip 으로 재제출하라. 본 트리 편집·통합·푸시 금지.

## 작업 위치 (새 세션도 여기서 이어서)

- 워크트리: `D:\codex_tmp\bosspong_feedback18_shopux_bb_be448` (존재·clean 확인됨)
- 브랜치: `codex/fb18-shop-ux-bb-20260901`, 현재 tip `1dcb4e09b`
- **새 워크트리를 만들거나 기준선에서 다시 시작하지 말 것.** 기존 커밋 위에
  수정 커밋을 얹어라(히스토리 재작성 불필요).
- 참고: 본 트리는 그 사이 `8f11e290b` 까지 전진했다(피드백18 BD·BC 착지 포함).
  BB 경로와의 생산 충돌은 `tower_ascent_flow_renderer.gd` 한 파일뿐이고 함수
  구간이 갈라져 있어(BB=상점 스택/금화 플로트, BC=수련장·명판) 착지 시 관제탑이
  3-way 로 흡수한다. 리베이스하지 말 것.

## 착지 보류 사유

관제탑 적대 리뷰 결과 구현 자체(확인 카드 제거·드래그/우클릭 즉시판매·50%
판매가·금화 플로트·trade.wav)는 지시문 요구를 충족했고 CI 락스텝·아리티·
삭제 선언 잔존 사용처 문제는 없었다. 아래는 그 위에 남은 품질 결함이다.

## BB-R1 — 죽은 조건식이 씰의 절반을 실행하지 않는다

`godot/tests/tower_node_modal_pointer_smoke.gd`
소지품 슬롯 드래그 무장 레그의 기대값이
`var expected_owned_drag_arm: bool = slot_capacity == 1` 인데, 감싸는 루프는
`[3, 5, 8]` 만 순회하므로 **항상 false** 다. 프로브 지점도
`owned_rects[slot_capacity - 1]`(픽스처상 항상 빈 슬롯)이라, 단언 문구가 약속한
"filled owned slots must arm drag" 절반은 한 번도 실행되지 않는다.

- 수리: 같은 루프에서 **채워진 슬롯(인덱스 0)** 을 별도로 눌러 드래그가
  무장(true)되는지 단언하고, 빈 슬롯은 지금처럼 무장하지 않음(false)을 유지하라.
- 반증: 채워진 슬롯 무장 경로를 제거하면 RED 가 되는지 확인해 보고에 포함.

## BB-R2 — 새 플레이어 대면 카피가 다국어를 우회한다

`godot/scripts/tower_ascent/tower_ascent_node_modal_state.gd`
`_shop_owned_status_text()` 가 한국어 문자열
"드래그 또는 우클릭으로 즉시 판매" 를 `\uXXXX` 이스케이프로 하드코딩했고,
`godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd` 의 그리기 쪽
`model.get("shop_owned_read_only_text", <같은 한국어 리터럴>)` 폴백에도 같은
문구가 **두 번째 사본**으로 박혀 있다. 같은 파일의
`TowerAscentNodeModalLocalization`(7로케일)을 통과하지 않는다.

- 수리: `TowerAscentNodeModalLocalization` 에 키를 신설하고 **7로케일 전부**
  (ko/en/zh/ja/es/pt-BR/ru) 등재한 뒤, 상태와 렌더러 폴백 **양쪽**이 그 키를
  읽게 하라. 한국어 카피 규칙 유지(엠대시 금지, 말줄임은 `..`).
- 씰: 로케일별 텍스트가 비지 않고 서로 다름 + 하드코딩 리터럴이 생산 코드에서
  사라졌음을 단언(소스 문자열 단언이 아니라 로컬라이제이션 API 관통 권장).

## BB-R3 — QA 재편이 피드백17 수락 계약 하나를 들어냈다

`godot/tools/tower_shop_screen_redesign_visual_qa.gd`
드래그·플로트 캡처로 재편하면서 복주머니 아이콘 검증
(`get_shop_lucky_pouch_icon_status()` 의 `source`/`last_draw_source` ==
`approved_imagegen_v1`)이 QA 에서 제거됐다.

- 판정: 이 계약의 **1차 씰은 살아 있다** — CI 등재
  `godot/tests/feedback17_y_approved_icon_wiring_smoke.gd` 가 prewarm 소스와
  실제 `CanvasItem._draw` 의 `last_draw_source` 를 모두 단언한다. 따라서
  회귀 위험은 낮다.
- 요구: 제거가 **의도된 중복 정리**였는지 회신하라. 의도였다면 QA 상단 주석에
  "복주머니 아이콘 계약은 feedback17_y 스모크가 소유" 라고 남기고 종결한다.
  의도치 않은 유실이었다면 QA 쪽 검증을 복원하라.

## 완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load,
CI/pre-push 락스텝 무손실, `git diff --check`) + 실창 Vulkan 캡처 재촬영.
격리 후보에 새 커밋을 얹어 tip 을 회신하라(기존 커밋 재작성 불필요).
