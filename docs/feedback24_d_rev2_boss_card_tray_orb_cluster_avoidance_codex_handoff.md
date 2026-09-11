# 피드백24 배치 D rev2 — 보스 스킬카드 트레이가 하단 초식(스킬 오브) 슬롯을 가림 (Codex)

발행: 관제탑 2026-09-12. 사용자 실플레이 지적(스테이지3 포웅귀, 카드 5장, 3840×2160): 트레이 하단 캡이 좌하단 초식 오브 묶음의 위쪽 오브를 덮는다.
기준선: `485f0e6fb` 이후 최신 HEAD. 격리 워크트리 신규 `codex/fb24-d-rev2-tray-avoid-20260912`.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 커밋 후 보고.

## 관제탑 확정 원인

- 카드 스택은 `boss_skill_card_hud_spec.gd:461-479 resolve_stack_start_y` 가 **필러 높이 중앙 정렬**(`(pillar_h - total_h)*0.5`)로 두고,
  회피는 `avoid_rect` 하나(=`commando_firearm_panel_rect`, GRT-023)만 본다. 트레이 프레임 높이는 D 착지로 카드 수 파생(`resolve_tray_stack_start_y :134-144`,
  캡 `card_width*0.31/0.32`)이라 5장이면 스택+캡이 필러 중앙에서 아래로 길게 내려온다.
- 좌하단 초식 오브 묶음(기력 구슬 + 5 스킬 오브 호)은 `stage1_pillar_ui_layout.gd:41-55 build_layout` 의 `left_center`(바닥 기준
  `PILLAR_UI_BOTTOM_MARGIN + PILLAR_ORB_RADIUS_BASE`)와 `get_skill_orb_slot_layout`(base_angle 165/155·step 33/32)에서 나온다. 이 rect 는 **어느 렌더러에도
  회피 대상으로 전달되지 않는다**. 커맨도 화기 패널만 예외였다.
- 9 스테이지 렌더러(`stage1_dalji/gaksital/pododaejang`·`stage3`·`stage4_ponk`·`stage5_hongryun`·`stage6_tetriser`·`stage7_akamu`·`stage8_minotaur`)가
  각자 `context.get("commando_firearm_panel_rect")` 를 읽어 `resolve_tray_stack_start_y` 에 넘긴다(stage3 `:86`).

## 지시

1. **회피 rect 를 공용으로 한 곳에서 만든다**: `stage1_pillar_hud_scene_drawer.gd:622 _sync_commando_firearm_panel_rect_for_boss_hud` 옆에
   `_sync_boss_card_avoid_rect_for_boss_hud` — 초식 오브 묶음 AABB(기력 구슬 + 스킬 오브 5개 + 오브 프레임 여백, `stage1_pillar_ui_layout.build_layout`/
   `build_skill_orb_context` 의 실제 중심·반경에서 파생, 캐릭터별 base_angle 반영) 와 화기 패널 rect 의 **merge** 를 `context["boss_skill_card_avoid_rect"]`
   로 싣는다. `commando_firearm_panel_rect` 키는 GRT-023 씰 호환을 위해 그대로 유지.
2. 9 렌더러는 `boss_skill_card_avoid_rect` 를 우선 읽고 없으면 기존 키로 폴백(한 줄씩). 스펙 `resolve_stack_start_y` 는 변경 없음(회피 의미 동일).
3. **수직 맞춤 규칙 추가**(스펙): 회피 후에도 `start_y + total_h > safe_bottom`(즉 `margin_y` 위치에서도 안 들어감)이면 카드 피치·카드 크기를
   `fit = (safe_bottom - top_limit) / total_h` 로 균등 축소(하한 `CARD_MIN_SIZE`), 트레이 캡은 그대로. `top_limit` = 통화 띠 하단(`CURRENCY_BAND_BOTTOM_BASE`
   기준) + 보유 무공 스트립 하단 중 큰 값 — 위쪽 소켓 스트립과도 겹치지 않게. 스택은 더 이상 필러 중앙 정렬이 아니라 **위 한계와 아래 한계 사이 중앙**.
4. 씰: `boss_skill_card_hud_spec_smoke`/`fb24_d_chrome_smoke` 에 (a) 카드 3/5/7장 × 스매셔/바이퍼(오브 각도 다름) × 2020×1246·1456×1086·3840×2160 에서
   트레이 rect ∩ 초식 오브 AABB = ∅, ∩ 통화 띠 = ∅, ∩ 무공 스트립 = ∅ (b) 7장에서 축소 fit < 1.0 이고 카드 ≥ CARD_MIN_SIZE (c) 커맨도 화기 패널 회피
   기존 단언 유지. 역방향: merge 를 화기 패널 단독으로 되돌린 사본에서 (a) RED. GRT-023 커버리지 씰의 경로 목록에 새 키 읽기 9곳 등재.
5. 캡처: 3840×2160(사용자 환경) 스테이지3 카드 5장 + 소환 수호령 활성 오브 상태 1장, 2020×1246 카드 3장·7장 2장, 바이퍼 1장. 트레이 하단 캡과
   가장 위 오브 사이 여백 ≥ 8px 표기.

## 공통
표준 게이트(접촉 .gd 경고 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝. 접촉 파일(`stage1_pillar_hud_scene_drawer`·스펙·9 렌더러)에
타 세션 WIP 가 있다(stage4/5 렌더러·스펙 더티) — 최소 헝크.

## 보고
회피 rect 파생식, fit 축소 실측표(카드 수 × 해상도), 씰 정/역 라인, 캡처 5장, 브랜치 tip SHA.
