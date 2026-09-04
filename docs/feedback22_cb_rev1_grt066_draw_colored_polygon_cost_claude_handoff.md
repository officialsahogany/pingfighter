# 지시문 CB rev1 — GRT-066 등재 (draw_colored_polygon 호출당 삼각분할 비용 트랩)

발행: 관제탑 2026-09-04. 후보 `claude/fb22-cb-20260904` tip `606b32eca` 위에 이어서
작업하라(워크트리 `D:\claude_tmp\bosspong_fb22_cb_20260904`, 착지 후 삭제 예정이던
것을 이 rev1 동안 유지한다). **금지**: 본 트리 편집·통합·푸시. 같은 브랜치에 커밋 후
tip 을 보고하라.

## 번호 배정

**GRT-066** 을 배정한다. 065 는 CC(blend_add 프리멀티플라이 알파²)에 갔다. 확인:
HEAD 최신 064, 병렬 브랜치 CA·CC·CD·CF·EC 와 워크트리 어디에도 066 없음. ID 는
append-only — 바꾸거나 끼워 넣지 마라.

제목(등록부·룰·원장 세 곳 동일하게):

`GRT-066 — Godot draw_colored_polygon 호출당 삼각분할 비용 트랩 (볼록 쿼드도 예외 없음, 4점 텍스처 쿼드는 draw_primitive)`

GRT-006 은 "삼각분할이 실패한다(자기교차 → Invalid polygon data)"이고, 066 은
"삼각분할이 성공해도 매 호출 비용이 붙는다"이다. 원장에 두 항목의 축 차이를 한 줄로
적어 상호 참조하라.

## 써야 할 세 곳

1. `CLAUDE.md` 등록부 목록 끝(065 다음)에 한 줄 포인터, 앵커 `#grt-066`.
2. `.claude/rules/godot-runtime-traps.md` 3~8줄 요지: 실측(볼록 쿼드 12.7µs/쿼드,
   +461%; `draw_primitive` 전환으로 −7.8%), 처방(4점 텍스처 쿼드는 `draw_primitive`,
   다각형이 필요하면 프리웜 시 `Geometry2D.triangulate_polygon` 결과를 캐시해
   `draw_mesh`/`draw_primitive` 로), 검출법(프레임 프로파일에서 `_draw` 안 호출 수 × 단가).
3. `docs/godot_runtime_traps.md` `GRT-066` 앵커 전체 항목: 사건(CB 마법진 겹 12→32 에서
   발견), 메커니즘(호출마다 CPU 삼각분할 + 인덱스 버퍼 생성), 규칙, 씰(CB 씰
   `perk_fusion_spellbreaker_ward_fx_smoke` 의 어느 단언이 `draw_colored_polygon` 회귀를
   막는지 — 없으면 "미봉인, 정적 grep 게이트 후보"라고 정직하게 적어라).

세 곳 제목 문자열 완전 일치. CC rev1 이 같은 시각에 065 를 같은 파일 3곳에 쓰므로
**목록 끝에 추가만** 하고 다른 줄은 건드리지 마라. 착지 시 관제탑이 두 배치를
순서대로 3-way 한다.

## 게이트

`tools/verify_agent_harness.ps1` 실제 터미널 라인, `git diff --check`. 문서 3파일만.

## 보고

새 tip, 검증기 라인, 세 곳 제목 한 줄.

## 증보 (2026-09-05, 관제탑) — CD 실측 병합

CD(보스 스킬카드 타격 표식) 세션이 같은 함정을 다른 각도로 실측했다. **새 ID 를 열지
않는다** — 같은 호출당 비용이며 066 하나로 묶는다. 원장 GRT-066 에 아래를 함께 적어라.

- `draw_colored_polygon` / `draw_circle` 은 호출마다 `canvas_item_add_polygon` 이 폴리곤
  버퍼를 새로 만든다. 볼록 삼각형 하나도 약 11µs. 36겹 표식을 즉시모드 채움 37회로
  그리면 표식당 424µs(200표식 프레임 129.75ms), 부트에서 한 번 구운 텍스처 blit 은
  1.74µs(20.83ms). 구형 `draw_line` 8회는 3.90µs.
- 처방에 "작은 정적 마크는 `_static_init`/부트에서 조각으로 구워 blit" 을 추가하라.
  CD 는 GRT-060 본문에 "굽기 규칙"으로 같은 실측을 적어 두었다(`c3e1b7722`). 066 원장에서
  GRT-060 그 절을 상호 참조하고, 060 쪽은 건드리지 마라.
