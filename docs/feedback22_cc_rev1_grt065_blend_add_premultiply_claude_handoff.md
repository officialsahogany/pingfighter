# 지시문 CC rev1 — GRT-065 등재 (blend_add 프리멀티플라이 알파² 소멸 트랩)

발행: 관제탑 2026-09-04. 후보 `claude/fb22-cc-20260904` tip `150c82c41` 위에 이어서
작업하라(워크트리 `D:\claude_tmp\bosspong_fb22_cc_20260904`). **금지**: 본 트리
편집·통합·푸시. 같은 브랜치에 커밋 후 tip 을 보고하라.

## 번호 배정

**GRT-065** 를 배정한다. 확인: HEAD 최신은 GRT-064, 병렬 브랜치(CA·CB·CD·CF·EC)와
그 워크트리 어디에도 065 는 없다. ID 는 append-only 다 — 다른 번호로 바꾸거나
기존 항목 사이에 끼우지 마라.

제목(등록부·룰·원장 세 곳 동일하게):

`GRT-065 — Godot blend_add 프리멀티플라이 알파² 소멸 트랩 (rgb×alpha 를 ADD 에 넣으면 빛이 alpha² 로 죽는다)`

## 써야 할 세 곳

1. `CLAUDE.md` "Godot Runtime Hidden-Trap Registry" 목록 끝에 한 줄 포인터
   (기존 064 줄과 같은 형식, 앵커 `#grt-065`).
2. `.claude/rules/godot-runtime-traps.md` 에 3~8줄 실행 요지. 무엇이 어떻게 죽는지,
   올바른 처방(ADD 에서는 rgb 를 프리멀티플라이하지 말고 alpha 채널로만 감쇠,
   또는 MIX 로 바꿀 것), 검출법(발광 델타 픽셀 QA)을 담아라.
3. `docs/godot_runtime_traps.md` 에 `GRT-065` 앵커로 전체 항목: 사건(경화수월
   1차 캡처에서 발광이 안 읽힘), 메커니즘(alpha 로 rgb 를 곱한 뒤 ADD 블렌드가
   다시 alpha 를 곱해 α² 감쇠), 규칙, 씰(CC 씰 `feedback22_cc_alice_mirror_redesign_smoke`
   의 어느 단언이 이걸 막는지 함수명으로).

세 곳의 제목 문자열이 **완전히 같아야** 검증기가 통과한다.

## 게이트

`tools/verify_agent_harness.ps1` 실행 결과의 실제 터미널 라인. `git diff --check`.
다른 파일은 만지지 마라 — 이 rev1 은 문서 3파일만이다.

## 보고

새 tip, 검증기 라인, 세 곳의 제목 문자열 한 줄.
