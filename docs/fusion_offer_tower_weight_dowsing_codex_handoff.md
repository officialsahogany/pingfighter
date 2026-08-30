# 지시문 — 탑 보상픽 합일 가중치 + 천안결 적용 (FU-1·FU-2)

발행: 2026-08-31 관제탑. 기준선: `bf423cb05` 이후 최신 HEAD. 격리 브랜치·항목별
커밋. 본 트리 편집·통합·푸시 금지.

## 배경 (감사 확정 사실 — 워크플로 5에이전트 교차 검증)

- 프로덕션은 탑 수직슬라이스 기본 ON(`tower_ascent_feature_flags.gd:9`).
  전투 노드 승리는 `victory_loot_phase_state.gd:164-188` → reward_pick 직행.
- 그 결과 `perk_fusion_offer_planner.gd:6`의 `APPEARANCE_CHANCE 0.35`와 허용
  소스 2종(battle_starpoint·result_box_starpoint_choice)은 **탑 라이브에서
  전부 사문** — 0.35는 죽은 상수다.
- 실기전: `tower_reward_pick_offer_builder.gd:379` 재료≥2면 합일 카드 확정
  생성(extras) → `:176-185` 잔여 슬롯(4−필수신규1−특수카드 기대 0.5~0.65 ≈
  2.3~2.5칸)을 미보유 무공 25~35종과 **균등 셔플 경쟁** → 승리 1회당 목격
  ≈ 7~12%.
- 천안결(`dowsing_goggles`)의 "무공 선택지 +1"도 `open_next_choice` 전용이라
  탑 보상픽 미적용(`scripts/tower_ascent/` 내 dowsing 참조 0건).

## FU-1 — 합일 카드 셔플 가중치 (사용자 확정)

- `tower_reward_pick_offer_builder.gd`의 remainder 셔플에서 합일 카드에
  미보유 무공 1종 대비 **3~5배 가중치**를 부여하라. 목표: 재료≥2 보유 시
  승리 1회당 합일 카드 목격 확률 **~30-40%** (특수카드 히트 분포 반영해
  배수를 실측 조정, 채택 배수와 실측 확률을 보고에 명시).
- bag_expansion(광맥결 부산물) extras의 가중치는 현행 유지 — 합일만 가중.
- RNG 규율: 빌더의 기존 오퍼 RNG 소스를 그대로 사용(표시 랜덤 분리 계약
  준수, `_reward_pick_roll_overrides_for_tests` 시딩 경로 보존). 프레젠테이션
  RNG나 전역 `randf()` 신규 도입 금지.
- 죽은 상수 처리: `APPEARANCE_CHANCE` 경로는 레거시(env OFF) 전용임을 주석
  1~2줄로 명시만 하고 제거하지 마라(레거시 QA 루트 보존).

## FU-2 — 천안결 탑 보상픽 적용 (사용자 확정: 같은 배치)

- 탑 보상픽에서 천안결 보유 시 퍽 레벨 확률(40/70/100%, 정련 증폭 포함 —
  정본 `mythic_item_dowsing_runtime.gd` 위임 재사용)로 **카드 4→5칸**.
  성공 시 추가 카드에 기존 `is_dowsing_goggles_bonus`/`offer_lane`/
  `offer_protected` 스탬프 계약을 동일하게 적용하고 HUD 표기 정합 확인.
- 레이아웃: 5칸 배치가 현행 카드 폭/간격 계약을 깨지 않는지 픽셀 QA 필수
  (UI-002·UI-004, 정적 LOD 캡처 포함).
- 합일 희귀 슬롯 보정(+5/10/15%p)은 **감사만**: 융합 실행 시점(outcome
  rules)에서 퍽 레벨을 직접 읽어 경로 무관하게 적용되고 있으면 무변경,
  offer 경로 의존이면 수리. 판정 근거 file:line을 보고에 포함.

## 원장 기록 (이번 범위 아님 — 수치만 문서화)

- 극성 정확히 3개면 융합 1회 성사 후 소스 2개 영구 잠금 → 후보 1개 →
  이후 영구 0% (`perk_fusion_state.gd:112`, 연쇄 금지는 설계 의도).
- 재료 자격 협소(base==max_level·slot_cost==1·클래스 한정)로 활주확장·
  광맥결·초식/비전·수련 이관분은 만렙이어도 재료 불가.

## 완료 기준

1. FU-1 분포 씰: 고정 시드 다수 샘플로 목격 확률이 목표 대역임을 단언 +
   가중치 제거 시 RED 반증 레그. FU-2 씰: 천안결 0/1/3레벨에서 4/확률5칸 +
   무보유 4칸 부정 레그. 모두 production 빌더 경로 관통.
2. 신규 씰 CI·pre-push 락스텝 등재(현 280/280 기준).
3. 표준 게이트 전부(focused 스모크·경고 스캔·헤드리스 로드·diff check) +
   보상픽 픽셀 캡처.
4. 격리 후보 커밋 제출, 보고에 채택 가중 배수·실측 확률·희귀슬롯 감사
   판정 포함.
