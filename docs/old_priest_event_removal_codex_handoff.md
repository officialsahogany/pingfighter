# 지시문 "옛 제관"(first_host_priest) 대사 이벤트 제거 (Codex)

발행: 관제탑 2026-09-07. 사용자 결정(9/7): 물음표 노드 풀의 "옛 제관" 이벤트는 사용자가 기획한 적 없는 콘텐츠(2026-09-05 `f972c4cfd` 로 세션이
자율 추가)이므로 **제거**한다. 불씨 점수제 기획과 독립된 정리 작업이며, 기회 보석 지급처로 쓰지 않는다(보석 개편은 보류).
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/remove-old-priest-event-20260907`. **금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고.
레인 플래그 있으면 Godot 게이트 대기. 본 트리 스모크는 타 세션 WIP 컴파일 연쇄가 있으니 격리 트리 게이트가 정본.

## 관제탑 확정 범위 (앵커)
- 이벤트 정의: `scripts/tower_ascent/tower_scripted_event_catalog.gd:65-` `"first_host_priest"`(도입 6줄, 질문 4단계, 선택지 remain/lost·afraid/calm·deep/spare·
  accept_mark, 비용·효과 전부 비어 있고 마지막 `accept_mark` 만 자국 플래그).
- 풀 등록: `scripts/tower_ascent/tower_ascent_question_node_pool.gd` `EVENT_REGISTRY`(`STATE_VERSION 2`, `SUPPORTED_STATE_VERSIONS [1,2]`, 폴백 `rest`),
  `_consumed_event_ids` 복원.
- 배경: `scripts/tower_ascent/tower_noncombat_node_background_catalog.gd` `FIRST_HOST_PRIEST_PROCEDURAL_PATH`(절차 임시 배경, 비트맵 없음).
- 로컬라이즈: `scripts/tower_ascent/tower_ascent_node_modal_localization.gd` `tower_ascent.node_modal.first_host_priest.*` 7언어(약 245줄).
- 자국 플래그 소비자: `tower_ascent_flow_economy_progress.gd` `calculate_victory_margin_reward_amount(..., mark_accepted)`(자국이면 `(margin−1)×2`) 와
  그 플래그를 세우는 경로(런 상태/이벤트 결과). 생산자가 사라지므로 소비자 처리는 아래 규칙 3.
- 씰(전부 priest 참조): `tower_ascent_scripted_event_smoke`(5곳/590줄), `tower_scripted_event_currency_fx_smoke`(11곳/248줄),
  `tower_scripted_event_dialogue_line_smoke`(1곳), `tower_event_combat_lifecycle_smoke`(7곳), `tower_scripted_event_shadow_portrait_smoke`(2곳).

## 규칙
1. 카탈로그·풀·배경·로컬라이즈에서 `first_host_priest` 를 **완전 제거**. 풀은 `STATE_VERSION 3`, 복원 시 `_consumed_event_ids` 에 미등록 id 가 있으면
   버리고(경고 없이) 계속 복원한다(저장된 런 호환). 폴백 `rest` 유지, 태극 노인·휴식은 무변경.
2. 남는 풀이 2종(rest·taiji_elder)이 되므로 소진 폴백 `_get_exhausted_fallback_event_ids` 동작을 씰로 재확인(같은 런에서 물음표 노드가 3개 이상일 때).
3. 자국(`mark_accepted`) 플래그: 생산자 제거 후 소비자 분기는 남기되 항상 false 가 되도록 두지 말고, 플래그·분기·런 상태 필드를 **함께 제거**한다
   (죽은 분기 금지). 승리 마진 보상은 현행 `max(0, margin)` 단일식으로. 관련 씰(`tower_scripted_event_currency_fx_smoke` 등) 갱신.
4. 씰 5종은 priest 케이스를 태극 노인 케이스로 치환하거나 삭제하되, **씰 파일 자체와 CI 등재는 유지**(공용 이벤트 계약 씰). 검사 수 감소량을 보고.
5. 절차 배경 드로어에 priest 전용 코드가 있으면 함께 삭제. 참조 0 을 `rg first_host_priest`(scripts·tests·docs·locales) 로 증명하되 grep 0 은 보조 증거이고,
   씰 실행이 정본.
6. 문서: 원장·아키텍처·`docs/untracked_reference_gap_audit.md`(있으면) 의 priest 언급 정리. GRT 등재 없음.

## 씰
- `tower_ascent_scripted_event_smoke` 에 "미등록 id 가 든 v2 상태 복원 → 폐기 후 정상" 레그와 "풀 2종 소진 폴백" 레그 추가. 역방향: 복원 폐기 제거 시 RED.
- 표준 게이트: 접촉 .gd 경고 스캔, headless load, diff --check, 하네스 검증기. CI/pre-push 목록 변화 0(락스텝).

## 범위 밖
불씨 점수제(별도 기획서), 기회 보석 개편(보류), 태극 노인·휴식 이벤트, 새 NPC 추가.

## 보고
제거 파일:라인 표, 로컬라이즈 삭제 키 수, 씰 검사 수 전/후, 복원 호환 씰 라인, 브랜치 tip SHA·접촉 경로.
