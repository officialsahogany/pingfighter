# 지시문 피드백19 CD 판정 및 수정판 — CD-B 채택, CD-A 종결 (후보 2건 중복)

발행: 2026-09-01 관제탑. 같은 지시문 항목(CD-1 삼재개문 40% 무혼 면제)을 두
세션이 독립 구현해 중복이 발생했다. 관제탑이 판정한다.

## 판정 — CD-B 채택, CD-A 종결

- **채택**: `codex/feedback19-cd-mugong-icons-20260901` tip `cf8c75af5`
  (워크트리 `D:\codex_tmp\bosspong_feedback19_cd_e433183e`). 이 브랜치에서
  이어서 작업하라.
- **종결**: `feedback19/cd` tip `bd488b0b6` (워크트리
  `D:\main\bosspong_feedback19_cd_e433183e`). 착지하지 않는다. 브랜치는
  이식 참조용으로 남기되 더 이상 진행하지 마라.

세 렌즈(생산 안전성 / 설계 소유권 / 씰 품질) 독립 판정이 **만장일치로 CD-B**였다.
결정적 차이는 소유권이다. CD-B 는 `runtime_perk_muhon_waiver_policy.gd` 라는 단일
소유 모듈이 상수·굴림·기회별 수령 캐시·리셋·저장 스냅샷을 전부 쥐고 동사 하나로
노출한다. CD-A 는 소유자 없이 경제 경로를 직접 수정하고 9개 선언을 8개 파일에서
제거해 표면적이 훨씬 넓다.

## CD-B-R1 — 면제 굴림 단위가 계약을 위반한다 (P1·최우선)

`godot/scripts/tower_ascent/tower_reward_pick_state.gd:362`

면제를 **결제 시점이 아니라 표시된 선택지마다** 굴린다(`build_view_model` 안에서
슬롯별 resolve). 결과:

- 카드 4장 기준 **최소 1장이 무료일 확률이 87%** — 명명된 40% 계약이 무너진다.
- 무료 여부가 **선택 전에 노출**되어 플레이어가 무료 칸만 고른다. 지시문의
  "지불 기회당 1회 굴림"(GRT-011) 위반이다.

수리: 굴림 단위를 **실제 결제 1회**로 옮겨라. 표시 단계에서는 면제 여부를 굴리지도
노출하지도 않는다. 결제가 성립하는 순간 1회 굴리고, 그 결과를 기회 id 로 캐시해
재입력·복원에서 재굴림되지 않게 하라(현재의 수령 캐시 구조를 그대로 쓰면 된다).

씰: 세 지불 경로 각각에서 시드 고정 다회 실행 시 **실제 면제율이 40%±허용오차**임을
단언하고, 카드 N장을 표시만 했을 때 굴림이 0회인지 단언하라.

## CD-B-R2 — 보상 픽 `_draw` 경로 프레임당 할당 (P1)

`tower_reward_pick_state.gd:314` — 면제 조회와 `Dictionary.duplicate(true)`
딥카피가 보상 픽 draw 경로에서 **선택지마다 프레임당 6회 이상** 발생한다.
AGENTS 의 "`_draw` 에서 할당 금지", GRT-032/GRT-003 위반이다.

- 수리: R1 로 굴림이 결제 시점으로 옮겨지면 draw 경로 조회 자체가 사라져야 한다.
  표시에 필요한 값이 있다면 프레임당 재계산이 아니라 상태 변화 시 1회 계산해 캐시하라.

## CD-B-R3 — CD-A 에서 이식할 것 (필수)

판정단이 공통 지적한, CD-B 에 없고 CD-A 에 있는 요소들이다.

1. **구 옵션 제거 스윕**(지시문의 핵심 동사). CD-B 는 extra-pick 기전을 남겨 둔 채
   변환 플래그로 단락시키기만 했다. CD-A 의 삭제를 그대로 이식하라:
   `runtime_perk_choice_offer_modifiers.gd`(reset/try_megingjord_extra_pick 3종),
   `runtime_perk_choice_finish_flow.gd:145-157,220-234` + 미사용 파라미터 2개,
   `runtime_perk_choice_completion.gd`(두 빌더의 megingjord 파라미터),
   `runtime_perk_choice_feedback.gd`(MEGINGJORD_EXTRA_PICK_TEXT/_TIMER,
   build_megingjord_extra_pick_feedback), `runtime_perk_starpoint_collection_flow.gd:91`,
   `mythic_item_runtime.gd:77` 및 리셋 4곳, `mythic_item_snapshot_builder.gd` 카운터.
   ⚠️단계적 착지를 원하면 이 스윕만 **후속 커밋**으로 분리해도 된다 — 다만 2번은
   이번 커밋에 포함하라.
2. **`MEGINGJORD_ROLL_OPTIONS` 삭제**. CD-B 는
   `mythic_item_catalog_roll_definitions.gd:3-12, :784` 에 `"추가 선택 확률"`
   롤 옵션을 30~50%로 **살려 둔다**. 아이템이 폐기된 옵션을 계속 굴리고 표시해
   새 설명과 정면으로 모순된다.
3. **7로케일 카피 스윕**. CD-B 는 `PERK_SUMMARY_*` 만 건드려
   `MYTHIC_DESCRIPTION_*["megingjord"]` 6로케일이 여전히 "추가 선택 기회"를
   서술한다. `language_settings_data.gd` 의 MYTHIC_DESCRIPTION 6종과
   `mythic_item_catalog_build_router.gd:444` 한국어 설명을 면제 문구로 갱신하라.
4. **역방향 RED 레버**. CD-A 의 `REMOVED_ROUTE_ENV` 패턴(소유자를 레지스트리에서
   지워 모든 단언을 RED 로 뒤집는 환경변수)을
   `feedback19_cd_samjaegaemun_muhon_waiver_smoke.gd` 에 이식하라.
5. **CD-1 픽셀 레인**. CD-B 에는 CD-1 용 실창 QA 가 없다(아이콘 후보용만 있다).
   CD-A 의 `feedback19_cd_muhon_waiver_visual_qa.gd` + 래퍼를 이식해 실제 마우스
   입력으로 업그레이드 모달을 관통하고 잔액 불변·정적 LOD 표시를 캡처로 증명하라.
6. **원장/아키텍처 등재**. 새 소유 모듈을 만들고도 ledger 기록이 없다 —
   AGENTS "record ownership moves in the architecture/ledger" 위반.
   `docs/godot_module_ownership_ledger.md` 와 `docs/godot_port_architecture.md` 에
   `runtime_perk_muhon_waiver_policy.gd` 를 등재하라.

## CD-B-R4 — 그 외 (권고)

- `feedback17_t3_activation_expansion_smoke.gd:67` 이 `reward_pick_purchase` 만
  등재하는데 생산은 `reward_pick_upgrade`·`training_choice` 도 통지한다. 3종 모두 등재.
- 상수 파생 카피: 설명 문구를 `{chance}` 런타임 치환 대신 명명 상수에서 const 시점
  조립(CD-A 방식)으로 바꾸면 누출 표면이 사라진다.
- 발동 표시: 지시문의 "조용한 0원 결제는 미완" 요구. CD-A 는 업그레이드 모달
  리본 + 드로우 수령 카운터를 갖췄다. 이식하되 **전투 씬 FX 호스트가 아니라
  모달에 붙여라**(수련장 노드에서 발동하면 전투 호스트가 그리지 않아 GRT-062 형태가 된다).

## CD-2 아이콘

`docs/feedback19_cd2_rare_ascension_icon_art_verdict.md` 에서 **6종 최종 승인**
완료(v2 3종 + v1 3종). 배선은 그 문서의 조건을 따르고 **6종을 한 번에** 교체하라.

## 완료 기준

표준 게이트 전체 + CD-1 실창 캡처. 격리 후보에 수정 커밋을 얹어 tip 을 회신하라.
