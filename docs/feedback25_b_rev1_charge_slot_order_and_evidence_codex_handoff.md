# 피드백25 배치 B rev1 — 후보 `482e3b4ee` 판정: 규칙·배지·세그먼트 통과, 점등 순서 1건 + 증거 부피 1건 반송 (Codex)

발행: 관제탑 2026-09-13. 후보 `codex/fb25-b-floor-ember-20260913` tip `482e3b4ee`(기준 F2 tip `1f09d2bdd` = 본 트리 착지 `00911b2c4` 와 44경로 동일 확인).
D1 WIP 스냅샷 `c1760a172`(22경로, 자산 포인터 0) 확인. 같은 브랜치·같은 워크트리에 **후속 커밋**으로 수리하고 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.

## 판정

- **통과**: B1 수량 규칙(정산 원장 술어 공유 `tower_ascent_floor_combat_ledger.gd`), B2 명패 배지(2020×1246 `preview_plus3` 육안: 2F 명패 우측 푸른 불꽃 + "+3"),
  B3 세그먼트(prepare/grant 콜백을 fade state 경계에 걸고 완료 시 지급은 멱등 폴백 유지), 표시 잔액 hold, 스킵, §B3 모델 계약, 씰 56건·역방향 2종, F2 0-지급 픽셀 동일 14/14.
  headless load RED 는 후보 트리 캐시 부족(환경) — 착지 게이트 트리에서 관제탑이 재실행한다.
- **반송 1 — 점등 순서**: `charge_middle` 캡처에서 새 불꽃이 **기존 점등 옆이 아니라 가장 먼(왼쪽) 슬롯**부터 켜져 슬롯 0 과 3 사이가 비어 보인다
  (`tower_ascent_floor_ember_charge.sync_targets` `slot := to_value - 1 - index`, `advance_floor_display_hold` `slot := floor_charge_to - arrived_count`, `is_slot_lit` 비연속 마스크,
  씰 :101 "leftmost new slot lights first"). 지시문 §B3 의 "왼쪽부터" 는 관제탑 표현 오류였다 — 의도는 **기존 점등에 이어 바깥쪽으로 채움**(플레이어 줄은 중앙에서 왼쪽으로 자라므로
  화면상 오른쪽→왼쪽). 수리: `slot := from_value + index`, hold 슬롯 = `from + arrived - 1`, `is_slot_lit` 은 `slot < before + arrived`(연속 마스크 — 별도 마스크가 필요 없으면 제거),
  E1 `targets` 도 같은 순서(가까운 슬롯부터). 씰 :101-102 기대값을 "adjacent slot lights first" 로 갱신, 역방향은 그대로.
- **반송 2 — 증거 부피**: `docs/qa_evidence/fb25_b_floor_ember_20260913/` 의 PNG 8장 = 65MB(4K 4장 11.7MB, 2020 4장 4.6MB). 저장소 규칙(F2 지시문: 캡처는 50% 축소본):
  4K 4장 **삭제**, 2020×1246 4장은 **50% 축소 PNG**(각 ≤ 1.5MB)로 교체. 원본은 후보 트리 `.godot/` 아래 보존. `capture_receipts.json` 은 유지(원본 크기 기록이 남으므로 OK).

## 확인만 (수정 없이 보고)
- 임시 큐 `play_starpoint_collect` 수용. 전용 충전 SFX 는 사용자 제공 대기.
- E1 이 읽을 모델 키/타입 표는 보고서 그대로 정본으로 삼는다(`targets` 순서만 위 수리로 바뀜 — E1 지시문에 관제탑이 반영).

## 보고
수리 diff 요지, 갱신된 씰 라인(정/역), 축소 캡처 4장 크기, 후속 커밋 SHA. `charge_middle` 재촬영 1장(연속 점등 확인).
