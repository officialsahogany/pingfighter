# 지시문 피드백24 배치 C — imagegen 아트 2건: 산적 NPC 노드(배경·인물 일러스트) / 강자의 여유 카드 아이콘 (Codex)

발행: 관제탑 2026-09-11. 원문: `피드백24.hwpx` 1·3. 참조 `D:/tmp/fb24_ref/image{1,2}.png`, 색인 `docs/feedback24_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD. 격리 워크트리 신규 `codex/fb24-c-sanjeok-art-20260911`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고(후보 PNG·프롬프트·소스 포함). 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
아트 레인: Codex 내장 imagegen(Gemini 예외만·FLUX 금지). 후보는 관제탑 승인 후에만 정본 승격. 스킬: `.claude/skills/sprite-generation/SKILL.md`
(인물) · `.claude/skills/ui-hud-generation/SKILL.md`(배경 톤 참조) · `.claude/skills/item-generation/SKILL.md`(아이콘).

## C1 — 산적 NPC 노드: 배경 + 인물 일러스트 (원문 1)

관제탑 확정 현황:
- 배경: `tower_noncombat_node_background_catalog.gd:23-26 "sanjeok" SOURCE_PROCEDURAL "procedural://tower/noncombat/sanjeok"`. 다른 비전투
  노드는 비트맵 1254×1254 무손실(`shop_arena_background_imagegen_v1.png` 등, `LOSSLESS_BACKGROUND_PIXEL_LIMIT 1.6MP`).
  절차 배경 드로어 = `tower_ascent_flow_renderer.gd:4074 _draw_scripted_event_backdrop`(그라데이션+달, image1).
- 인물: `tower_ascent_flow_renderer.gd:5642-5712 _draw_scripted_event_portrait` 절차 실루엣(액자 220×354 원본 단위, 포즈 `shadow`(첫 대사 "???")
  / `closed_sleeve`(기본) / `sleeve_raised`, `tower_scripted_event_catalog.gd:47 PORTRAIT_POSES`, sanjeok 사용 = shadow·closed_sleeve `:72-107`).
  `portrait_kind` 는 `generic_npc` 하나(`tower_scripted_event_presentation_state.gd:255`).
- 대사 크롬은 피드백16 imagegen 정본(`docs/art_candidates/feedback16_npc_dialogue_chrome`)이 이미 붙어 있다 — 손대지 않는다.
- 캐릭터 설정(사용자 카피, `tower_ascent_node_modal_localization.gd:200-210`): 숲길을 막아선 산적, "호랑이가죽으로 된 거적대기를 입은
  험상궂게 생긴 녀석", 협박조·비굴한 결말. 싸우면 stage1 `podo` 변형 보스와 전투(`tower_event_encounter_catalog.gd:11-17`).
  ★서사·이름·대사 신설 금지([[feedback_no_unplanned_narrative_content]]) — 그림만.

지시:
1. **배경** 1장: 1254×1254(또는 1.6MP 이하 같은 비율), 밤 숲길·달·안개, 환격전 먹빛 팔레트(image1 현행 톤 #0b1a14→#14251b 계열 유지, 인물 자리
   좌측 1/3 어둡게 비워 두기). 비트맵 카탈로그에 `SOURCE_BITMAP` 으로 등록, 절차 경로는 폴백으로 유지. 프리웜 경로(다른 비전투 배경과 같은
   로더/프리웜 목록)에 추가.
2. **인물** 정본 1장 + 파생 2장: (a) `closed_sleeve` 기본 — 호랑이 가죽 거적, 험상궂은 얼굴, 팔짱/소매 여민 자세, 상반신~무릎, 투명 배경,
   액자 220×354 비율에 맞춘 크롭(현행 실루엣 rect 그대로 채움) (b) `shadow` — (a) 의 알파를 검게 채운 실루엣(밝기 0.08, 첫 대사 "???" 용;
   재생성 아님) (c) `sleeve_raised` — 한 팔 든 변형(재생성 1회; 실패 시 (a) 재사용하고 보고). 크로마 `#ff00ff` 원본·정리 알파 둘 다 보존,
   어두운/밝은 바탕 프리뷰로 프린지 검사.
3. 런타임: `_draw_scripted_event_portrait` 가 `portrait_kind == "sanjeok"`(카탈로그 presentation 에 `portrait_kind: "sanjeok"` 추가) 일 때
   포즈별 텍스처를 그린다. 명판("???"/"산적")·액자 테두리는 현행 유지. 텍스처는 프리웜(노드 진입 전)·드로우 핫패스 로드 금지(GRT-003/042).
   `generic_npc` 절차 경로는 다른 이벤트를 위해 남긴다.
4. 씰: 카탈로그 스키마 검증(`portrait_kind` 허용값 추가)·배경 카탈로그 비트맵 존재/크기 상한·포즈 3종 텍스처 존재·프리웜 목록 포함.
   역방향: PNG 경로를 틀리게 한 사본에서 등록 씰 RED.
5. 캡처: 760×750 노드 화면 3장(첫 대사 shadow / 협박 closed_sleeve / 결제 후) + 인물 후보 시트 1장(3포즈 나란히, 어두운·밝은 바탕).
   **후보 시트를 먼저 보고 → 관제탑/사용자 승인 → 런타임 배선** 순서.

## C2 — 강자의 여유 카드 아이콘 (원문 3)

관제탑 확정: 카드 id `tower_ember_capacity`(`tower_reward_pick_offer_builder.gd:171`)가 `runtime_perk_icon_renderer.gd PERK_ICON_PATHS`(:41~)
와 프리웜 목록(:187 부근 `common_refresh` 와 같은 표)에 없어 `runtime_perk_overlay_renderer.gd:8425-8431 _draw_icon` 이 `_draw_perk_symbol`
회색 원으로 떨어진다(image2). 이름은 배치 A 가 "강자의 여유" 로 바꾼다.

지시:
1. 아이콘 1장: 다른 무공 카드 메달리온과 같은 규격(예 `common_refresh_perk_icon_traditional_v2.png` 크기·원형 메달·먹/금 팔레트),
   모티프 = 불씨(잔불) 한 점이 더 커지는 상징(화로 위 불꽃 +1, 또는 부채꼴 불씨 5+1). 청록·보라 금지(불씨 = 주황/금).
2. `PERK_ICON_PATHS["tower_ember_capacity"]` + 프리웜 표 등록. `has_icon` true. `_draw_perk_symbol` 폴백은 유지.
3. 씰: 아이콘 존재·프리웜 포함·`draw_icon` true. 역방향: 경로 오타 사본 RED.
4. 캡처 1장(승리 보상 카드 "강자의 여유" 아이콘 확대, 2020×1246).

## 공통
표준 게이트(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝. PNG 는 LFS 추적 규칙(`.gitattributes`)을 따르고
포인터/실바이트 둘 다 커밋에 포함(★[[reference_landing_lfs_pointer_import_failure]]). 에디터가 열려 있어도 헤드리스 `--import` 금지 —
파일 교체 후 포커스 재임포트 폴링.

## 보고
후보 시트(C1 3포즈·배경·C2 아이콘) 경로, 프롬프트 원문, 승인 대기 표시, 배선 diff 요지, 씰 정/역, 캡처 목록, 브랜치 tip SHA.
