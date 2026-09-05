# 지시문 UI-007 rev1 — 노드 모달 잔존 평면 버튼을 통일 버튼 드로어로 치환 (Codex)

발행: 관제탑 2026-09-06. 사용자 요청: "노드 버튼 중 환격전 리디자인이 안 된 기본 사각형·무채색 버튼 조사" → 잔존 8곳 확정 →
"지시문 발행".
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/ui007-rev1-node-modal-unified-buttons-20260906`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
버튼 **아트는 바꾸지 않는다** — 승인된 통일 버튼 v1(FB16 Q3, `assets/ui/unified_buttons/hwangyeok/v1/`)의 배선만 넓힌다.

## 관제탑 확정 현황 (9/6 감사, 캡처 `godot/.godot/codex_captures/*` 재생성)

- 정본 드로어: `scripts/ui/hwangyeok_unified_button_drawer.gd` `draw_chrome(canvas, rect, enabled, primary, hovered, pressed,
  reduced_lod) -> receipt`(route `unified_nine_patch` / `procedural_fallback` / `removed`, `label_rect` 반환, 9-patch 32×14,
  라벨 안전 인셋 34/7, pressed 라벨 +2px). 규칙 UI-007(8/31), UI-001(hover/press), UI-008(외곽선 금지), UI-009(맞춤 검수).
- 채택 완료: 모닥불 액션 행(`_draw_campfire_action_row` :8059, 9/1), 수련장 카드+끝내기(c01), 태극노인 예/아니오
  (`card_renderer._draw_tower_reward_modal_button`), 보상(무혼) 선택, 합일 뒤로/확인, 부화 UI 교체/흡수+확인.
- **잔존(평면 draw_rect)** — 전부 `scripts/tower_ascent/tower_ascent_flow_renderer.gd`:
  1. `_draw_modal_action_row` :8132(8/17, 종이/주사/금 팔레트 평면 사각형). 호출처 = :4865 일반 노드 모달 `end_work`
     ("업무 종료"/"상점 나가" — 상점·파계승·샘터, rest 는 모닥불 프레젠테이션 비활성 fallback 에서만), :6279/:6306 샘터 첫 방문 메뉴
     ("샘터를 떠난다"), :6527 샘터 캡슐 화면 액션(first_pick/browse_candidate 외, "돌아가기"), :5976 태극노인 fallback.
  2. `_draw_guardian_spring_confirmation` :6460(8/27) — "아니오/예" 청록 평면. rect 는
     `tower_guardian_spring_presentation_state.gd:368-369`(CONFIRM_NO/YES_RECT) 소유.
  3. `_draw_scripted_event_options` :5572(9/5 타 세션 52222507a) — fill `#272329`/`#28282c` 무채색 + 베이지 테두리. rect 는
     `tower_scripted_event_presentation_state.gd:179 get_action_rects`(OPTION_/FINAL_OPTION_ LEFT/RIGHT) 소유. 같은 캡처에서
     최종 제안 대화창 첫 줄("쳐낸 자리에 남은 자국을 받겠나")이 창 상단 테두리에 겹친다(UI-009).
  4. `_draw_ending_choice` :8810(8/17) — 종이색 평면. 히트 = `tower_ascent_flow_ending_progress.gd:497 _ending_choice_index_at`.
  5. `_draw_node_modal_page_controls` :6733(8/22) — ◀▶ 평면 사각형(글자 버튼 아님).
- 캡처 근거: `tower_scripted_event/first_host_priest_final_offer.png`, `fb3b_guardian_egg_shop/…1000_gold_1456x1086.png`,
  `tower_shop_split_feedback7/fallen_monk_hover.png`, `guardian_spring_presentation/{first_visit_safe_actions,palm_confirmation,
  feedback13_browse_idle}.png`.

## 설계 목표
1. 노드 모달의 **글자 버튼 전부**가 통일 버튼 크롬 한 경로로 그려진다. kind: 확정/선택된 액션(선택 상태·예·선택지 선택) =
   primary, 떠나기/취소/아니오/비선택 = secondary. disabled 는 드로어의 DISABLED 상태.
2. hover/pressed 는 기존 포인터 비주얼(`build_modal_action_row_visual_plan` 의 `hover_blend`/`pressed`, 노드 모달 상태의
   hovered/pressed 인덱스)에서 가져온다. 새 입력 경로를 만들지 않는다.
3. **히트 rect 불변**(GRT-022): 그리기 rect 는 바뀌어도 `TowerAscentNodeModalState.get_action_rects`·샘터 CONFIRM rect·
   스크립트 이벤트 `get_action_rects`·엔딩 `_ending_choice_index_at` 의 판정은 그대로. receipt 에 `hit_rect`/`visual_rect` 기록.
4. 라벨은 라이브 텍스트(모닥불 패턴: `label_rect` 안에서 좌측 라벨 + 우측 cost_text). 7로케일 최장 라벨(es/ru)이
   `label_rect` 를 넘지 않게 폭 맞춤(`character_info_overlay_text_utils.measured_text_width` 계열 재사용, 잘림 금지).
5. 드로어 인스턴스는 flow_renderer 의 기존 `_campfire_unified_button_drawer` **하나를 공용으로**(이름을 `_unified_button_drawer`
   로 바꿔도 됨) 쓰고, 프리웜은 이미 있는 :292 부트 스텝 그대로. draw 경로에서 로드·생성 0(GRT-003/042).
6. 정적 HUD LOD/고주사 LOD 에서는 모닥불 행과 같은 `reduced_lod` 인자를 전달(UI-004).

## 지시
A. `_draw_modal_action_row` 내부를 통일 크롬으로 교체(시그니처·호출처 유지, 필요하면 `reduced_lod` 인자 추가). 호출처 4곳
   (:4865, :6279/:6306, :6527, :5976 fallback)이 자동으로 따라오는지 확인하고, 각 화면 receipt 를 `_last_node_modal_button_draw_receipts`
   류로 남긴다(모닥불의 `get_last_campfire_button_draw_receipts` 와 같은 계약).
B. `_draw_guardian_spring_confirmation` 의 아니오/예를 통일 크롬으로(예=primary, 아니오=secondary, 선택 인덱스=hover 상태).
   패널 자체(어두운 청록 상자)는 이 배치에서 손대지 않는다.
C. `_draw_scripted_event_options` 를 통일 크롬으로(선택=primary, 비활성=DISABLED). 최종 제안 대화창 첫 줄이 창 안쪽 rect 에
   들어오게 베이스라인 보정(측정된 inner rect 기준, UI-009). 초상·제안 카드 등 나머지 스크립트 이벤트 미술은 범위 밖.
D. `_draw_ending_choice` 를 통일 크롬으로. `_draw_node_modal_page_controls` ◀▶ 는 글자 버튼이 아니므로 secondary 9-patch 를
   약 40px 폭으로 줄여 그렸을 때 읽히는지 실측 후 채택/보류를 **보고로** 결정(보류 시 현행 유지).
E. 씰(모두 정/역 라인 보고): 신설 `ui007_node_modal_unified_button_smoke` — 생산 렌더러(`TowerAscentFlowRenderer.draw_fullscreen_node_modal`
   등 실제 진입점)로 상점 스택 `end_work`·파계승 `end_work`·샘터 첫 방문 메뉴+떠나기·샘터 캡슐 돌아가기·샘터 확인창·스크립트
   이벤트 최종 선택지 2·엔딩 선택지를 그려 receipt `route == "unified_nine_patch"` 를 표면마다 단언, `hit_rect` 가 상태 소유
   rect 와 동일(상단 모서리 select_at_position 으로 판정), hover/pressed receipt 가 생산 포인터 경로에서 바뀜, disabled 1건,
   reduced_lod 1건. 역방향: `FEEDBACK16_Q3_REMOVE_UNIFIED_BUTTON_ROUTE` 환경으로 route removed → RED. 기존 GREEN 유지:
   `tower_node_modal_pointer_smoke`(SHOP_STACKED_END_WORK_RECT 판정), `tower_guardian_spring_presentation_smoke`,
   `tower_guardian_spring_runtime_path_smoke`, `tower_scripted_event_*` 4종, `feedback17_w_campfire_rework_smoke`,
   `feedback16_q3_unified_button_smoke`. CI/pre-push 등재(락스텝).
F. 실창 캡처(Vulkan, 760×750 과 2020×1246): 상점·파계승·샘터 메뉴·샘터 돌아가기·샘터 확인창·스크립트 이벤트 최종 제안·엔딩 선택
   각 idle/hover 쌍(총 14장 이상), 그리고 es 또는 ru 로케일 1장으로 최장 라벨 맞춤 확인. 기존 도구
   `run_tower_node_modal_feedback_visual_qa.ps1`·`run_tower_guardian_spring_presentation_visual_qa.ps1` 은 캡처는 내지만
   exit 1 로 끝난다(선재) — 원인이 이번 변경과 무관하면 보고만, 관련이면 수리.
G. 표준 게이트 전체(접촉 .gd 경고 스캔, headless load, diff --check, 아키텍처/소유권 원장에 공용 드로어 경로 기재).

## 범위 밖
통일 버튼 아트 변경, 초식 교체 대화(버튼 없음 · 금테 슬롯 크롬은 별건 후보), 스크립트 이벤트 초상/제안 카드 미술, 비노드 평면
버튼(신비 주사위 오버레이 `_draw_action_button`, 캐릭터 정보창 폐기 확인 `_draw_button`, 일시정지 옵션 `draw_button`) = 후속 배치 후보.

## 보고
표면별 route receipt 표, 씰 정/역 라인, 캡처 목록, 페이지 ◀▶ 채택/보류 판단 근거, 브랜치 tip SHA·접촉 경로.
