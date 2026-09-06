# 지시문 피드백23 배치 B — 디버그 도구 2건: F7 링펫 피커 확장·F5 스테이지 피커 전투/NPC 탭 (Codex)

발행: 관제탑 2026-09-06. 원문: `피드백23.hwpx` 3·8. 참조 `D:/tmp/fb23_ref/image3.png`(현행 F7).
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb23-b-debug-pickers-20260906`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
디버그 전용 UI 이므로 통일 버튼/카드 크롬 규칙(UI-005/007)은 적용하지 않되, 새 평면 요소는 현행 피커 스타일을 따른다.

## B1 — F7 링펫 디버그 피커: 액티브 2 / 패시브 2 중복 선택 + 스탯 4종 슬라이더 (원문 3)

원문: "액티브 스킬 1,2개 중복 체크 가능, 패시브도 최대 2개 중복 체크 가능, 옵션은 이동속도·기력획득량·생명력·방어율(출현율)을
최소에서 최대치로 조절 가능하게".

관제탑 확정 현황 (`scripts/core/lingpet_debug_picker.gd`, 모듈 `lingpet_debug_picker`, F7 = `battle_debug_menu_shortcut_router.gd:13`):
- 액티브 단일 선택 `selected_active_skill_index`(:66, Q/E :142-149), 패시브 단일 `selected_passive_skill_index`(:67, Z/X :150-157, 공용
  풀 :981-983). 레벨 R/F·V/C(:158-173, `LingpetCatalog.clamp_skill_level`). 헤더 문구 "액티브 스킬 1개 · R/F 레벨"(:486).
- 슬라이더 2개: 방어율/출현율 강제(0..1 step 0.05, -1=기본 :43-45, :760-763, 라벨 :817-818), 이동속도 강제(0.5..2.0 step 0.25,
  -1=기본 :58-61, :804-807). ◄/► 클릭·바 클릭·휠(:187-222). 적용 버튼 :594-597 / Enter·Space :119-121.
- 적용 경로 `_apply_selected_lingpet` :612-645 → `lingpet_egg_runtime.debug_grant_and_activate_pet(pet_id, owner, true, active_id,
  passive_id, registry, active_level, passive_level)` — 런타임 시그니처(:1812-1825)는 **second_active/second_passive id·level 4인자를
  이미 받는다**(피커가 안 넘김). 2슬롯 게이트 = `lingpet_active_skill_slot_resolver.gd:62-65` → `profile.is_second_active_unlocked()`
  (강화 보상 `second_active_unlocked`). HUD 패리티 GRT-024(`companion_skill_*` + `*_1`).
- 스탯 오버라이드 API: `set_debug_defense_rate_override` / `set_debug_appearance_rate_override`(모션 스타일 XOR :634-638),
  `set_debug_move_speed_override`(:641-642). **기력획득량·생명력 오버라이드는 없다.**

지시:
1. 액티브 열을 **체크 목록**으로: 최대 2개 토글(Q/E 커서 이동 + Space/클릭 토글, 순서 = 슬롯 1/2), 각 항목 옆 레벨 ±(R/F 는 커서
   항목). 패시브 열도 동일하게 최대 2개. 3번째 토글은 거부(피드백 문구). 헤더 "액티브 스킬 최대 2개", "패시브 스킬 최대 2개".
2. 적용 시 `debug_grant_and_activate_pet` 에 12인자 전부 전달. 2번째 슬롯이 선택됐는데 프로필의 `second_active_unlocked` 가 false
   면 디버그 목적상 **해당 세션에 한해 강제 해금**(디버그 플래그 경로로, 저장/보상 스토어는 오염 금지 — 어떻게 격리했는지 보고).
   HUD 두 번째 슬롯 표시(GRT-024)가 실제로 켜지는지 확인.
3. 슬라이더 4종: 이동속도(현행), 기력획득량, 생명력, 방어율/출현율(현행). 기력획득량·생명력은 런타임에 디버그 오버라이드 API 를
   **신설**(프로필의 실제 스탯 정의 범위 = 최소~최대를 `LingpetCatalog`/프로필 스탯 표에서 읽어 슬라이더 범위로, 하드코딩 금지).
   각 슬라이더 -1 = "기본" 유지. 오버라이드는 다른 게임플레이 값(보상·저장)을 건드리지 않고 F7 재적용/리셋에서 해제된다.
4. 레이아웃: 15마리 그리드 아래 로드아웃 패널 높이가 늘어난다 — 2020×1246 과 1456×1086 에서 적용 버튼·안내문이 화면 안에
   들어오게 스크롤 또는 2열 배치. UI-009 검수.
5. 씰: `lingpet_debug_picker_smoke` 확장 — (a) 액티브 2·패시브 2 토글 → 적용 → 런타임 스냅샷에 4스킬·레벨 반영, (b) 3번째 토글
   거부, (c) 4슬라이더 최소/최대/기본 왕복이 런타임 오버라이드에 반영·해제, (d) 두 번째 슬롯 강제 해금이 저장 스토어를 바꾸지
   않음. 역방향: 12인자 전달 제거 시 (a) RED. `lingpet_second_active_slot_*`·GRT-024 HUD 패리티 씰 GREEN.
6. 캡처: 2020×1246 피커 전체 1장(액티브 2·패시브 2 체크 상태), 적용 후 전투 HUD 두 슬롯 1장.

## B2 — F5 스테이지 피커: 전투 노드 탭 / NPC 노드 탭 (원문 8)

원문: "전투노드·NPC 노드 탭을 따로. 전투노드는 현재 층별 보스. NPC 노드는 상점, 수호의 샘터, 물음표 노드(물음표 노드 내에 노드 목록
나열)".

관제탑 확정 현황:
- `scripts/core/stage_debug_picker.gd`(F5): `build_floor_groups`(:95-125) 층 헤더+보스 행, `_apply_selected_stage`(:295-309) →
  `_reset_runtime_for_stage`(:312-345). EF-3(9/5 7280644bd)로 층별 정리 완료.
- **NPC 노드 모달을 직접 여는 디버그 경로는 없다.** 실 경로 = 전투 승리 → `begin_vertical_slice` → ROUTE_AIM → 발사 → MAP_TRANSITION →
  NODE_MODAL(`tower_ascent_flow_map_progress.gd:600, :882`). 테스트 전용 `debug_advance_to_route_aim/debug_launch_at_target`(:353-375)
  만 존재.
- 물음표 노드 풀 `tower_ascent_question_node_pool.gd:8-33 EVENT_REGISTRY` = `rest`, `taiji_elder`, `first_host_priest`(scripted_event)
  3종(가중치/층 게이트 필드는 미사용). 그 외 노드 kind: shop, guardian_spring, training, fallen_monk(로스터/그래프 노드).

지시:
1. F5 상단에 탭 2개: **전투 노드**(현행 층별 보스 목록 그대로) / **NPC 노드**. Tab 키 또는 ←/→ 로 전환, 마지막 탭 기억(세션).
2. NPC 노드 탭 목록: 상점, 수호의 샘터, 물음표 노드(접힘/펼침 그룹: 휴식, 태극노인, 옛 제관 + 풀에 추가되는 항목이 자동 반영되도록
   `EVENT_REGISTRY` 에서 생성), 그리고 그래프에 실재하는 나머지 비전투 kind(수련장, 파계승)도 "기타" 그룹으로. 이름은 노드 모달
   로컬라이제이션 정본(`TowerAscentNodeModalLocalization`) 재사용.
3. 진입 경로 **신설**(디버그 전용, 생산 플로 재사용): 선택 시 현재 런이 없으면 `prepare_vertical_slice_combat` 급의 준비로 run
   state·그래프를 만들고, 해당 kind 의 노드 모달을 **실 진입 함수**(`_resolve_route_target`/node 진입 트랜잭션과 같은 함수)로 연다.
   합성 노드 id 를 쓰되 저장/보상/RNG 정본은 오염하지 않는다(디버그 진입은 `route_history`·`gameplay_rng_state` 불변, 보고로 증명).
   물음표 노드 하위 항목은 풀 소비 없이 지정 이벤트를 강제. 모달 종료(end_work) 뒤에는 일반 지도 복귀 경로를 탄다.
   배경/BGM/프리웜(`_prewarm_noncombat_node_background`, `tower_node_bgm_controller`)은 실 경로와 같은 훅으로.
4. 씰: `stage_debug_picker_floor_grouping_smoke` 유지 + 신설 `stage_debug_picker_npc_tab_smoke`: 탭 전환, NPC 목록이 로스터/풀
   정본과 일치(풀에 항목 추가 픽스처 시 자동 반영), 각 kind 진입 → 해당 모달 `is_active`·kind 일치 → end_work → 지도 복귀,
   RNG/route_history 불변. 역방향: 하드코딩 목록으로 바꾸면 자동 반영 단언 RED. `debug_menu_direct_switch_smoke`(선재 RED,
   F5→F9 종료코드)는 원인이 이번 변경과 무관하면 보고만.
5. 캡처: 전투 탭 1장, NPC 탭(물음표 펼침) 1장, NPC 진입 결과(샘터·옛 제관) 2장.

## 공통
표준 게이트 전체, CI/pre-push 락스텝. 접촉 파일 타 세션 WIP 주의(egg_runtime 계열은 본 트리에 WIP 상시) — 최소 헝크.

## 보고
항목별 diff 요지, 씰 정/역 라인, 캡처 목록, 브랜치 tip SHA·접촉 경로. B2 진입 경로의 한계(못 여는 kind 가 있으면 이유).
