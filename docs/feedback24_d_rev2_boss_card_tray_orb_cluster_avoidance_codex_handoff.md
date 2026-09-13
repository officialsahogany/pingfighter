# 피드백24 배치 D rev2 — 보스 스킬카드 트레이가 하단 초식(스킬 오브) 슬롯을 가림 (Codex)

발행: 관제탑 2026-09-12. 사용자 실플레이 지적(스테이지3 포웅귀, 카드 5장, 3840×2160): 트레이 하단 캡이 좌하단 초식 오브 묶음의 위쪽 오브를 덮는다.
기준선: **`e34d1de3f`(D1 rev3 착지) 이후 최신 HEAD** — 이전 기준 `485f0e6fb` 로 이미 브랜치를 땄다면 e34d1de3f 위로 리베이스(9 렌더러·트레이 드로어·레일카드·컨트롤러가
리테인드 명령 제출 경로로 바뀌었다). 격리 워크트리 신규 `codex/fb24-d-rev2-tray-avoid-20260912`.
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

## R3 — 트레이 크롬 자체가 너무 두껍다 (사용자 지적 2026-09-12, 같은 캡처)

관제탑 확정: 트레이 프레임 = `get_tray_rect :147-155` `stack.grow_individual(card_w*0.195, card_w*0.31, card_w*0.195, card_w*0.32)` — 좌우 레일이 카드 폭의
19.5% 씩, 상하 캡이 31~32%. 원본 `boss_skill_card_tray_imagegen_v1.png`(1122×1402) 의 레일에 바깥 격자·사엽 장식 띠까지 들어 있어 9패치 고정 구간이 넓다.
3840×2160 실화면에서 카드 5장 트레이가 필러 폭의 대부분을 차지하고 필러 아트를 덮는다.

지시:
1. 목표: 좌우 레일 ≤ **0.08×card_w**, 상하 캡 ≤ **0.16×card_w**(현행 대비 절반 이하). 카드 크기·간격은 유지.
2. 1차 = **재절단**: 승인 원본에서 안쪽 황동 선 기준으로 9패치 구간을 다시 잡아(바깥 격자·사엽 띠 제외, 상하 꽃 장식은 캡 안에 작게) 정리본 v1b 를 만든다.
   매니페스트 갱신. 2차(1차가 읽히지 않을 때만) = 슬림 트레이 imagegen v2 후보 → 관제탑 승인 후 배선.
3. 씰: `get_tray_rect` 인셋 상수 ≤ 목표치, 트레이 폭 ≤ 필러 폭 × 0.62(2020×1246 기준 실측 후 상수화).
4. 캡처: 3840×2160 스테이지3 5장 before/after, 2020×1246 3장 1장 — 필러 아트가 트레이 좌우에 보이는지.

## R4 — 나이틀리 전용 프리웜 씰 3건 RED (레인 보고 2026-09-12, e31fc8cbd 귀속)

본 트리 재현(관제탑, HEAD d452f6fb9; e34d1de3f 에서 게이트 위치 재확인): `stage4_boss_skill_hud_prewarm_smoke`(5단언)·`stage6_boss_skill_hud_prewarm_smoke`(6단언)·`stage6_visual_shell_prewarm_smoke`
(2·3단계 64회 미완료 ×2 + 스킬카드 4/4 미캐시) 모두 FAIL. 미등재라 CI 는 통과, 다음 나이틀리에서 잡힌다.

관제탑 확정 원인 — 스레드 게이트가 결정적 단계 계약을 깼다:
- D 착지가 9 렌더러 `prewarm_assets_step()` **머리**에 `if not Tray.prewarm_step(): return false`(`boss_skill_card_tray_drawer.gd:17-24`, stage4 `:36-37`) 를,
  `stage1_pillar_hud_scene_drawer.gd:84-85` 머리에 `Fb24Sockets.prewarm_step()`(`fb24_socket_drawer.gd:16-27`) 를 넣었다. 둘 다
  `ProjectResourceLoader.prewarm_texture_threaded_step` = **스레드 로드 + 공유 슬롯 1개**(GRT-005). 기존 카드 단계는 `_get_skill_texture → load_texture` 동기라
  "호출 1회 = 텍스처 1장" 이 씰 계약이었다.
- 헤드리스 씰은 프레임 없이 연속 폴링한다: 단품 씰 4회·셸 씰 64회 < 로더 폴백 상한 240회/1800ms 라 트레이(1.2MB PNG)가 끝나기 전에 단언이 끝난다.
  셸 2단계(`stage6_tetriser_pillar_scene_drawer :43-44` → hud_scene_drawer = 소켓 게이트)·3단계(`:50` → skill_hud = 트레이 게이트) 가 그래서 둘 다 막힌다.
- 라이브는 프레임당 1폴이라 몇 프레임 뒤 끝나므로 플레이 결함은 아니다. 다만 공유 크롬 1장을 스테이지마다·렌더러마다 게이트로 다는 구조는
  선례와 어긋난다: 같은 성격의 `LingpetRailCard`(모든 스테이지 레일 공용) 는 `battle_boot_resource_prewarm_controller.gd:648-652` **공통 11단계에 한 번** 워밍한다.

지시(씰 기대값 갱신이 아니라 프리웜 수리로 간다 — 단품 씰이 동기 드레인을 먼저 하면 슬롯 점유가 사각이 된다):
1. 트레이·소켓 프리웜을 공통 단계로 **호이스트**: 컨트롤러 11단계를 `LingpetRailCard.prewarm_step()` → `Fb24Sockets.prewarm_step()` → `Tray.prewarm_step()`
   순차(각각 false 면 즉시 false, `and` 단락 금지)로 확장하고 `stage_runtime_prewarm_detail_label` 로 어느 것이 대기 중인지 남긴다. 라벨 `"11_lingpet_rail_card"`
   문자열은 `battle_boot_resource_prewarm_smoke.gd:1495-1505` 소스 단언이 보므로 유지(새 라벨을 덧붙이는 건 허용).
2. 9 렌더러 머리의 `Tray.prewarm_step()` 게이트 2줄과 `stage1_pillar_hud_scene_drawer.gd:84-85` 소켓 게이트 2줄 **제거**. 드로우 쪽은 이미 `_texture == null`
   이면 그리지 않으니(`draw_stack :28`, 그 뒤 D1 rev3 의 `RetainedHud.is_active` 분기 `:30-35` 는 손대지 말 것) 안전 폴백은 그대로. 단, 컨트롤러를 거치지 않는 진입로(연습장·QA 도구·`prewarm_assets()` 동기 경로)가 있으면
   그 오너에서 `Tray.prewarm()`/`Fb24Sockets.prewarm()` 동기 1회를 부른다 — 진입로 목록을 보고에 적을 것.
3. 씰: (a) 세 나이틀리 씰은 **무수정** GREEN 이어야 한다(기대값 손대지 말 것). (b) `fb24_d_chrome_smoke.gd:348` "R2 pillar prewarm owner wired" 는
   컨트롤러 11단계 소스로 재조준. (c) `battle_boot_resource_prewarm_smoke` 에 11단계가 트레이·소켓 정적 텍스처를 채운다는 단언 1개.
   역방향: stage4 렌더러 한 곳에 게이트를 되돌린 사본에서 `stage4_boss_skill_hud_prewarm_smoke` RED 재현.
4. 보고에 세 나이틀리 씰 + `battle_boot_resource_prewarm_smoke` + `fb24_d_chrome_smoke` 의 실제 `ok` 라인과 래퍼 exit 를 붙일 것.

5. D1 rev3 와의 경계: 렌더러의 `RetainedHud.begin_submit/begin_boss/take_boss_slots` 드로우 경로·`lingpet_rail_card.draw_card` 의 리테인 분기는 성능 레인 소유다.
   R4 는 `prewarm_assets_step()` 머리 2줄과 컨트롤러 11단계만 만진다. `active_item_hud_renderer.gd` 의 미커밋 툴팁/호버 WIP 는 fb24 것이 아니다(7/22 액티브 아이템 HUD
   레인) — 건드리지 말 것.

## R5 — 피드백25-3 재지적 (2026-09-13): 카드 4장 이상이면 스택을 **위로 올려라**

사용자 재지적(`피드백25.hwpx` 3, `D:/tmp/fb25_ref/image2.png`: 스테이지3 카드 4장이 좌하단 초식 오브 묶음의 위쪽 오브 두 개를 덮음). rev2 는 미착지 상태다.
R1 지시 3 의 "위 한계와 아래 한계 사이 중앙" 을 다음으로 **명시 보강**한다(R1 과 모순 없음, 우선순위만 못 박음):
1. 우선순위 = **상향 이동 → 그래도 안 들어가면 축소**. 카드 수와 무관하게 트레이 하단 캡이 초식 오브 AABB 상단보다 **≥ 8px 위**여야 하고, 그 조건을 만족하는 가장 낮은
   위치(= 아래 한계에 맞춤)가 아니라 **위 한계~아래 한계 사이 중앙**에 둔다. 4장 이상에서 중앙 배치가 아래 한계를 넘으면 위 한계까지 올리고, 그래도 넘칠 때만 `fit < 1`.
2. 씰 (a) 에 "카드 4장 × 스매셔 × 3840×2160·2020×1246" 레그를 추가하고 "축소 없이(fit==1.0) 통과" 를 단언(4장은 축소가 아니라 이동으로 해결돼야 한다). 5장 3840×2160 도 fit==1.0
   이 목표이며, 안 되면 실측 fit 값을 보고.
3. 캡처 목록에 image2 와 같은 조건(스테이지3, 카드 4장, 3840×2160) before/after 1쌍 추가.

## 공통
표준 게이트(접촉 .gd 경고 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝. 접촉 파일(`stage1_pillar_hud_scene_drawer`·스펙·9 렌더러·R4 의 `battle_boot_resource_prewarm_controller`)에
타 세션 WIP 가 있다(stage4/5 렌더러·스펙 더티) — 최소 헝크. 보고 SHA 는 R1~R4 를 한 브랜치에 누적해도 된다.

## 보고
회피 rect 파생식, fit 축소 실측표(카드 수 × 해상도), 씰 정/역 라인, 캡처 5장, 브랜치 tip SHA.
