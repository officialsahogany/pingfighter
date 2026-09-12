# MC-D — 무공 카드 호버 = 카드 안에서 설명 ↔ 능력치 전환 (구현 기록, 2026-09-12)

원래 Codex 지시문으로 발행했으나 Codex 토큰 부족으로 사용자가 관제탑에 직접 구현을
요청했다(관제탑 역할 예외 1: 사용자 명시 지목 단일 항목). 본 트리 커밋 `147a4a904`.

## 사용자 요구 (실플레이 지적)

MC-B(`4b66a29a5`, 본 트리 `fd89ea1da`)가 띄운 떠 있는 이중 패널 대신 **카드에 적힌 내용
자체가 바뀌어야 한다.** 평소에는 설명, 마우스 호버 시 능력치. 별도 탭·패널 없음.

## 구현 (`godot/scripts/hud/runtime_perk_overlay_renderer.gd`)

- `_ensure_card_desc_cache` 가 카드마다 두 변형을 미리 감는다.
  - rest: 본문(detail)만. 성급 무공의 수치 줄은 카드 면에서 빠진다. 수련 카드는 기존
    accent(수치) + 본문 유지. 비한국어 요약문 폴백(description == detail)은 전환 없음.
  - hover(`hover` 키): 1성~최대 성급(제공 성급이 오버플로면 그 성급까지) "N성: 수치" 행.
    제공 성급 행은 `description`(폴리시 델타 포함) 을 쓰고 줄 전체 강조(토큰 분할 유지).
    그 아래 `CARD_HOVER_FINE_PRINT_GAP`(6px) 띄우고 fine_print. 비성급 카드는
    본문 + fine_print(fine_print 없으면 `swaps=false`).
  - 예산: `_fit_card_hover_text` 가 폰트 18→10 을 내려가며 맞추고, 그래도 넘치면 fine_print
    를 통째로 생략한 뒤 다시 시도. 잘라 그리지 않는다(GRT-021). 호버 프레임에 wrap/할당 없음.
- `_draw_per_card_descriptions(..., hovered_index)`: 시작/보상 카드는 `_hovered_card_index`
  (마우스 rect 히트, 흡수·소비 카드 제외), 레거시 전투 내 모달은 포커스 카드.
  `_last_card_desc_hovered_index` 가 실제로 hover 변형을 그린 카드 인덱스(씰 영수증).
- MC-B 떠 있는 패널 기계 제거: `_draw_hovered_tower_mugong_tooltip`,
  `build_tower_mugong_tooltip_state`, `_perk_card_rank_entries`, `card_mode` 분기,
  `TowerCardTooltipLayout` preload. `tower_card_tooltip_layout.gd` 는 초식 툴팁 소유.

## 씰 락스텝 (CI/pre-push 목록 변경 없음)

| 씰 | 계약 |
| --- | --- |
| `perk_choice_per_card_description_smoke` | rest 에 수치 줄 없음·hover 성급 행 == max_level·제공 행 전체 강조·비제공 행은 토큰만 강조. W1 프로브 44후보: hover 행 존재·예산 안. 반증 `W1_EMPTY_ACCENT=1` = 제공 문구+성급표 제거 → RED |
| `tower_card_mugong_tooltip_smoke` | 실제 `TowerRewardPickState.draw` 경로에서 카드 1 호버 → 인덱스 1 전환, 마우스 이탈 → -1, 합일 카드 전환 없음, 절세는 fine_print 있을 때만, 흡수·소비 → -1, 오버플로 제공 성급까지 행 확장, 승인 표 81장 전수(성급 39·fine_print 전용 11) 예산 안, 상태 툴팁 영수증 비어 있음, 렌더러에 패널 호출 없음 |
| `runtime_perk_choice_stats_band_smoke` | 최악 픽스처의 hover 변형도 설명 상자 안·버려진 행 0 |
| `runtime_perk_description_emphasis_smoke` | hover 세그먼트가 공용 강조 소유자 관통(+25%) |
| `perk_polish_amplify_smoke` | 폴리시 델타는 hover 제공 성급 행에서 읽음 |
| `mugong_card_copy_style_smoke` | fine_print 는 rest 면 불변, hover 에만 |

## 게이트 (본 트리 워킹, 타 세션 WIP 포함)

- 씰 14종: 12 PASS. 실패 2 = `mugong_card_terms_tuning_smoke`·`common_mugong_dash_rebrand_smoke`
  (다국어 강화 WIP 전용, MC 착지 보고서와 동일 원인) + `perk_polish_amplify_smoke` 는 기준선 RED
  (증폭 대상 개수·100% 상한 표시)이며 이번에 고친 델타 단언은 통과.
- 접촉 `.gd` 8건 경고 0. headless load 통과. `git diff --check` 통과.
- 2020x1246 Vulkan 캡처 4장 `docs/qa_evidence/mugong_card_hover_swap_20260912/`
  (01 시작 카드, 02 보상 카드 rest, 03 보상 카드 hover 전환, 04 강화 띠 fine_print).
  03 에서 환보결 카드 면이 "1성/2성(강조)/극성 + 부메랑 예외" 로 바뀌고 떠 있는 패널이 없다.

## 남은 것

- 실플레이 확인(새 세션에서). 카드 호버 전환 연출은 즉시 전환(크로스페이드 없음).
- 다국어 절 번역 WIP 착지 시 위 두 씰 기대값 갱신(그 세션 몫).
